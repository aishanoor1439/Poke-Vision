import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../core/app_config.dart';
import '../../core/content/card_library.dart';
import '../../core/content/discovery.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/pokemon_buddy.dart';
import '../../core/voice/talking_buddy.dart';
import 'collect_button.dart';
import 'collectible_card.dart';

/// The reveal: the matching card snaps into sharp focus over the photo, the
/// orange "It's ...!" banner pops up and the Talking Buddy speaks - all at once.
/// Tap the card or the banner (or "Scan again") to go to the next discovery.
class ResultPanel extends StatefulWidget {
  final Discovery discovery;
  final TalkingBuddy buddy;
  final int? inferenceMs;
  final VoidCallback onRetake;
  final String photoPath;
  final CardLibrary library;

  const ResultPanel({
    super.key,
    required this.discovery,
    required this.buddy,
    required this.inferenceMs,
    required this.onRetake,
    required this.photoPath,
    required this.library,
  });

  @override
  State<ResultPanel> createState() => _ResultPanelState();
}

class _ResultPanelState extends State<ResultPanel>
    with SingleTickerProviderStateMixin {
  int _selected = 0;

  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  @override
  void initState() {
    super.initState();
    _c.forward();
    WidgetsBinding.instance.addPostFrameCallback((_) => _speakCurrent());
  }

  @override
  void dispose() {
    widget.buddy.stop();
    _c.dispose();
    super.dispose();
  }

  void _speakCurrent() {
    if (!mounted) return;
    widget.buddy.speak(_script());
  }

  static const Set<String> _plural = {
    'Shoes',
    'Scissors',
    'Sunglasses',
    'Headphones',
  };

  static String _itsPhrase(String name, {bool spoken = false}) {
    final its = spoken ? "It's" : 'It\u2019s';
    if (_plural.contains(name)) return '$its $name!';
    final first = name.isEmpty ? '' : name[0].toLowerCase();
    final art = (first.isNotEmpty && 'aeiou'.contains(first)) ? 'an' : 'a';
    return '$its $art $name!';
  }

  String _script() {
    final d = widget.discovery;
    if (d.mystery) {
      return 'Hmm, a mystery find! I am not sure what this is yet. '
          'Can you try another photo?';
    }
    final c = d.options[_selected];
    if (!c.safe) return 'Ask a grown-up about this one!';
    return '${_itsPhrase(c.name, spoken: true)} ${c.facts.join(' ')}';
  }

  String _pillText() {
    final d = widget.discovery;
    if (d.mystery) return 'A mystery find!';
    final c = d.options[_selected];
    if (!c.safe) return 'Ask a grown-up!';
    return _itsPhrase(c.name);
  }

  /// 0..1 progress of the reveal between two points of the timeline
  double _p(double a, double b, [Curve curve = Curves.linear]) =>
      curve.transform(((_c.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final d = widget.discovery;
    final card = d.mystery ? null : d.options[_selected];
    final canCollect = card != null && card.safe;
    final rect = ScanLayout.cardRect(context);
    final mq = MediaQuery.of(context);
    final MaterialColor color =
        card == null ? Colors.blueGrey : CardStyle.colorFor(card.category);

    return Stack(
      fit: StackFit.expand,
      children: [
        _scrim(),
        _sparkles(rect),
        _ring(rect),
        _buildCard(rect, card, color),
        _buildSideButtons(rect),
        _buildBottom(d, card, canCollect, mq),
      ],
    );
  }

  // ------------------------------------------------------------ pieces

  Widget _scrim() {
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: 320,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, child) =>
              Opacity(opacity: _p(0.1, 0.5), child: child),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x00000000), Color(0x99000000)],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _sparkles(Rect rect) {
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _p(0.2, 0.95, Curves.easeOutCubic);
            if (t <= 0 || t >= 1) return const SizedBox.shrink();
            final center = rect.center;
            final r = rect.width * 0.82;
            return Stack(
              children: [
                for (var i = 0; i < 8; i++)
                  Positioned(
                    left: center.dx +
                        math.cos(i * math.pi / 4 + 0.35) *
                            r *
                            (i.isEven ? 1.0 : 0.8) *
                            t -
                        14,
                    top: center.dy +
                        math.sin(i * math.pi / 4 + 0.35) *
                            r *
                            (i.isEven ? 1.0 : 0.8) *
                            t -
                        14,
                    child: Opacity(
                      opacity: (1 - t).clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.5 + 0.8 * math.sin(t * math.pi),
                        child: Text(
                          i.isEven ? '\u2B50' : '\u2728',
                          style: const TextStyle(fontSize: 26),
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _ring(Rect rect) {
    return Positioned.fromRect(
      rect: rect,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _p(0.18, 0.62, Curves.easeOut);
            if (t <= 0 || t >= 1) return const SizedBox.shrink();
            return Opacity(
              opacity: (1 - t) * 0.9,
              child: Transform.scale(
                scale: 1 + 0.28 * t,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius:
                        BorderRadius.circular(ScanFrame.radius + 6),
                    border: Border.all(color: Colors.white, width: 6),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildCard(Rect rect, CardInfo? card, MaterialColor color) {
    final face = AnimatedSwitcher(
      duration: const Duration(milliseconds: 260),
      layoutBuilder: (current, previous) => Stack(
        fit: StackFit.expand,
        children: [...previous, if (current != null) current],
      ),
      transitionBuilder: (w, a) => ScaleTransition(
        scale: Tween<double>(begin: 0.92, end: 1).animate(a),
        child: FadeTransition(opacity: a, child: w),
      ),
      child: KeyedSubtree(
        key: ValueKey(card?.id ?? 'mystery'),
        child: CardFace(card: card),
      ),
    );

    return Positioned.fromRect(
      rect: rect,
      child: AnimatedBuilder(
        animation: _c,
        child: face,
        builder: (context, child) {
          // starts as the blurred card from the shuffle, then snaps into focus
          final blur = 16 * (1 - _p(0.0, 0.34, Curves.easeOutCubic));
          final pop = 0.94 + 0.06 * _p(0.0, 0.6, Curves.elasticOut);
          Widget content = child!;
          if (blur > 0.3) {
            content = ImageFiltered(
              imageFilter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
              child: content,
            );
          }
          return Transform.scale(
            scale: pop,
            child: GestureDetector(
              onTap: widget.onRetake,
              child: TweenAnimationBuilder<Color?>(
                tween: ColorTween(begin: Colors.white, end: color.shade400),
                duration: const Duration(milliseconds: 600),
                builder: (context, borderColor, _) => ScanFrame(
                  borderColor: borderColor ?? color.shade400,
                  child: content,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSideButtons(Rect rect) {
    Widget circle({
      required Widget child,
      required VoidCallback onTap,
      double size = 44,
    }) {
      return Material(
        color: Colors.white,
        elevation: 3,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(width: size, height: size, child: Center(child: child)),
        ),
      );
    }

    return Positioned(
      right: 8,
      top: rect.center.dy - 58,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, child) {
          final t = _p(0.5, 0.9, Curves.easeOut);
          return Opacity(
            opacity: t,
            child: Transform.translate(offset: Offset(24 * (1 - t), 0), child: child),
          );
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            circle(
              size: 60,
              onTap: () {
                if (widget.buddy.muted.value) widget.buddy.toggleMute();
                _speakCurrent();
              },
              child: ValueListenableBuilder<bool>(
                valueListenable: widget.buddy.speaking,
                builder: (context, speaking, _) =>
                    PokemonBuddy(size: 50, talking: speaking),
              ),
            ),
            const SizedBox(height: 10),
            circle(
              onTap: widget.buddy.toggleMute,
              child: ValueListenableBuilder<bool>(
                valueListenable: widget.buddy.muted,
                builder: (context, muted, _) => Icon(
                  muted ? Icons.volume_off : Icons.volume_up,
                  color: AppTheme.orange,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottom(
      Discovery d, CardInfo? card, bool canCollect, MediaQueryData mq) {
    return Positioned(
      left: 16,
      right: 16,
      bottom: mq.padding.bottom + 14,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _animatedPill(),
          if (!d.mystery && d.options.length > 1)
            _fadeUp(0.6, _buildChoices(d)),
          const SizedBox(height: 10),
          _fadeUp(0.65, _buildButtons(card, canCollect)),
          if (kShowDebug) _buildDebugLine(d),
        ],
      ),
    );
  }

  Widget _fadeUp(double start, Widget child) {
    return AnimatedBuilder(
      animation: _c,
      child: child,
      builder: (context, child) {
        final t = _p(start, math.min(1.0, start + 0.3), Curves.easeOut);
        return Opacity(
          opacity: t,
          child: Transform.translate(offset: Offset(0, 30 * (1 - t)), child: child),
        );
      },
    );
  }

  Widget _animatedPill() {
    return AnimatedBuilder(
      animation: _c,
      child: GestureDetector(onTap: widget.onRetake, child: _pill(_pillText())),
      builder: (context, child) {
        final t = _p(0.28, 0.9, Curves.elasticOut);
        return Opacity(
          opacity: _p(0.28, 0.45),
          child: Transform.translate(
            offset: Offset(0, 150 * (1 - t)),
            child: Transform.scale(scale: 0.7 + 0.3 * t, child: child),
          ),
        );
      },
    );
  }

  Widget _pill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.pill,
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: Colors.white, width: 4),
        boxShadow: const [
          BoxShadow(color: Colors.black38, blurRadius: 12, offset: Offset(0, 5)),
        ],
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
          child: Text(
            text,
            key: ValueKey(text),
            maxLines: 1,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.5,
              shadows: [
                Shadow(
                    color: Color(0x33000000),
                    offset: Offset(0, 2),
                    blurRadius: 2),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildButtons(CardInfo? card, bool canCollect) {
    final again = ElevatedButton.icon(
      style: ElevatedButton.styleFrom(
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.orange,
      ),
      onPressed: widget.onRetake,
      icon: const Icon(Icons.replay),
      label: const Text('Scan again'),
    );
    if (!canCollect) {
      return SizedBox(width: double.infinity, child: again);
    }
    // a slightly smaller button style so both fit side by side
    final compact = ElevatedButton.styleFrom(
      backgroundColor: AppTheme.orange,
      foregroundColor: Colors.white,
      disabledBackgroundColor: Colors.grey.shade300,
      disabledForegroundColor: Colors.grey.shade600,
      minimumSize: const Size.fromHeight(56),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
      textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
    );
    return Theme(
      data: Theme.of(context).copyWith(
        elevatedButtonTheme: ElevatedButtonThemeData(style: compact),
      ),
      child: Row(
        children: [
          Expanded(
            child: CollectButton(
              key: ValueKey(card!.id),
              card: card,
              photoPath: widget.photoPath,
              library: widget.library,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(child: again),
        ],
      ),
    );
  }

  Widget _buildChoices(Discovery d) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        children: [
          const Text(
            'Not right? Could it be\u2026',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              shadows: [Shadow(blurRadius: 4, color: Colors.black54)],
            ),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < d.options.length; i++)
                ChoiceChip(
                  label: Text('${d.options[i].emoji} ${d.options[i].name}'),
                  selected: i == _selected,
                  onSelected: (_) {
                    setState(() => _selected = i);
                    _speakCurrent();
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDebugLine(Discovery d) {
    final guesses = d.guesses
        .map((p) => '${p.name} ${(p.confidence * 100).round()}%')
        .join('  |  ');
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Text(
        'model ${widget.inferenceMs ?? 0} ms  |  $guesses',
        textAlign: TextAlign.center,
        style: Theme.of(context)
            .textTheme
            .bodySmall
            ?.copyWith(color: Colors.white70),
      ),
    );
  }
}
