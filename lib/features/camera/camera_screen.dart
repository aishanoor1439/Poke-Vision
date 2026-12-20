import 'dart:async';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sensors_plus/sensors_plus.dart';
import '../../core/app_config.dart';
import '../../core/content/card_library.dart';
import '../../core/content/discovery.dart';
import '../../core/ml/classifier.dart';
import '../../core/routes.dart';
import '../../core/theme/app_theme.dart';
import '../../core/ui/app_images.dart';
import '../../core/ui/buddy_face.dart';
import '../../core/vision/photo_coach.dart';
import '../../core/voice/talking_buddy.dart';
import 'card_shuffle.dart';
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

  // The card shuffle plays for at least this long, so it never flashes by
  static const int minScanMs = 2300;

  CameraController? _controller;
  String? _error;
  XFile? _photo;
  CoachResult? _coach;
  bool _analyzing = false;
  bool _busy = false;
  int _scanStartMs = 0; // when the card shuffle started
  int _scanId = 0; // changes on every new scan, so old results are ignored
  bool _robotOn = false; // Robot eyes showing: hide the card, show only the outlines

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

  bool get _shaky => _shake != null && _shake! > shakeThreshold;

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
      // No gyroscope on this phone: shake is ignored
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
        _scanStartMs = _clock.elapsedMilliseconds;
        _scanId++;
      });
      final result = await PhotoCoach.analyze(file.path);
      if (!mounted) return;
      setState(() {
        _coach = result;
        _analyzing = false;
      });
      // a good photo is recognised straight away, like in the video
      if (result.isGood && !_shaky) unawaited(_recognize());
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
      _scanId++;
      _robotOn = false;
      _photo = null;
      _coach = null;
      _shake = null;
      _discovery = null;
      _recognizing = false;
      _analyzing = false;
    });
  }

  void _onClose() {
    if (_photo != null) {
      _retake();
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _recognize() async {
    final coach = _coach;
    final clf = _classifier;
    final lib = _library;
    if (coach == null || coach.rgb224.isEmpty) return;
    if (clf == null || lib == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Getting ready, try again in a moment.')),
      );
      return;
    }
    final scanId = _scanId;
    setState(() {
      _recognizing = true;
      _discovery = null;
    });
    // let the card shuffle draw before the model starts working
    await Future<void>.delayed(const Duration(milliseconds: 50));
    try {
      final sw = Stopwatch()..start();
      final preds = clf.classify(coach.rgb224);
      sw.stop();
      if (!mounted || scanId != _scanId) return;
      final decision = DiscoverySafety.decide(preds, lib);
      // keep shuffling until the minimum time is up, then reveal
      final wait = minScanMs - (_clock.elapsedMilliseconds - _scanStartMs);
      if (wait > 0) await Future<void>.delayed(Duration(milliseconds: wait));
      if (!mounted || scanId != _scanId) return;
      setState(() {
        _discovery = decision;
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

  void _useAnyway() {
    _scanStartMs = _clock.elapsedMilliseconds;
    _recognize();
  }

  // ---------------------------------------------------------------- UI

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(
              child: _photo != null
                  ? RobotEyesView(
                      key: ValueKey(_photo!.path),
                      path: _photo!.path,
                      onToggled: (on) {
                        if (mounted) setState(() => _robotOn = on);
                      },
                    )
                  : _buildCameraPreview(),
            ),
            // card shuffle while the app is working it out
            Positioned.fill(
              child: Visibility(
                visible: !_robotOn,
                maintainState: true,
                maintainAnimation: true,
                child: _buildScanLayer(),
              ),
            ),
            // the reveal: card in focus + "It's ...!" banner
            if (_photo != null && _discovery != null)
              Positioned.fill(
                // kept alive (just hidden) so the card does not replay when
                // Robot eyes is switched off again
                child: Visibility(
                  visible: !_robotOn,
                  maintainState: true,
                  maintainAnimation: true,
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
              ),
            Positioned(top: 0, left: 0, right: 0, child: _buildTopBar()),
            _buildBottom(),
          ],
        ),
      ),
    );
  }

  Widget _buildCameraPreview() {
    if (_error != null) return _buildError();
    final c = _controller;
    if (c == null || !c.value.isInitialized) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }
    final ps = c.value.previewSize;
    if (ps == null) return CameraPreview(c);
    return ClipRect(
      child: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(
            width: ps.height,
            height: ps.width,
            child: CameraPreview(c),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    const shadow = [Shadow(blurRadius: 6, color: Colors.black54)];
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _roundButton(Icons.close, _onClose),
            const Expanded(
              child: Column(
                children: [
                  Text(
                    'Poke\u2019Vision',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      shadows: shadow,
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'What is that?',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      shadows: shadow,
                    ),
                  ),
                ],
              ),
            ),
            _roundImageButton(AppImages.pokeFolder, () {
              Navigator.pushNamed(context, AppRoutes.collection);
            }),
          ],
        ),
      ),
    );
  }

  Widget _roundButton(IconData icon, VoidCallback onTap) {
    return Material(
      color: Colors.black38,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Icon(icon, color: Colors.white),
        ),
      ),
    );
  }

  Widget _buildScanLayer() {
    final scanning =
        _photo != null && _discovery == null && (_analyzing || _recognizing);
    return IgnorePointer(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        layoutBuilder: (current, previous) => Stack(
          fit: StackFit.expand,
          children: [...previous, if (current != null) current],
        ),
        child: scanning
            ? CardShuffleOverlay(
                key: ValueKey('scan-$_scanId'),
                library: _library,
              )
            : const SizedBox.shrink(key: ValueKey('idle')),
      ),
    );
  }

  Widget _roundImageButton(String asset, VoidCallback onTap) {
    return Material(
      color: Colors.black38,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: Image.asset(asset, fit: BoxFit.contain),
          ),
        ),
      ),
    );
  }

  Widget _buildBottom() {
    if (_photo == null) return _buildShutter();
    if (_discovery != null || _analyzing || _recognizing) {
      // the card shuffle / reveal covers the screen
      return const Positioned(
          left: 0, right: 0, bottom: 0, child: SizedBox.shrink());
    }
    return _buildWarning();
  }

  Widget _buildShutter() {
    if (_error != null || _controller == null) {
      return const Positioned(left: 0, right: 0, bottom: 0, child: SizedBox());
    }
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black45,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Point at something and tap!',
                  style: TextStyle(color: Colors.white, fontSize: 16),
                ),
              ),
              const SizedBox(height: 16),
              GestureDetector(
                onTap: _busy ? null : _takePhoto,
                child: Container(
                  width: 84,
                  height: 84,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border: Border.all(color: AppTheme.orange, width: 8),
                  ),
                  child: _busy
                      ? const Padding(
                          padding: EdgeInsets.all(22),
                          child: CircularProgressIndicator(strokeWidth: 4),
                        )
                      : const Icon(Icons.camera_alt,
                          color: AppTheme.orange, size: 34),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildWarning() {
    final coach = _coach;
    var message = 'Oops! Let\u2019s try again!';
    if (coach != null) {
      final other = coach.quality == PhotoQuality.tooDark ||
          coach.quality == PhotoQuality.tooBright ||
          coach.quality == PhotoQuality.unreadable;
      message = other
          ? coach.message
          : 'Hold still! Your photo is a little wobbly. Let\u2019s try again!';
    }
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: Container(
        padding: EdgeInsets.fromLTRB(
            18, 18, 18, 14 + MediaQuery.of(context).padding.bottom),
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                const BuddyFace(size: 64),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(message,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
              ],
            ),
            if (kShowDebug && coach != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'sharpness ${coach.sharpness.toStringAsFixed(0)}'
                  '  |  brightness ${coach.brightness.toStringAsFixed(0)}'
                  '  |  shake ${_shake == null ? 'n/a' : _shake!.toStringAsFixed(2)}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            const SizedBox(height: 14),
            ElevatedButton.icon(
              onPressed: _retake,
              icon: const Icon(Icons.replay),
              label: const Text('Try again'),
            ),
            TextButton(
              onPressed: _useAnyway,
              child: const Text('Use it anyway'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return Container(
      color: Colors.black87,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.no_photography, size: 72, color: Colors.white),
              const SizedBox(height: 16),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 16),
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _initCamera,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}