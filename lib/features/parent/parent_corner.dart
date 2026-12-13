import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/data/app_db.dart';
import '../../core/data/photo_store.dart';

/// Asks a small maths question first: only a grown-up should get in.
Future<void> openParentCorner(BuildContext context) async {
  final rnd = math.Random();
  final a = 6 + rnd.nextInt(5); // 6..10
  final b = 7 + rnd.nextInt(6); // 7..12
  final controller = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Grown-ups only'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('What is $a + $b?'),
          const SizedBox(height: 8),
          TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            autofocus: true,
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.pop(ctx, int.tryParse(controller.text.trim()) == a + b),
          child: const Text('OK'),
        ),
      ],
    ),
  );
  if (!context.mounted) return;
  if (ok == true) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ParentCornerScreen()),
    );
  } else if (ok == false) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('That is not right. Ask a grown-up!')),
    );
  }
}

class ParentCornerScreen extends StatefulWidget {
  const ParentCornerScreen({super.key});

  @override
  State<ParentCornerScreen> createState() => _ParentCornerScreenState();
}

class _ParentCornerScreenState extends State<ParentCornerScreen> {
  bool _soundOn = true;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final v = await AppDb.instance.getSetting('muted');
    if (!mounted) return;
    setState(() {
      _soundOn = v != '1';
      _loaded = true;
    });
  }

  Future<void> _setSound(bool on) async {
    setState(() => _soundOn = on);
    await AppDb.instance.setSetting('muted', on ? '0' : '1');
  }

  Future<void> _reset() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete everything?'),
        content: const Text(
            'This removes all finds and photos from this phone. '
            'It cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (sure != true) return;
    await AppDb.instance.deleteAllFinds();
    await PhotoStore.deleteAll();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('The collection is empty again.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Parent corner')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SwitchListTile(
            title: const Text('Talking Buddy voice'),
            subtitle: const Text('Reads the cards aloud'),
            value: _soundOn,
            onChanged: _loaded ? _setSound : null,
          ),
          ListTile(
            leading: const Icon(Icons.delete_outline, color: Colors.red),
            title: const Text('Reset my collection'),
            subtitle: const Text('Deletes all finds and photos'),
            onTap: _reset,
          ),
          const Divider(),
          const Padding(
            padding: EdgeInsets.all(8),
            child: Text(
              'About Poke\u2019Vision\n\n'
              'Photos and the collection stay on this phone. '
              'There are no accounts and no ads. The app recognises objects '
              'with a small AI model that runs on the phone itself.',
            ),
          ),
        ],
      ),
    );
  }
}