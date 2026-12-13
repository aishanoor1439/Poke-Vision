import 'dart:async';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../../core/content/card_library.dart';
import '../../core/content/discovery.dart';
import '../../core/ml/classifier.dart';
import '../../core/vision/photo_coach.dart';
import '../../core/voice/talking_buddy.dart';
import 'result_panel.dart';
import 'robot_eyes_view.dart';

class _GyroSample {
  final int t; // milliseconds
  final double mag; // rotation speed in rad/s
  const _GyroSample(this.t, this.mag);
}

class CameraScreen extends StatefulWidget {
  const CameraScreen({super.key});

  @override
  State<CameraScreen> createState() => _CameraScreenState();
}

class _CameraScreenState extends State<CameraScreen>
    with WidgetsBindingObserver {
  // Hand-shake limit in rad/s (needs a gyroscope; phones without one show "n/a")
  static const double shakeThreshold = 0.35;

  CameraController? _controller;
  String? _error;
  XFile? _photo;
  CoachResult? _coach;
  bool _analyzing = false;
  bool _busy = false;

  // Model, content and voice (Steps 10, 11, 12)
  Classifier? _classifier;
  CardLibrary? _library;
  Discovery? _discovery;
  bool _recognizing = false;
  int? _inferenceMs;
  final TalkingBuddy _buddy = TalkingBuddy();

  final Stopwatch _clock = Stopwatch()..start();
  final List<_GyroSample> _gyro = [];
  StreamSubscription<GyroscopeEvent>? _gyroSub;
  double? _shake;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _startGyro();
    _initCamera();
    _loadModel();
    _buddy.init();
  }

  Future<void> _loadModel() async {
    try {
      final c = await Classifier.load();
      final lib = await CardLibrary.load();
      final missing = lib.missing(c.labels);
      if (missing.isNotEmpty) debugPrint('Cards missing for: $missing');
      if (!mounted) {
        c.close();
        return;
      }
      setState(() {
        _classifier = c;
        _library = lib;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Model problem: $e')),
        );
      }
    }
  }

  void _startGyro() {
    try {
      _gyroSub = gyroscopeEvents.listen(
        (e) {
          final t = _clock.elapsedMilliseconds;
          _gyro.add(
              _GyroSample(t, math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z)));
          while (_gyro.isNotEmpty && t - _gyro.first.t > 2000) {
            _gyro.removeAt(0);
          }
        },
        onError: (_) {},
        cancelOnError: true,
      );
    } catch (_) {
      // No gyroscope on this phone: shake will show "n/a" and is ignored
    }
  }

  double? _maxShake(int fromMs, int toMs) {
    double? best;
    for (final s in _gyro) {
      if (s.t >= fromMs && s.t <= toMs) {
        if (best == null || s.mag > best) best = s.mag;
      }
    }
    return best;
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
      _buddy.stop();
    } else if (state == AppLifecycleState.resumed && _controller == null) {
      _initCamera();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _gyroSub?.cancel();
    _controller?.dispose();
    _classifier?.close();
    _buddy.dispose();
    super.dispose();
  }

  Future<void> _takePhoto() async {
    final c = _controller;
    if (c == null || !c.value.isInitialized || _busy) return;
    setState(() => _busy = true);
    try {
      final t0 = _clock.elapsedMilliseconds;
      final file = await c.takePicture();
      final t1 = _clock.elapsedMilliseconds;
      final shake = _maxShake(t0 - 300, t1);
      if (!mounted) return;
      setState(() {
        _photo = file;
        _coach = null;
        _shake = shake;
        _discovery = null;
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
    _buddy.stop();
    setState(() {
      _photo = null;
      _coach = null;
      _shake = null;
      _discovery = null;
      _recognizing = false;
      _analyzing = false;
    });
  }

  Future<void> _recognize() async {
    final coach = _coach;
    final clf = _classifier;
    final lib = _library;
    if (coach == null || coach.rgb224.isEmpty) return;
    if (clf == null || lib == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The model is not ready yet, try again.')),
      );
      return;
    }
    setState(() {
      _recognizing = true;
      _discovery = null;
    });
    // let the spinner draw before the model starts working
    await Future<void>.delayed(const Duration(milliseconds: 50));
    try {
      final sw = Stopwatch()..start();
      final preds = clf.classify(coach.rgb224);
      sw.stop();
      if (!mounted) return;
      setState(() {
        _discovery = DiscoverySafety.decide(preds, lib);
        _inferenceMs = sw.elapsedMilliseconds;
        _recognizing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _recognizing = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not recognise: $e')),
      );
    }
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
    final showingResults = _discovery != null;
    return Column(
      children: [
        Expanded(
          flex: showingResults ? 2 : 1,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: RobotEyesView(
                key: ValueKey(_photo!.path),
                path: _photo!.path,
              ),
            ),
          ),
        ),
        if (showingResults)
          Expanded(
            flex: 4,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
              child: ResultPanel(
                key: ValueKey(_discovery),
                discovery: _discovery!,
                buddy: _buddy,
                inferenceMs: _inferenceMs,
                onRetake: _retake,
                photoPath: _photo!.path,
                library: _library!,
              ),
            ),
          )
        else
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
            child: _recognizing
                ? _buildBusy('Looking closely...')
                : _analyzing
                    ? _buildBusy('Checking your photo...')
                    : _buildCoachPanel(),
          ),
      ],
    );
  }

  Widget _buildBusy(String text) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const CircularProgressIndicator(),
        const SizedBox(height: 8),
        Text(text, style: Theme.of(context).textTheme.titleMedium),
      ],
    );
  }

  Widget _buildCoachPanel() {
    final coach = _coach;
    if (coach == null) {
      return ElevatedButton.icon(
        onPressed: _retake,
        icon: const Icon(Icons.replay),
        label: const Text('Retake'),
      );
    }
    final shaky = _shake != null && _shake! > shakeThreshold;
    final good = coach.isGood && !shaky;

    final otherProblem = coach.quality == PhotoQuality.tooDark ||
        coach.quality == PhotoQuality.tooBright ||
        coach.quality == PhotoQuality.unreadable;
    final String message;
    if (otherProblem) {
      message = coach.message;
    } else if (shaky || coach.quality == PhotoQuality.blurry) {
      message = 'Hold still! Your photo is a little wobbly. Let\u2019s try again!';
    } else {
      message = coach.message;
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        // Debug line for tuning (we will hide it later)
        Text(
          'sharpness ${coach.sharpness.toStringAsFixed(0)}'
          '  |  brightness ${coach.brightness.toStringAsFixed(0)}'
          '  |  shake ${_shake == null ? 'n/a' : _shake!.toStringAsFixed(2)}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 12),
        if (good)
          ElevatedButton.icon(
            onPressed: _recognize,
            icon: const Icon(Icons.check_circle),
            label: const Text('Looks good!'),
          ),
        if (good) const SizedBox(height: 12),
        ElevatedButton.icon(
          onPressed: _retake,
          icon: const Icon(Icons.replay),
          label: const Text('Retake'),
        ),
        if (!good) ...[
          const SizedBox(height: 12),
          TextButton(
            onPressed: _recognize,
            child: const Text('Use it anyway'),
          ),
        ],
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