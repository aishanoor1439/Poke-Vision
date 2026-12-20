import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/content/badges.dart';
import '../../core/content/card_library.dart';
import '../../core/data/app_db.dart';
import '../../core/theme/app_theme.dart';

class CollectionScreen extends StatefulWidget {
  const CollectionScreen({super.key});

  @override
  State<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends State<CollectionScreen> {
  CardLibrary? _lib;
  List<FindRecord> _finds = [];
  final Map<String, int> _counts = {};
  final Map<String, String> _latestPhoto = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final lib = await CardLibrary.load();
      final finds = await AppDb.instance.allFinds(); // newest first
      final counts = <String, int>{};
      final photos = <String, String>{};
      for (final f in finds) {
        counts[f.label] = (counts[f.label] ?? 0) + 1;
        if (f.photoPath != null) photos.putIfAbsent(f.label, () => f.photoPath!);
      }
      if (!mounted) return;
      setState(() {
        _lib = lib;
        _finds = finds;
        _counts
          ..clear()
          ..addAll(counts);
        _latestPhoto
          ..clear()
          ..addAll(photos);
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not open the collection: $e';
        _loading = false;
      });
    }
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
    return Scaffold(
      appBar: AppBar(title: const Text('My Collection')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(_error!, textAlign: TextAlign.center),
                  ),
                )
              : _buildBook(),
    );
  }

  Widget _buildBook() {
    final lib = _lib!;
    final stats = CollectionStats.from(_finds, lib);
    final cards = lib.all;
    final badges = BadgeCatalog.all;
    final theme = Theme.of(context);

    SliverGridDelegate grid(double ratio) =>
        SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: ratio,
        );

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${stats.distinct} of ${stats.totalClasses} found',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: stats.totalClasses == 0
                        ? 0
                        : stats.distinct / stats.totalClasses,
                    minHeight: 14,
                    color: AppTheme.orange,
                    backgroundColor: Colors.orange.shade100,
                  ),
                ),
                const SizedBox(height: 18),
                Text('My badges', style: theme.textTheme.titleMedium),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          sliver: SliverGrid(
            gridDelegate: grid(1.0),
            delegate: SliverChildBuilderDelegate(
              (context, i) => _badgeTile(badges[i], badges[i].test(stats)),
              childCount: badges.length,
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text('The book', style: theme.textTheme.titleMedium),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          sliver: SliverGrid(
            gridDelegate: grid(0.85),
            delegate: SliverChildBuilderDelegate(
              (context, i) => _tile(cards[i]),
              childCount: cards.length,
            ),
          ),
        ),
      ],
    );
  }

  Widget _badgeTile(BadgeDef b, bool unlocked) {
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () => showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('${unlocked ? b.emoji : '\u{1F512}'} ${b.name}'),
          content: Text(unlocked ? b.description : 'To get it: ${b.description}'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('OK'),
            ),
          ],
        ),
      ),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: unlocked ? const Color(0xFFFFF3D6) : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: unlocked ? const Color(0xFFFFB300) : Colors.grey.shade400,
            width: 2.5,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(unlocked ? b.emoji : '\u{1F512}',
                style: const TextStyle(fontSize: 30)),
            const SizedBox(height: 4),
            Text(
              b.name,
              maxLines: 2,
              textAlign: TextAlign.center,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: unlocked ? null : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tile(CardInfo c) {
    final count = _counts[c.id] ?? 0;
    final found = count > 0;
    final color = _colorFor(c.category);
    final theme = Theme.of(context);
    return GestureDetector(
      onTap: () {
        if (found) {
          _showDetail(c);
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Not found yet. Go and find it!')),
          );
        }
      },
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: found ? color.shade50 : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: found ? color.shade300 : Colors.grey.shade400,
            width: 3,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              found ? c.emoji : '\u2753',
              style: TextStyle(
                fontSize: 36,
                color: found ? null : Colors.grey.shade500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              found ? c.name : '???',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            if (found && count > 1)
              Text('x$count', style: theme.textTheme.bodySmall),
          ],
        ),
      ),
    );
  }

  void _showDetail(CardInfo c) {
    final color = _colorFor(c.category);
    final photo = _latestPhoto[c.id];
    final count = _counts[c.id] ?? 0;
    final theme = Theme.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (photo != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: Image.file(
                    File(photo),
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            Text(c.emoji, style: const TextStyle(fontSize: 48)),
            Text(
              c.name,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: color.shade900,
              ),
            ),
            const SizedBox(height: 4),
            Chip(
              label: Text(c.category),
              backgroundColor: color.shade100,
              side: BorderSide.none,
            ),
            const SizedBox(height: 8),
            for (final f in c.facts)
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
            const SizedBox(height: 8),
            Text(
              count == 1 ? 'Found once' : 'Found $count times',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}