import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../core/content/card_library.dart';
import '../../core/ui/app_images.dart';
import 'collectible_card.dart';

/// The "mystery card roulette" shown while the app works out what is in the photo.
///
/// A centred vertical card frame stays still while cards whip through it
/// (fast at first, then slowing down) and turn into a blur, ready to be
/// snapped into focus by [ResultPanel].
class CardShuffleOverlay extends StatefulWidget {
  final CardLibrary? library;
  const CardShuffleOverlay({super.key, required this.library});

  @override
  State<CardShuffleOverlay> createState() => _CardShuffleOverlayState();
}

class _CardShuffleOverlayState extends State<CardShuffleOverlay>
    with TickerProviderStateMixin {
  static const int _totalMs = 2300; // same as the minimum scan time
  static const int _cycleMs = 1700; // cards stop changing after this
  static const int _steps = 15; // how many cards fly past

  late final AnimationController _run = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _totalMs),
  )..forward();

  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  )..repeat(reverse: true);

  late final List<CardInfo?> _deck;

  @override
  void initState() {
    super.initState();
    final cards = List<CardInfo>.from(widget.library?.all ?? const []);
    cards.shuffle(math.Random());
    _deck = List<CardInfo?>.generate(
      _steps + 2,
      (i) => cards.isEmpty ? null : cards[i % cards.length],
    );
  }

  @override
  void dispose() {
    _run.dispose();
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rect = ScanLayout.cardRect(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fromRect(
          rect: rect,
          child: AnimatedBuilder(
            animation: Listenable.merge([_run, _glow]),
            builder: (context, _) => _frame(rect),
          ),
        ),
      ],
    );
  }

  Widget _frame(Rect rect) {
    final ms = _run.value * _totalMs;

    // roulette position: fast start, slows down towards the end
    final p = (ms / _cycleMs).clamp(0.0, 1.0);
    final step = _steps * (1 - math.pow(1 - p, 1.5));
    final settled = step >= _steps;
    final idx = settled ? _steps : step.floor();
    final move = settled
        ? 1.0
        : Curves.easeOutCubic.transform(((step - idx) / 0.7).clamp(0.0, 1.0));

    // blur ramps up while the cards are still moving
    final b = ((ms - 700) / 900).clamp(0.0, 1.0);
    final sigma = 16 * Curves.easeIn.transform(b);

    final pop = Curves.easeOutBack.transform((ms / 260).clamp(0.0, 1.0));
    final breathe = 1 + 0.018 * Curves.easeInOut.transform(_glow.value);
    final tilt = settled ? 0.0 : 0.03 * math.sin(step * math.pi);

    Widget cards = Stack(
      fit: StackFit.expand,
      children: [
        if (!settled)
          _moving(
            idx == 0 ? const _CardBack() : CardFace(card: _deck[idx - 1], showFacts: false),
            -move * rect.width * 0.7,
            -0.2 * move,
          ),
        _moving(
          CardFace(card: _deck[idx], showFacts: false),
          (1 - move) * rect.width * 0.95,
          0.18 * (1 - move),
        ),
      ],
    );
    if (sigma > 0.3) {
      cards = ImageFiltered(
        imageFilter: ui.ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
        child: cards,
      );
    }

    return Transform.scale(
      scale: (0.82 + 0.18 * pop) * breathe,
      child: Transform.rotate(
        angle: tilt,
        child: ScanFrame(
          borderColor: Colors.white,
          glow: _glow.value,
          child: cards,
        ),
      ),
    );
  }

  Widget _moving(Widget child, double dx, double angle) {
    return Transform.translate(
      offset: Offset(dx, 0),
      child: Transform.rotate(
        angle: angle,
        alignment: Alignment.bottomCenter,
        child: child,
      ),
    );
  }
}

/// The back of a card (shown for a moment before the first card flies in).
class _CardBack extends StatelessWidget {
  const _CardBack();

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3A5BD9), Color(0xFF1B2A7A)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: const Color(0xFFFFD54F), width: 3),
          ),
          child: Center(
            child: FractionallySizedBox(
              widthFactor: 0.55,
              child: Image.asset(AppImages.pokeBall, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }
}
