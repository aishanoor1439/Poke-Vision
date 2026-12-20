import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;

class RobotEyesResult {
  final Uint8List sobel; // PNG bytes
  const RobotEyesResult(this.sobel);
}

/// "Robot eyes": shows the photo as a robot sees it, as glowing outlines
/// (Gaussian filter + Sobel edge detection, Lab 9).
class RobotEyes {
  static const int size = 384;
  static const List<int> _bg = [8, 12, 35]; // dark navy
  static const List<int> _neon = [0, 255, 220]; // glowing cyan

  /// Runs in a background isolate so the screen never freezes.
  static Future<RobotEyesResult> compute(String path) =>
      Isolate.run(() => _compute(path));

  static RobotEyesResult _compute(String path) {
    final bytes = File(path).readAsBytesSync();
    var image = img.decodeImage(bytes);
    if (image == null) throw StateError('Could not read the photo');
    image = img.bakeOrientation(image);

    final side = math.min(image.width, image.height);
    final x0 = (image.width - side) ~/ 2;
    final y0 = (image.height - side) ~/ 2;
    final square =
        img.copyCrop(image, x: x0, y: y0, width: side, height: side);
    final small = img.copyResize(square,
        width: size, height: size, interpolation: img.Interpolation.average);

    final lum = List<double>.filled(size * size, 0);
    var k = 0;
    for (final p in small) {
      lum[k++] = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
    }
    return RobotEyesResult(_sobelPng(lum, size));
  }

  // Gaussian filter (removes noise)
  static List<double> _gauss(List<double> src, int n, double sigma) {
    final r = (sigma * 3).ceil();
    final kern = List<double>.generate(2 * r + 1, (i) {
      final d = (i - r).toDouble();
      return math.exp(-(d * d) / (2 * sigma * sigma));
    });
    final s = kern.reduce((a, b) => a + b);
    for (var i = 0; i < kern.length; i++) {
      kern[i] /= s;
    }
    final tmp = List<double>.filled(n * n, 0);
    final out = List<double>.filled(n * n, 0);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        var acc = 0.0;
        for (var t = -r; t <= r; t++) {
          final xx = (x + t).clamp(0, n - 1).toInt();
          acc += src[y * n + xx] * kern[t + r];
        }
        tmp[y * n + x] = acc;
      }
    }
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        var acc = 0.0;
        for (var t = -r; t <= r; t++) {
          final yy = (y + t).clamp(0, n - 1).toInt();
          acc += tmp[yy * n + x] * kern[t + r];
        }
        out[y * n + x] = acc;
      }
    }
    return out;
  }

  static double _percentile(List<double> v, double p) {
    final s = List<double>.from(v)..sort();
    return s[(p * (s.length - 1)).round()];
  }

  static Uint8List _sobelPng(List<double> lum, int n) {
    final a = _gauss(lum, n, 1.2);
    final mag = List<double>.filled(n * n, 0);
    for (var y = 1; y < n - 1; y++) {
      for (var x = 1; x < n - 1; x++) {
        final i = y * n + x;
        final tl = a[i - n - 1], tc = a[i - n], tr = a[i - n + 1];
        final ml = a[i - 1], mr = a[i + 1];
        final bl = a[i + n - 1], bc = a[i + n], br = a[i + n + 1];
        final dx = (tr + 2 * mr + br) - (tl + 2 * ml + bl);
        final dy = (bl + 2 * bc + br) - (tl + 2 * tc + tr);
        mag[i] = math.sqrt(dx * dx + dy * dy);
      }
    }
    var scale = _percentile(mag, 0.99);
    if (scale <= 0) scale = 1.0;

    final out = img.Image(width: n, height: n);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final t = math
            .pow(mag[y * n + x] / scale, 0.8)
            .toDouble()
            .clamp(0.0, 1.0)
            .toDouble();
        out.setPixelRgb(
          x,
          y,
          _bg[0] + (_neon[0] - _bg[0]) * t,
          _bg[1] + (_neon[1] - _bg[1]) * t,
          _bg[2] + (_neon[2] - _bg[2]) * t,
        );
      }
    }
    return Uint8List.fromList(img.encodePng(out));
  }
}