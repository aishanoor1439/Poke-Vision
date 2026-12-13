import 'package:flutter/material.dart';
import '../../core/content/badges.dart';
import '../../core/content/card_library.dart';
import '../../core/data/app_db.dart';
import '../../core/data/photo_store.dart';

/// "Collect it!": saves the find and its photo, and gives new badges.
class CollectButton extends StatefulWidget {
  final CardInfo card;
  final String photoPath;
  final CardLibrary library;

  const CollectButton({
    super.key,
    required this.card,
    required this.photoPath,
    required this.library,
  });

  @override
  State<CollectButton> createState() => _CollectButtonState();
}

class _CollectButtonState extends State<CollectButton> {
  bool _saving = false;
  bool _saved = false;

  Future<void> _collect() async {
    setState(() => _saving = true);
    try {
      final beforeFinds = await AppDb.instance.allFinds();
      final before = CollectionStats.from(beforeFinds, widget.library);

      final path = await PhotoStore.save(widget.photoPath);
      await AppDb.instance.addFind(widget.card.id, path);

      final afterFinds = await AppDb.instance.allFinds();
      final after = CollectionStats.from(afterFinds, widget.library);
      final isNew = !before.labels.contains(widget.card.id);
      final times = afterFinds.where((f) => f.label == widget.card.id).length;
      final newBadges = BadgeCatalog.newlyUnlocked(before, after);

      if (!mounted) return;
      setState(() {
        _saving = false;
        _saved = true;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(isNew
              ? 'New! ${widget.card.name} is in your collection '
                  '(${after.distinct} of ${after.totalClasses})'
              : 'You found ${widget.card.name} again! You have $times of these.'),
        ),
      );
      for (final b in newBadges) {
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('New badge!', textAlign: TextAlign.center),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(b.emoji, style: const TextStyle(fontSize: 64)),
                Text(b.name, style: Theme.of(ctx).textTheme.headlineSmall),
                const SizedBox(height: 4),
                Text(b.description, textAlign: TextAlign.center),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Yay!'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: (_saving || _saved) ? null : _collect,
      icon: _saving
          ? const SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : Icon(_saved ? Icons.check_circle : Icons.add_circle),
      label: Text(_saved ? 'Collected!' : 'Collect it!'),
    );
  }
}