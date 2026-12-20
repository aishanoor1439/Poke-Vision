import 'package:flutter/material.dart';
import '../../core/app_config.dart';
import '../../core/content/card_library.dart';
import '../../core/content/discovery.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/buddy_face.dart';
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

  @override
  Widget build(BuildContext context) {
    final d = widget.discovery;
    final card = d.mystery ? null : d.options[_selected];
    final bottomInset = MediaQuery.of(context).padding.bottom;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, bottom: 10, right: 16),
          child: _pill(_pillText()),
        ),
        Flexible(
          child: Container(
            width: double.infinity,
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
              boxShadow: [
                BoxShadow(color: Colors.black26, blurRadius: 12),
              ],
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(18, 16, 18, 12 + bottomInset),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildBuddyRow(),
                  const SizedBox(height: 12),
                  if (d.mystery) _buildMystery() else _buildCardBody(card!),
                  if (!d.mystery && d.options.length > 1) _buildChoices(d),
                  if (!d.mystery && card!.safe)
                    Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: CollectButton(
                        key: ValueKey(card.id),
                        card: card,
                        photoPath: widget.photoPath,
                        library: widget.library,
                      ),
                    ),
                  const SizedBox(height: 4),
                  TextButton.icon(
                    onPressed: widget.onRetake,
                    icon: const Icon(Icons.replay),
                    label: const Text('Try another photo'),
                  ),
                  if (kShowDebug) _buildDebugLine(d),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _pill(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
      decoration: BoxDecoration(
        color: AppTheme.pill,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Text(
        text,
        maxLines: 2,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 28,
          fontWeight: FontWeight.w900,
        ),
      ),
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
            builder: (context, speaking, _) =>
                BuddyFace(size: 64, talking: speaking),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppTheme.cream,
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

  Widget _buildCardBody(CardInfo card) {
    final theme = Theme.of(context);
    final color = _colorFor(card.category);
    return TweenAnimationBuilder<double>(
      key: ValueKey(card.id),
      tween: Tween<double>(begin: 0.9, end: 1.0),
      duration: const Duration(milliseconds: 450),
      curve: Curves.elasticOut,
      builder: (context, scale, child) =>
          Transform.scale(scale: scale, child: child),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.shade50,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: color.shade300, width: 3),
        ),
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: color.shade100,
                  child: Text(card.emoji, style: const TextStyle(fontSize: 34)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        card.name,
                        style: theme.textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: color.shade900,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Chip(
                        label: Text(card.category),
                        backgroundColor: color.shade100,
                        side: BorderSide.none,
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ..._factWidgets(card),
          ],
        ),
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
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: Colors.blueGrey.shade300, width: 3),
      ),
      child: Column(
        children: [
          const Text('\u2753', style: TextStyle(fontSize: 52)),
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