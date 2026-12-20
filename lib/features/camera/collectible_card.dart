import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/content/card_library.dart';
import '../../core/theme/app_theme.dart';

/// Where the big card sits on the camera screen. The shuffle and the reveal
/// both use this, so the card never jumps when the shuffle turns into the result.
class ScanLayout {
  static const double aspect = 5 / 7; // width / height of a collectible card
  static const double topReserve = 160; // top bar + "Robot eyes" button
  static const double bottomReserve = 215; // pill + choices + buttons

  static Rect cardRect(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;
    final top = mq.padding.top + topReserve;
    final bottom = mq.padding.bottom + bottomReserve;
    final availH = math.max(180.0, size.height - top - bottom);
    final w = math.min(size.width * 0.70, availH * aspect);
    final h = w / aspect;
    return Rect.fromLTWH((size.width - w) / 2, top + (availH - h) / 2, w, h);
  }
}

class CardStyle {
  static MaterialColor colorFor(String category) {
    switch (category) {
      case 'Animals':
        return Colors.orange;
      case 'Food':
        return Colors.red;
      case 'Home':
        return Colors.teal;
      case 'Toys & School':
        return Colors.purple;
      case 'Nature':
        return Colors.green;
      case 'Vehicles':
        return Colors.blue;
      default:
        return Colors.blueGrey;
    }
  }
}

/// The rounded card frame: crisp corners, colour border, drop shadow and an
/// optional soft glow.
class ScanFrame extends StatelessWidget {
  static const double radius = 22;
  static const double border = 5;

  final Color borderColor;
  final Widget child;
  final double glow; // 0..1
  final Color glowColor;

  const ScanFrame({
    super.key,
    required this.borderColor,
    required this.child,
    this.glow = 0,
    this.glowColor = AppTheme.pill,
  });

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          const BoxShadow(
            color: Color(0x59000000),
            blurRadius: 22,
            offset: Offset(0, 12),
          ),
          if (glow > 0)
            BoxShadow(
              color: glowColor.withValues(alpha: 0.18 + 0.45 * glow),
              blurRadius: 24 + 18 * glow,
              spreadRadius: 1 + 5 * glow,
            ),
        ],
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: borderColor, width: border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius - border),
          child: child,
        ),
      ),
    );
  }
}

/// What is printed on a collectible card. [card] == null means "mystery find".
/// It is drawn at a fixed design size and scaled to fill whatever space it gets.
class CardFace extends StatelessWidget {
  final CardInfo? card;
  final bool showFacts;

  const CardFace({super.key, required this.card, this.showFacts = true});

  static const double _w = 280;
  static const double _h = 392;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.fill,
      child: SizedBox(width: _w, height: _h, child: _content()),
    );
  }

  Widget _content() {
    final c = card;
    final MaterialColor color =
        c == null ? Colors.blueGrey : CardStyle.colorFor(c.category);
    final name = c == null ? 'Mystery find!' : c.name;
    final emoji = c == null ? '\u2753' : c.emoji;
    final category = c == null ? 'Mystery' : c.category;

    final art = Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.shade300, width: 3),
        gradient: RadialGradient(
          center: const Alignment(0, -0.2),
          radius: 0.9,
          colors: [Colors.white, color.shade200],
        ),
      ),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: FittedBox(
            child: Text(emoji, style: const TextStyle(fontSize: 110)),
          ),
        ),
      ),
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.shade100, color.shade50],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    color: color.shade900,
                  ),
                ),
              ),
              if (c != null) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                  decoration: BoxDecoration(
                    color: color.shade400,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '\u2605 ${c.rarityLabel}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          if (showFacts) SizedBox(height: 124, child: art) else Expanded(child: art),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: color.shade200,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                category,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: color.shade900,
                ),
              ),
            ),
          ),
          if (showFacts) ...[
            const SizedBox(height: 8),
            Expanded(child: _facts(color)),
          ],
        ],
      ),
    );
  }

  Widget _facts(MaterialColor color) {
    final c = card;
    Widget body;
    if (c == null) {
      body = _centerText(
          'I\u2019m not sure what this is yet. Try another photo!', color);
    } else if (!c.safe) {
      body = _centerText('Ask a grown-up about this one!', color);
    } else if (c.facts.isEmpty) {
      body = _centerText('I\u2019m still learning about this one!', color);
    } else {
      body = SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final f in c.facts.take(3))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('\u2B50 ', style: TextStyle(fontSize: 12)),
                    Expanded(
                      child: Text(
                        f,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.2,
                          fontWeight: FontWeight.w600,
                          color: color.shade900,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(14),
      ),
      child: body,
    );
  }

  Widget _centerText(String text, MaterialColor color) {
    return Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: color.shade900,
        ),
      ),
    );
  }
}
