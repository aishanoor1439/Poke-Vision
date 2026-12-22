import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/routes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_images.dart';
import '../parent/parent_corner.dart';

/// Closed Pokédex cover fades in and stays for a few seconds (LEDs pulse).
/// Then it simply cuts to the options screen (no transition): Ash and Pikachu
/// zoom in first, then "Find something!" slides in from the left and
/// "My Collection" from the right.
/// With [skipIntro] the screen starts in that finished state (used as home).
class SplashScreen extends StatefulWidget {
  final bool skipIntro;
  const SplashScreen({super.key, this.skipIntro = false});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with TickerProviderStateMixin {
  static const int _holdMs = 3600; // cover stays closed (includes the fade in)

  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  // 0..1 on the options screen: picture zooms in (0-0.4), then the buttons slide in
  late final AnimationController _opt = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  );

  bool _showOptions = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (widget.skipIntro) {
      _intro.value = 1;
      _opt.value = 1;
      _showOptions = true;
      return;
    }
    _intro.forward();
    _glow.repeat(reverse: true);
    _timer = Timer(const Duration(milliseconds: _holdMs), () {
      if (!mounted) return;
      _glow.stop();
      setState(() => _showOptions = true); // instant cut, no transition
      _opt.forward();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _intro.dispose();
    _glow.dispose();
    _opt.dispose();
    super.dispose();
  }

  double _p(double a, double b, [Curve curve = Curves.linear]) =>
      curve.transform(((_opt.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(gradient: AppTheme.orangeGradient),
        child: _showOptions
            ? _buildOptions()
            : AnimatedBuilder(
                animation: _intro,
                builder: (context, child) => Opacity(
                  opacity: Curves.easeOut.transform(_intro.value),
                  child: child,
                ),
                child: _PokedexCover(glow: _glow),
              ),
      ),
    );
  }

  Widget _buildOptions() {
    return SafeArea(
      child: Stack(
        children: [
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 40),
              child: AnimatedBuilder(
                animation: _opt,
                builder: (context, _) {
                  final w = MediaQuery.of(context).size.width;
                  final img = _p(0.0, 0.4, Curves.easeOutBack);
                  final imgFade = _p(0.0, 0.12);
                  final s1 = _p(0.45, 0.75, Curves.easeOutCubic);
                  final s2 = _p(0.62, 0.92, Curves.easeOutCubic);
                  return IgnorePointer(
                    ignoring: _opt.value < 0.92,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Opacity(
                            opacity: imgFade,
                            child: Transform.scale(
                              scale: (0.3 + 0.7 * img).clamp(0.0, 1.15),
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: Image.asset(
                                  AppImages.ashPikachu,
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Transform.translate(
                          offset: Offset(-w * (1 - s1), 0),
                          child: _button(
                            label: 'Find something!',
                            image: AppImages.pokeBall,
                            route: AppRoutes.camera,
                          ),
                        ),
                        const SizedBox(height: 16),
                        Transform.translate(
                          offset: Offset(w * (1 - s2), 0),
                          child: _button(
                            label: 'My Collection',
                            image: AppImages.pokeFolder,
                            route: AppRoutes.collection,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: AnimatedBuilder(
              animation: _opt,
              builder: (context, child) =>
                  Opacity(opacity: _p(0.6, 0.92), child: child),
              child: IconButton(
                tooltip: 'Grown-ups only',
                icon: const Icon(Icons.lock_outline, color: Colors.white),
                onPressed: () => openParentCorner(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _button({
    required String label,
    required String image,
    required String route,
  }) {
    return ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.orange,
      ),
      onPressed: () => Navigator.pushNamed(context, route),
      icon: Image.asset(image, width: 34, height: 34, fit: BoxFit.contain),
      label: Text(label),
    );
  }
}

/// The closed handheld Pokédex (see splash.jpg): orange body, lens + LEDs on
/// the top, logo in the middle, "POKEDEX" label and a slot at the bottom.
class _PokedexCover extends StatelessWidget {
  final Animation<double> glow;
  const _PokedexCover({required this.glow});

  static const Color _body1 = Color(0xFFF2582A);
  static const Color _body2 = Color(0xFFD63A17);
  static const Color _dark = Color(0xFFB02A0C);

  @override
  Widget build(BuildContext context) {
    final pad = MediaQuery.of(context).padding;
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final h = c.maxHeight;
        final headH = pad.top + h * 0.15;
        return AnimatedBuilder(
          animation: glow,
          builder: (context, _) {
            double pulse(double phase) => Curves.easeInOut
                .transform((glow.value + phase) % 1.0);
            final g = pulse(0);
            return Stack(
              children: [
                // body
                const Positioned.fill(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [_body1, _body2],
                      ),
                    ),
                  ),
                ),
                // recessed middle plate
                Positioned(
                  left: w * 0.07,
                  right: w * 0.07,
                  top: headH + h * 0.04,
                  bottom: pad.bottom + h * 0.05,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(26),
                      border: Border.all(
                          color: Colors.black.withValues(alpha: 0.10), width: 3),
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.black.withValues(alpha: 0.06),
                          Colors.white.withValues(alpha: 0.05),
                        ],
                      ),
                    ),
                  ),
                ),
                // top housing with lens and LEDs
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: headH,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(30)),
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFFF7440), Color(0xFFF2552A)],
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.28),
                          blurRadius: 10,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Padding(
                      padding: EdgeInsets.only(
                          top: pad.top, left: w * 0.09, right: w * 0.09),
                      child: Row(
                        children: [
                          _lens(g),
                          const SizedBox(width: 18),
                          _dot(const Color(0xFFFF3B30), pulse(0.0)),
                          const SizedBox(width: 10),
                          _dot(const Color(0xFFFFD60A), pulse(0.33)),
                          const SizedBox(width: 10),
                          _dot(const Color(0xFF34C759), pulse(0.66)),
                        ],
                      ),
                    ),
                  ),
                ),
                // hinge strip on the left edge
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: 12,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [_dark, _dark.withValues(alpha: 0.0)],
                      ),
                    ),
                  ),
                ),
                // logo, tagline, label
                Positioned(
                  left: w * 0.07,
                  right: w * 0.07,
                  top: headH + h * 0.04,
                  bottom: pad.bottom + h * 0.05,
                  child: Column(
                    children: [
                      const Spacer(flex: 5),
                      Image.asset(AppImages.title, width: w * 0.66),
                      const SizedBox(height: 10),
                      Image.asset(AppImages.subTitle, width: w * 0.52),
                      const Spacer(flex: 3),
                      Row(
                        children: [
                          const SizedBox(width: 10),
                          CustomPaint(
                            size: const Size(34, 34),
                            painter: _TrianglePainter(_dark),
                          ),
                          const Expanded(
                            child: Center(
                              child: Text(
                                'POKEVISION',
                                style: TextStyle(
                                  color: Color(0xFF2B3A9E),
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 4,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 44),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        width: w * 0.52,
                        height: 18,
                        decoration: BoxDecoration(
                          color: const Color(0xFFD23412),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                              color: Colors.white.withValues(alpha: 0.25)),
                        ),
                      ),
                      const Spacer(flex: 2),
                    ],
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _lens(double g) {
    return Container(
      width: 58,
      height: 58,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFC0300F), width: 5),
        gradient: const RadialGradient(
          center: Alignment(-0.3, -0.3),
          colors: [Color(0xFFFF6B5A), Color(0xFFD8281A), Color(0xFF9E1B10)],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF3B30).withValues(alpha: 0.25 + 0.55 * g),
            blurRadius: 10 + 22 * g,
            spreadRadius: 1 + 5 * g,
          ),
        ],
      ),
      child: Align(
        alignment: const Alignment(-0.45, -0.5),
        child: Container(
          width: 16,
          height: 10,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ),
    );
  }

  Widget _dot(Color color, double g) {
    return Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: Border.all(color: Colors.black.withValues(alpha: 0.25)),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.15 + 0.6 * g),
            blurRadius: 4 + 10 * g,
            spreadRadius: 0.5 + 2 * g,
          ),
        ],
      ),
    );
  }
}

/// Rounded triangle button (pointing left) like the one on the real Pokédex.
class _TrianglePainter extends CustomPainter {
  final Color color;
  const _TrianglePainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width * 0.12, size.height * 0.5)
      ..lineTo(size.width * 0.88, size.height * 0.12)
      ..lineTo(size.width * 0.88, size.height * 0.88)
      ..close();
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, p);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _TrianglePainter oldDelegate) =>
      oldDelegate.color != color;
}
