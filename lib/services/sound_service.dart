import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages low-intensity haptic feedback across the app with user-controlled
/// toggles persisted in SharedPreferences.
///
/// Background music and audio click chimes have been removed in favor of
/// subtle tactile haptics.
class SoundService {
  SoundService._();

  static final SoundService instance = SoundService._();

  static const String _kHapticKey = 'sound_sfx_enabled';

  final ValueNotifier<bool> sfxNotifier = ValueNotifier<bool>(true);

  bool _initialized = false;

  bool get _isTestEnv =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  bool get sfxEnabled => sfxNotifier.value;
  bool get hapticEnabled => sfxNotifier.value;

  Future<void> init() async {
    if (_initialized || _isTestEnv) return;
    _initialized = true;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      sfxNotifier.value = prefs.getBool(_kHapticKey) ?? true;
    } catch (_) {
      // Never block or crash app startup if preferences are unavailable.
    }
  }

  Future<void> setSfxEnabled(bool enabled) async {
    sfxNotifier.value = enabled;
    if (_isTestEnv) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kHapticKey, enabled);
    } catch (_) {}
  }

  /// Low-intensity selection haptic on button/tab taps.
  Future<void> playTap() async {
    if (_isTestEnv || !sfxNotifier.value) return;
    try {
      await HapticFeedback.selectionClick();
    } catch (_) {}
  }

  /// Gentle low-intensity impact haptic on screen/chart reveals.
  Future<void> playReveal() async {
    if (_isTestEnv || !sfxNotifier.value) return;
    try {
      await HapticFeedback.lightImpact();
    } catch (_) {}
  }
}
