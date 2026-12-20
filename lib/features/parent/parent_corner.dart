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

  Widget _heading(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 16, 8, 6),
        child: Text(
          text,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.bold),
        ),
      );

  Widget _para(String text) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        child: Text(text),
      );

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
          _heading('About Poke\u2019Vision'),
          _heading('Disclaimer'),
          _para('Photos and the collection stay on this phone. There are no '
              'accounts and no ads. The app recognises objects with a small AI '
              'model that runs on the phone itself, so it can sometimes be '
              'wrong. When it is not sure it says \u201CMystery find!\u201D. '
              'Sharp things such as knives and scissors always show \u201CAsk a '
              'grown-up\u201D. Please stay with your child while they play.'),
          _heading('How to play'),
          _para('1. Tap \u201CFind something!\u201D.'),
          _para('2. Point the camera at an object and tap the big round button.'),
          _para('3. The orange label tells what it is, and Buddy reads out '
              'fun facts.'),
          _para('4. Not right? Tap one of the other guesses.'),
          _para('5. Tap \u201CCollect it!\u201D to keep it in My Collection.'),
          _para('6. Open My Collection to see everything you found and the '
              'badges you won.'),
          _heading('Good to know'),
          _para('\u2022 Tap Buddy\u2019s face to hear the facts again. The '
              'speaker button turns the voice off.'),
          _para('\u2022 \u201CRobot eyes\u201D shows how a computer sees the '
              'outlines of things.'),
          _para('\u2022 Good light and a steady hand work best. A wobbly or '
              'dark photo asks the child to try again.'),
          _para('\u2022 The voice switch and the reset button are in this '
              'Parent corner.'),
        ],
      ),
    );
  }
}