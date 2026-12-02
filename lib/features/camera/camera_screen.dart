import 'dart:io';
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import '../../core/vision/photo_coach.dart';

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  CameraController? _controller;
  String? _error;
  XFile? _photo;
  CoachResult? _coach;
  bool _analyzing = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initCamera();
  }

  Future<void> _initCamera() async {
    try {
      final cameras = await availableCameras();
      if (cameras.isEmpty) {
        if (mounted) setState(() => _error = 'No camera found on this device.');
        return;
      }
      final back = cameras.firstWhere(
        (c) => c.lensDirection == CameraLensDirection.back,
        orElse: () => cameras.first,
      );
      final controller =
          CameraController(back, ResolutionPreset.high, enableAudio: false);
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() {
        _controller = controller;
        _error = null;
      });
    } on CameraException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.code == 'CameraAccessDenied'
            ? 'Please allow camera access in the phone settings.'
            : 'Camera problem: ${e.description ?? e.code}';
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive) {
      _controller?.dispose();
      _controller = null;
    } else if (state == AppLifecycleState.resumed && _controller == null) {
      _initCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || _busy) return;
    setState(() => _busy = true);
    try {
      final file = await c.takePicture();
      if (!mounted) return;
      setState(() {
        _photo = file;
        _coach = null;
        _analyzing = true;
      });
      final result = await PhotoCoach.analyze(file.path);
      if (mounted) {
        setState(() {
          _coach = result;
          _analyzing = false;
        });
      }
    } on CameraException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not take photo: ${e.description ?? e.code}')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _retake() {
    setState(() {
      _photo = null;
      _coach = null;
      _analyzing = false;
    });
  }

  void _useIt() {
    // Step 10 will send _coach!.rgb224 to the model
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Recognition comes in Step 10!')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Find something!')),
      body: SafeArea(
        child: _photo != null
            ? _buildPreview()
            : _error != null
                ? _buildError()
                : _buildCamera(),
      ),
    );
  }

  Widget _buildCamera() {
    final c = _controller;
    if (c == null || !c.value.isInitialized) {
      return const Center(child: CircularProgressIndicator());
    }
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Center(child: CameraPreview(c)),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
          child: ElevatedButton.icon(
            onPressed: _busy ? null : _takePhoto,
            icon: const Icon(Icons.camera_alt),
            label: const Text('Take a photo!'),
          ),
        ),
      ],
    );
  }

  Widget _buildPreview() {
    final coach = _coach;
    final good = coach?.isGood ?? false;
    return Column(
      children: [
        Expanded(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.file(File(_photo!.path), fit: BoxFit.contain),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: _analyzing
              ? const Padding(
                  padding: EdgeInsets.all(8),
                  child: CircularProgressIndicator(),
                )
              : coach == null
                  ? const SizedBox.shrink()
                  : Column(
                      children: [
                        Text(
                          coach.message,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        // Debug line for tuning (we will hide it later)
                        Text(
                          'sharpness ${coach.sharpness.toStringAsFixed(0)}'
                          '  |  brightness ${coach.brightness.toStringAsFixed(0)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
          child: Column(
            children: [
              if (good)
                ElevatedButton.icon(
                  onPressed: _useIt,
                  icon: const Icon(Icons.check_circle),
                  label: const Text('Looks good!'),
                ),
              if (good) const SizedBox(height: 12),
              ElevatedButton.icon(
                onPressed: _analyzing ? null : _retake,
                icon: const Icon(Icons.replay),
                label: const Text('Retake'),
              ),
              if (!good && coach != null) ...[
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _useIt,
                  child: const Text('Use it anyway'),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.no_photography, size: 72),
            const SizedBox(height: 16),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _initCamera,
              child: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}