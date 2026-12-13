import 'package:flutter/material.dart';
import '../../core/content/card_library.dart';
import '../../core/content/discovery.dart';
import '../../core/voice/talking_buddy.dart';
import 'collect_button.dart';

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

class _ResultPanelState extends State<ResultPanel> {
  int _selected = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _speakCurrent());
  }

  @override
  void dispose() {
    widget.buddy.stop();
    super.dispose();
  }

  void _speakCurrent() {
    if (!mounted) return;
    widget.buddy.speak(_script());
  }

  String _script() {
    final d = widget.discovery;
    if (d.mystery) {
      return 'Hmm, a mystery find! I am not sure what this is yet. '
          'Can you try another photo?';
    }
    final c = d.options[_selected];
    if (!c.safe) return 'Ask a grown-up about this one!';
    final intro = c.rarity == 'rare'
        ? 'Wow, a rare find!'
        : c.rarity == 'uncommon'
            ? 'Great find!'
            : 'Nice find!';
    return '$intro This is ${_article(c.name)} ${c.name}. ${c.facts.join(' ')}';
  }

  static String _article(String name) {
    final first = name.isEmpty ? '' : name[0].toLowerCase();
    return (first.isNotEmpty && 'aeiou'.contains(first)) ? 'an' : 'a';
  }

  static MaterialColor _colorFor(String category) {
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

  static Color _rarityColor(String r) => r == 'rare'
      ? Colors.amber.shade800
      : r == 'uncommon'
          ? Colors.blue.shade600
          : Colors.green.shade600;

  static String _stars(String r) => r == 'rare'
      ? '\u2605\u2605\u2605'
      : r == 'uncommon'
          ? '\u2605\u2605'
          : '\u2605';

  @override
  Widget build(BuildContext context) {
    final d = widget.discovery;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildBuddyRow(),
        const SizedBox(height: 12),
        if (d.mystery) _buildMystery() else _buildCard(d.options[_selected]),
                if (!d.mystery && d.options[_selected].safe)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: CollectButton(
              key: ValueKey(d.options[_selected].id),
              card: d.options[_selected],
              photoPath: widget.photoPath,
              library: widget.library,
            ),
          ),
        const SizedBox(height: 8),
        _buildDebugLine(d),
        const SizedBox(height: 8),
        ElevatedButton.icon(
          onPressed: widget.onRetake,
          icon: const Icon(Icons.replay),
          label: const Text('Try another photo'),
        ),
      ],
    );
  }

  Widget _buildBuddyRow() {
    final theme = Theme.of(context);
    return Row(
      children: [
        GestureDetector(
          onTap: () {
            if (widget.buddy.muted.value) widget.buddy.toggleMute();
            _speakCurrent();
          },
          child: ValueListenableBuilder<bool>(
            valueListenable: widget.buddy.speaking,
            builder: (context, speaking, _) => AnimatedScale(
              scale: speaking ? 1.25 : 1.0,
              duration: const Duration(milliseconds: 300),
              curve: Curves.easeOutBack,
              child: const Text('\u{1F916}', style: TextStyle(fontSize: 40)),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: theme.colorScheme.secondaryContainer,
              borderRadius: BorderRadius.circular(16),
            ),
            child: ValueListenableBuilder<bool>(
              valueListenable: widget.buddy.speaking,
              builder: (context, speaking, _) => Text(
                speaking ? 'Listen...' : 'Tap me to hear it again!',
                style: theme.textTheme.bodyMedium,
              ),
            ),
          ),
        ),
        ValueListenableBuilder<bool>(
          valueListenable: widget.buddy.muted,
          builder: (context, muted, _) => IconButton(
            tooltip: muted ? 'Sound off' : 'Sound on',
            onPressed: widget.buddy.toggleMute,
            icon: Icon(muted ? Icons.volume_off : Icons.volume_up),
          ),
        ),
      ],
    );
  }

  Widget _buildCard(CardInfo card) {
    final theme = Theme.of(context);
    final color = _colorFor(card.category);
    return TweenAnimationBuilder<double>(
      key: ValueKey(card.id),
      tween: Tween<double>(begin: 0.85, end: 1.0),
      duration: const Duration(milliseconds: 500),
      curve: Curves.elasticOut,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            decoration: BoxDecoration(
              color: color.shade50,
              borderRadius: BorderRadius.circular(28),
              border: Border.all(color: color.shade300, width: 4),
            ),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 44,
                  backgroundColor: color.shade100,
                  child: Text(card.emoji, style: const TextStyle(fontSize: 48)),
                ),
                const SizedBox(height: 8),
                Text(
                  card.name,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: color.shade900,
                  ),
                ),
                const SizedBox(height: 4),
                Chip(
                  label: Text(card.category),
                  backgroundColor: color.shade100,
                  side: BorderSide.none,
                ),
                const SizedBox(height: 8),
                ..._factWidgets(card),
              ],
            ),
          ),
          Positioned(
            top: -8,
            right: -4,
            child: Transform.rotate(
              angle: 0.2,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: _rarityColor(card.rarity),
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  '${_stars(card.rarity)} ${card.rarityLabel}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _factWidgets(CardInfo card) {
    final theme = Theme.of(context);
    if (!card.safe) {
      return [
        Text(
          'Ask a grown-up about this one!',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
      ];
    }
    if (card.facts.isEmpty) {
      return [
        Text(
          'I\u2019m still learning about this one!',
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
      ];
    }
    return [
      for (final f in card.facts)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('\u2B50 '),
              Expanded(child: Text(f, style: theme.textTheme.titleMedium)),
            ],
          ),
        ),
    ];
  }

  Widget _buildMystery() {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.blueGrey.shade50,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: Colors.blueGrey.shade300, width: 4),
      ),
      child: Column(
        children: [
          const Text('\u2753', style: TextStyle(fontSize: 56)),
          Text(
            'Mystery find!',
            style: theme.textTheme.headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'I\u2019m not sure what this is yet. Try another photo!',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ],
      ),
    );
  }

  Widget _buildChoices(Discovery d) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        children: [
          Text('Not right? Could it be\u2026', style: theme.textTheme.titleSmall),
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

  // Debug line: raw guesses (we will hide it later)
  Widget _buildDebugLine(Discovery d) {
    final guesses = d.guesses
        .map((p) => '${p.name} ${(p.confidence * 100).round()}%')
        .join('  |  ');
    return Text(
      'model ${widget.inferenceMs ?? 0} ms  |  $guesses',
      textAlign: TextAlign.center,
      style: Theme.of(context).textTheme.bodySmall,
    );
  }
}