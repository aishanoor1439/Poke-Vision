import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import '../data/app_db.dart';

/// The Talking Buddy: reads text aloud with the phone's own voice
/// (free, works offline). Remembers if the sound was switched off.
class TalkingBuddy {
  final FlutterTts _tts = FlutterTts();
  final ValueNotifier<bool> speaking = ValueNotifier<bool>(false);
  final ValueNotifier<bool> muted = ValueNotifier<bool>(false);
  bool _ready = false;
  bool _disposed = false;

  void _setSpeaking(bool v) {
    if (!_disposed) speaking.value = v;
  }

  void _saveMuted() {
    AppDb.instance
        .setSetting('muted', muted.value ? '1' : '0')
        .catchError((_) {});
  }

  Future<void> init() async {
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.42); // a little slower so children can follow
      await _tts.setPitch(1.25); // a little higher = friendlier
      await _tts.setVolume(1.0);
      _tts.setStartHandler(() => _setSpeaking(true));
      _tts.setCompletionHandler(() => _setSpeaking(false));
      _tts.setCancelHandler(() => _setSpeaking(false));
      _tts.setErrorHandler((message) {
        debugPrint('Talking Buddy error: $message');
        _setSpeaking(false);
      });
      _ready = true;
    } catch (e) {
      debugPrint('Talking Buddy could not start: $e');
    }
    try {
      final saved = await AppDb.instance.getSetting('muted');
      if (!_disposed) muted.value = saved == '1';
    } catch (_) {}
    if (!_disposed) muted.addListener(_saveMuted);
  }

  Future<void> speak(String text) async {
    if (_disposed || !_ready || muted.value || text.trim().isEmpty) return;
    try {
      await _tts.stop();
      await _tts.speak(text);
    } catch (e) {
      debugPrint('Talking Buddy could not speak: $e');
    }
  }

  Future<void> stop() async {
    try {
      await _tts.stop();
    } catch (_) {}
    _setSpeaking(false);
  }

  void toggleMute() {
    if (_disposed) return;
    muted.value = !muted.value;
    if (muted.value) stop();
  }

  void dispose() {
    _disposed = true;
    _tts.stop();
    speaking.dispose();
    muted.dispose();
  }
}