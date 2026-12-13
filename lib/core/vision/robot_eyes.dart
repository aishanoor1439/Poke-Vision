import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:image/image.dart' as img;

class RobotEyesResult {
  final Uint8List sobel; // PNG bytes
  final Uint8List canny; // PNG bytes
  const RobotEyesResult(this.sobel, this.canny);
}

class _Grad {
  final List<double> gx, gy, mag;
  const _Grad(this.gx, this.gy, this.mag);
}

/// "Robot eyes": shows the photo as a robot sees it, as glowing edges (Lab 9).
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
    return RobotEyesResult(_sobelPng(lum, size), _cannyPng(lum, size));
  }

  // ---------- Gaussian filter (denoise) ----------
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

  // ---------- Sobel gradient ----------
  static _Grad _sobel(List<double> a, int n) {
    final gx = List<double>.filled(n * n, 0);
    final gy = List<double>.filled(n * n, 0);
    final mag = List<double>.filled(n * n, 0);
    for (var y = 1; y < n - 1; y++) {
      for (var x = 1; x < n - 1; x++) {
        final i = y * n + x;
        final tl = a[i - n - 1], tc = a[i - n], tr = a[i - n + 1];
        final ml = a[i - 1], mr = a[i + 1];
        final bl = a[i + n - 1], bc = a[i + n], br = a[i + n + 1];
        final dx = (tr + 2 * mr + br) - (tl + 2 * ml + bl);
        final dy = (bl + 2 * bc + br) - (tl + 2 * tc + tr);
        gx[i] = dx;
        gy[i] = dy;
        mag[i] = math.sqrt(dx * dx + dy * dy);
      }
    }
    return _Grad(gx, gy, mag);
  }

  static double _percentile(List<double> v, double p) {
    final s = List<double>.from(v)..sort();
    return s[(p * (s.length - 1)).round()];
  }

  // ---------- painting ----------
  static Uint8List _paint(int n, double Function(int) level) {
    final out = img.Image(width: n, height: n);
    for (var y = 0; y < n; y++) {
      for (var x = 0; x < n; x++) {
        final t = level(y * n + x).clamp(0.0, 1.0).toDouble();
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

  // ---------- Sobel view: soft glowing edges ----------
  static Uint8List _sobelPng(List<double> lum, int n) {
    final grad = _sobel(_gauss(lum, n, 1.2), n);
    var scale = _percentile(grad.mag, 0.99);
    if (scale <= 0) scale = 1.0;
    return _paint(n, (i) => math.pow(grad.mag[i] / scale, 0.8).toDouble());
  }

  // ---------- Canny view: thin clean lines ----------
  static Uint8List _cannyPng(List<double> lum, int n) {
    final grad = _sobel(_gauss(lum, n, 1.4), n);
    final mag = grad.mag;

    // non-maximum suppression: keep only the ridge of each edge
    final nms = List<double>.filled(n * n, 0);
    for (var y = 1; y < n - 1; y++) {
      for (var x = 1; x < n - 1; x++) {
        final i = y * n + x;
        final m = mag[i];
        if (m == 0) continue;
        var ang = math.atan2(grad.gy[i], grad.gx[i]) * 180 / math.pi;
        if (ang < 0) ang += 180;
        double m1, m2;
        if (ang < 22.5 || ang >= 157.5) {
          m1 = mag[i - 1];
          m2 = mag[i + 1];
        } else if (ang < 67.5) {
          m1 = mag[i - n - 1];
          m2 = mag[i + n + 1];
        } else if (ang < 112.5) {
          m1 = mag[i - n];
          m2 = mag[i + n];
        } else {
          m1 = mag[i - n + 1];
          m2 = mag[i + n - 1];
        }
        if (m >= m1 && m >= m2) nms[i] = m;
      }
    }

    // double threshold + hysteresis: strong edges, plus weak ones connected to them
    final high = _percentile(mag, 0.92);
    final low = 0.45 * high;
    final edge = Uint8List(n * n);
    final stack = <int>[];
    for (var i = 0; i < n * n; i++) {
      if (nms[i] >= high && nms[i] > 0) {
        edge[i] = 1;
        stack.add(i);
      }
    }
    while (stack.isNotEmpty) {
      final i = stack.removeLast();
      final y = i ~/ n, x = i % n;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final yy = y + dy, xx = x + dx;
          if (yy <= 0 || yy >= n - 1 || xx <= 0 || xx >= n - 1) continue;
          final j = yy * n + xx;
          if (edge[j] == 0 && nms[j] >= low && nms[j] > 0) {
            edge[j] = 1;
            stack.add(j);
          }
        }
      }
    }

    // make the thin lines a little bolder so they are easy to see on a phone
    final shown = Uint8List.fromList(edge);
    for (var y = 0; y < n - 1; y++) {
      for (var x = 0; x < n - 1; x++) {
        if (edge[y * n + x] == 1) {
          shown[y * n + x + 1] = 1;
          shown[(y + 1) * n + x] = 1;
        }
      }
    }
    return _paint(n, (i) => shown[i].toDouble());
  }
}