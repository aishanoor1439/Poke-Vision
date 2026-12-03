import 'dart:typed_data';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_litert/flutter_litert.dart';

class Prediction {
  final String label;
  final double confidence; // 0.0 to 1.0
  const Prediction(this.label, this.confidence);

  /// "teddy_bear" -> "Teddy bear" (Step 11 will add proper kid-friendly names)
  String get name {
    final s = label.replaceAll('_', ' ');
    return s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
  }
}

class Classifier {
  static const String modelAsset = 'assets/models/poke_model.tflite';
  static const String labelsAsset = 'assets/models/labels.txt';
  static const int size = 224;

  /// Below this top-1 confidence we say "Mystery find!" (starting guess, we tune it later)
  static const double mysteryThreshold = 0.40;

  final Interpreter _interpreter;
  final List<String> labels;

  Classifier._(this._interpreter, this.labels);

  static Future<Classifier> load() async {
    final text = await rootBundle.loadString(labelsAsset);
    // trim() removes the hidden \r that Windows adds at the end of each line
    final labels = text
        .split('\n')
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty)
        .toList();

    final interpreter = await Interpreter.fromAsset(modelAsset);
    final outShape = interpreter.getOutputTensors().first.shape;
    if (outShape.last != labels.length) {
      throw StateError(
          'Model has ${outShape.last} outputs but labels.txt has ${labels.length} lines');
    }
    return Classifier._(interpreter, labels);
  }

  /// [rgb] = 224*224*3 raw pixel values 0-255 (from PhotoCoach).
  List<Prediction> classify(Uint8List rgb, {int top = 3}) {
    if (rgb.length != size * size * 3) {
      throw ArgumentError('Expected ${size * size * 3} values, got ${rgb.length}');
    }
    final input = Float32List(size * size * 3);
    for (var i = 0; i < input.length; i++) {
      input[i] = rgb[i].toDouble(); // raw 0-255: the model rescales inside
    }
    final output = List.filled(labels.length, 0.0).reshape([1, labels.length]);
    _interpreter.run(input.reshape([1, size, size, 3]), output);

    final probs =
        (output[0] as List).map((e) => (e as num).toDouble()).toList();
    final order = List<int>.generate(probs.length, (i) => i)
      ..sort((a, b) => probs[b].compareTo(probs[a]));
    return [
      for (final i in order.take(top)) Prediction(labels[i], probs[i]),
    ];
  }

  void close() => _interpreter.close();
}