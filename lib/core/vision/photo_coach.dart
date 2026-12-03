import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;

enum PhotoQuality { good, blurry, tooDark, tooBright, unreadable }

class CoachResult {
  final PhotoQuality quality;
  final double sharpness;
  final double brightness;

  /// Square centre crop resized to 224x224, raw RGB 0-255 (length 224*224*3).
  /// Step 10 feeds this straight to the model.
  final Uint8List rgb224;

  const CoachResult({
    required this.quality,
    required this.sharpness,
    required this.brightness,
    required this.rgb224,
  });

  bool get isGood => quality == PhotoQuality.good;

  String get message {
    switch (quality) {
      case PhotoQuality.good:
        return 'Great photo! Ready to discover?';
      case PhotoQuality.blurry:
        return 'Hold still! Your photo is a little wobbly. Let\u2019s try again!';
      case PhotoQuality.tooDark:
        return 'It\u2019s too dark! Find a brighter spot.';
      case PhotoQuality.tooBright:
        return 'Too bright! Move away from the glare.';
      case PhotoQuality.unreadable:
        return 'Oops! I couldn\u2019t read that photo. Try again!';
    }
  }
}

class PhotoCoach {
  // Sharpness is a 0-100 score (low = blurry). Chosen conservatively on purpose:
  // it is better to let a doubtful photo through than to block a good one.
  static const double blurThreshold = 45.0;
  static const double minEdgeEnergy = 10.0; // tiles with fewer edges are ignored
  static const double darkThreshold = 50.0;
  static const double brightThreshold = 215.0;

  /// Runs in a background isolate so the screen never freezes.
  static Future<CoachResult> analyze(String path) {
    return Isolate.run(() => _analyzeSync(path));
  }

  static List<double> _luminance(img.Image im) {
    final out = List<double>.filled(im.width * im.height, 0);
    var k = 0;
    for (final p in im) {
      out[k++] = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
    }
    return out;
  }

  /// Separable Gaussian filter (Lab 9) on an n x n luminance array.
  static List<double> _gauss(List<double> src, int n, double sigma) {
    final r = (sigma * 3).ceil();
    final k = List<double>.generate(2 * r + 1, (i) {
      final d = (i - r).toDouble();
      return math.exp(-(d * d) / (2 * sigma * sigma));
    });
    final s = k.reduce((a, b) => a + b);
    for (var i = 0; i < k.length; i++) {
      k[i] /= s;
    }
    final tmp = List<double>.filled(n * n, 0);
    final out = List<double>.filled(n * n, 0);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        var acc = 0.0;
        for (var t = -r; t <= r; t++) {
          final xx = (x + t).clamp(0, n - 1).toInt();
          acc += src[y * n + xx] * k[t + r];
        }
        tmp[y * n + x] = acc;
      }
    }
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        var acc = 0.0;
        for (var t = -r; t <= r; t++) {
          final yy = (y + t).clamp(0, n - 1).toInt();
          acc += tmp[yy * n + x] * k[t + r];
        }
        out[y * n + x] = acc;
      }
    }
    return out;
  }

  /// "Blur it again" test, per direction (left-right and up-down):
  /// a sharp photo loses most of its edge energy when blurred more, a blurry one
  /// loses little. The WORSE direction decides (this catches hand-shake blur,
  /// which smears edges in one direction only). Plain scenes with almost no
  /// edges cannot be judged, so they are not called blurry (returns 100).
  static double _sharpness(List<double> lum, int n) {
    final a = _gauss(lum, n, 1.0); // light denoise first
    final b = _gauss(a, n, 2.0); // extra blur
    const tiles = 4;
    final ts = n ~/ tiles;
    double? worst;
    for (var dir = 0; dir < 2; dir++) {
      final ratios = <double>[];
      for (var ty = 0; ty < tiles; ty++) {
        for (var tx = 0; tx < tiles; tx++) {
          var ea = 0.0, eb = 0.0;
          var cnt = 0;
          for (var y = ty * ts; y < (ty + 1) * ts; y++) {
            for (var x = tx * ts; x < (tx + 1) * ts; x++) {
              if (y < 1 || y >= n - 1 || x < 1 || x >= n - 1) continue;
              final double ga, gb;
              if (dir == 0) {
                ga = a[y * n + x + 1] - a[y * n + x - 1];
                gb = b[y * n + x + 1] - b[y * n + x - 1];
              } else {
                ga = a[(y + 1) * n + x] - a[(y - 1) * n + x];
                gb = b[(y + 1) * n + x] - b[(y - 1) * n + x];
              }
              ea += ga * ga;
              eb += gb * gb;
              cnt++;
            }
          }
          if (cnt == 0) continue;
          ea /= cnt;
          eb /= cnt;
          if (ea < minEdgeEnergy) continue;
          ratios.add(100 * (1 - eb / ea));
        }
      }
      if (ratios.length < 2) continue;
      ratios.sort();
      final mid = ratios.length ~/ 2;
      final median = ratios.length.isOdd
          ? ratios[mid]
          : (ratios[mid - 1] + ratios[mid]) / 2;
      worst = worst == null ? median : math.min(worst, median);
    }
        return worst ?? 0.0;
  }

  static CoachResult _analyzeSync(String path) {
    final bytes = File(path).readAsBytesSync();
    var image = img.decodeImage(bytes);
    if (image == null) {
      return CoachResult(
        quality: PhotoQuality.unreadable,
        sharpness: 0,
        brightness: 0,
        rgb224: Uint8List(0),
      );
    }
    image = img.bakeOrientation(image);

    // 1) centre square crop (the training crops were square too)
    final side = math.min(image.width, image.height);
    final x0 = (image.width - side) ~/ 2;
    final y0 = (image.height - side) ~/ 2;
    final square =
        img.copyCrop(image, x: x0, y: y0, width: side, height: side);

    // 2) 224x224 raw RGB for the model (no filter: the model was trained on unfiltered crops)
    final small = img.copyResize(square,
        width: 224, height: 224, interpolation: img.Interpolation.average);
    final rgb = Uint8List(224 * 224 * 3);
    var i = 0;
    for (final p in small) {
      rgb[i++] = p.r.toInt();
      rgb[i++] = p.g.toInt();
      rgb[i++] = p.b.toInt();
    }

    // 3) measuring copy 256x256 (luminance)
    const n = 256;
    final m = img.copyResize(square,
        width: n, height: n, interpolation: img.Interpolation.average);
    final lum = _luminance(m);
    var sumLum = 0.0;
    for (final l in lum) {
      sumLum += l;
    }
    final brightness = sumLum / (n * n);

    // 4) sharpness (0-100)
    final sharpness = _sharpness(lum, n);

    PhotoQuality q;
    if (brightness < darkThreshold) {
      q = PhotoQuality.tooDark;
    } else if (brightness > brightThreshold) {
      q = PhotoQuality.tooBright;
    } else if (sharpness < blurThreshold) {
      q = PhotoQuality.blurry;
    } else {
      q = PhotoQuality.good;
    }
    return CoachResult(
        quality: q, sharpness: sharpness, brightness: brightness, rgb224: rgb);
  }
}