import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/vision/robot_eyes.dart';

/// Shows the photo, with a "Robot eyes" button that shows it as glowing edges.
class RobotEyesView extends StatefulWidget {
  final String path;
  const RobotEyesView({super.key, required this.path});

  @override
  State<RobotEyesView> createState() => _RobotEyesViewState();
}

class _RobotEyesViewState extends State<RobotEyesView> {
  bool _on = false;
  bool _loading = false;
  int _mode = 0; // 0 = Sobel, 1 = Canny
  RobotEyesResult? _result;

  Future<void> _toggle() async {
    if (_on) {
      setState(() => _on = false);
      return;
    }
    if (_result != null) {
      setState(() => _on = true);
      return;
    }
    setState(() => _loading = true);
    try {
      final r = await RobotEyes.compute(widget.path);
      if (!mounted) return;
      setState(() {
        _result = r;
        _on = true;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Robot eyes problem: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final showEdges = _on && _result != null;
    final shade = Colors.black.withAlpha(160);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (showEdges)
          Image.memory(
            _mode == 0 ? _result!.sobel : _result!.canny,
            fit: BoxFit.contain,
            gaplessPlayback: true,
          )
        else
          Image.file(File(widget.path), fit: BoxFit.contain),
        if (showEdges)
          Positioned(
            top: 8,
            left: 8,
            right: 8,
            child: Column(
              children: [
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Sobel')),
                    ButtonSegment(value: 1, label: Text('Canny')),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (s) => setState(() => _mode = s.first),
                ),
                const SizedBox(height: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: shade,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _mode == 0
                        ? 'Robots look for edges first! Glowing lines show where the picture changes fast.'
                        : 'Canny draws thin, clean lines around the edges of things.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        Positioned(
          left: 8,
          bottom: 8,
          child: FilledButton.tonalIcon(
            onPressed: _loading ? null : _toggle,
            icon: _loading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('\u{1F916}'),
            label: Text(_on ? 'Normal eyes' : 'Robot eyes'),
          ),
        ),
      ],
    );
  }
}