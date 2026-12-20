import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'app_images.dart';

/// The Talking Buddy as a Pokémon: it hops and wiggles while it is speaking.
class PokemonBuddy extends StatefulWidget {
  final double size;
  final bool talking;
  const PokemonBuddy({super.key, this.size = 64, this.talking = false});

  @override
  State<PokemonBuddy> createState() => _PokemonBuddyState();
}

class _PokemonBuddyState extends State<PokemonBuddy>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
  );

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(PokemonBuddy oldWidget) {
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
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_c.value);
        return Transform.translate(
          offset: Offset(0, -widget.size * 0.08 * t),
          child: Transform.rotate(
            angle: math.sin(t * math.pi) * 0.12 * (_c.status == AnimationStatus.reverse ? -1 : 1),
            child: Transform.scale(scale: 1 + 0.08 * t, child: child),
          ),
        );
      },
      child: Image.asset(
        AppImages.squirtle,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.contain,
      ),
    );
  }
}
