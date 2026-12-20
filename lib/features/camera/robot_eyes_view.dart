import 'dart:io';
import 'package:flutter/material.dart';
import '../../core/vision/robot_eyes.dart';

/// The photo (full screen) with a "Robot eyes" button that shows its outlines.
class RobotEyesView extends StatefulWidget {
  final String path;

  /// Called when the person switches Robot eyes on (true) or off (false)
  final ValueChanged<bool>? onToggled;
  const RobotEyesView({super.key, required this.path, this.onToggled});

  @override
  State<RobotEyesView> createState() => _RobotEyesViewState();
}

class _RobotEyesViewState extends State<RobotEyesView> {
  bool _on = false;
  bool _loading = false;
  RobotEyesResult? _result;

  Future<void> _toggle() async {
    if (_on) {
      setState(() => _on = false);
      widget.onToggled?.call(false);
      return;
    }
    if (_result != null) {
      setState(() => _on = true);
      widget.onToggled?.call(true);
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
      widget.onToggled?.call(true);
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
    final top = MediaQuery.of(context).padding.top;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (showEdges)
          Container(
            color: const Color(0xFF080C23),
            child: Image.memory(
              _result!.sobel,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),
          )
        else
          Image.file(File(widget.path), fit: BoxFit.cover),
        Positioned(
          top: top + 96,
          right: 12,
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: Colors.black54,
              foregroundColor: Colors.white,
            ),
            onPressed: _loading ? null : _toggle,
            icon: _loading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Text('\u{1F916}'),
            label: Text(_on ? 'Normal eyes' : 'Robot eyes'),
          ),
        ),
        if (showEdges)
          Positioned(
            top: top + 150,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.black54,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text(
                'Robots look for the outlines of things!',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontSize: 15),
              ),
            ),
          ),
      ],
    );
  }
}