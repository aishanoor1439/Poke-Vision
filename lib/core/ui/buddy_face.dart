import 'dart:math' as math;
import 'package:flutter/material.dart';

class BuddyFace extends StatefulWidget {
  final double size;
  final bool talking;
  const BuddyFace({super.key, this.size = 100, this.talking = false});

  @override
  State<BuddyFace> createState() => _BuddyFaceState();
}

class _BuddyFaceState extends State<BuddyFace>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(BuddyFace oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (widget.talking) {
      if (!_c.isAnimating) _c.repeat(reverse: true);
    } else {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) =>
            CustomPaint(painter: _BuddyPainter(_c.value)),
      ),
    );
  }
}

class _BuddyPainter extends CustomPainter {
  final double mouth; // 0 = closed, 1 = wide open
  const _BuddyPainter(this.mouth);

  static const Color _ink = Color(0xFF1F2A44);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final fill = Paint()..isAntiAlias = true;
    final line = Paint()
      ..isAntiAlias = true
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // antenna with a little scanner light
    line
      ..color = const Color(0xFF1E8C7C)
      ..strokeWidth = w * 0.03;
    canvas.drawLine(Offset(w * 0.5, w * 0.2), Offset(w * 0.5, w * 0.1), line);
    fill.color = const Color(0xFF2F8CFF);
    canvas.drawCircle(Offset(w * 0.5, w * 0.075), w * 0.05, fill);
    fill.color = Colors.white.withAlpha(190);
    canvas.drawCircle(Offset(w * 0.48, w * 0.06), w * 0.015, fill);

    // ears
    for (final dx in [0.17, 0.83]) {
      fill.color = const Color(0xFF38BDA7);
      canvas.drawCircle(Offset(w * dx, w * 0.36), w * 0.115, fill);
      fill.color = const Color(0xFFFFB3C6);
      canvas.drawCircle(Offset(w * dx, w * 0.36), w * 0.06, fill);
    }

    // head
    final headCenter = Offset(w * 0.5, w * 0.56);
    final headRect = Rect.fromCircle(center: headCenter, radius: w * 0.40);
    fill.shader = const RadialGradient(
      center: Alignment(-0.3, -0.5),
      colors: [Color(0xFF7BE6D2), Color(0xFF2FB8A2)],
    ).createShader(headRect);
    canvas.drawCircle(headCenter, w * 0.40, fill);
    fill.shader = null;

    // light face patch
    fill.color = const Color(0xFFE8FFF8);
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.5, w * 0.68), width: w * 0.56, height: w * 0.36),
      fill,
    );

    // eyes
    for (final dx in [0.355, 0.645]) {
      fill.color = _ink;
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(w * dx, w * 0.52), width: w * 0.115, height: w * 0.16),
        fill,
      );
      fill.color = Colors.white;
      canvas.drawCircle(Offset(w * (dx + 0.017), w * 0.48), w * 0.026, fill);
      canvas.drawCircle(Offset(w * (dx - 0.015), w * 0.555), w * 0.012, fill);
    }

    // cheeks
    fill.color = const Color(0x66FF6F91);
    for (final dx in [0.245, 0.755]) {
      canvas.drawCircle(Offset(w * dx, w * 0.66), w * 0.065, fill);
    }

    // nose
    fill.color = _ink;
    canvas.drawOval(
      Rect.fromCenter(
          center: Offset(w * 0.5, w * 0.605), width: w * 0.045, height: w * 0.03),
      fill,
    );

    // mouth: smile when quiet, opens while talking
    if (mouth < 0.1) {
      line
        ..color = _ink
        ..strokeWidth = w * 0.022;
      canvas.drawArc(
        Rect.fromCenter(
            center: Offset(w * 0.5, w * 0.665), width: w * 0.17, height: w * 0.11),
        0.15 * math.pi,
        0.7 * math.pi,
        false,
        line,
      );
    } else {
      final h = w * (0.03 + 0.085 * mouth);
      fill.color = const Color(0xFF7A1F2E);
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(w * 0.5, w * 0.675 + h / 2), width: w * 0.13, height: h),
        fill,
      );
      fill.color = const Color(0xFFFF8FA3);
      canvas.drawOval(
        Rect.fromCenter(
            center: Offset(w * 0.5, w * 0.675 + h * 0.8),
            width: w * 0.07,
            height: h * 0.45),
        fill,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BuddyPainter old) => old.mouth != mouth;
}