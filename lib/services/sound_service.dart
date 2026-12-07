import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages spiritual ambient background music (432 Hz Tanpura/Om drone) and
/// sacred chime sound effects across the app, with user-controlled toggles
/// persisted in SharedPreferences.
class SoundService {
  SoundService._();

  static final SoundService instance = SoundService._();

  static const String _kBgmKey = 'sound_bgm_enabled';
  static const String _kSfxKey = 'sound_sfx_enabled';

  final ValueNotifier<bool> bgmNotifier = ValueNotifier<bool>(true);
  final ValueNotifier<bool> sfxNotifier = ValueNotifier<bool>(true);

  AudioPlayer? _bgmPlayer;
  AudioPlayer? _sfxPlayer;
  bool _initialized = false;
  bool _bgmPlaying = false;

  bool get _isTestEnv =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  bool get bgmEnabled => bgmNotifier.value;
  bool get sfxEnabled => sfxNotifier.value;

  Future<void> init() async {
    if (_initialized || _isTestEnv) return;
    _initialized = true;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      bgmNotifier.value = prefs.getBool(_kBgmKey) ?? true;
      sfxNotifier.value = prefs.getBool(_kSfxKey) ?? true;
      _bgmPlayer = AudioPlayer();
      _sfxPlayer = AudioPlayer();
      await _bgmPlayer!.setReleaseMode(ReleaseMode.loop);
      await _bgmPlayer!.setVolume(0.28);
      await _sfxPlayer!.setVolume(0.45);
      if (bgmNotifier.value) {
        await startBgm();
      }
    } catch (_) {
      // Never block or crash app startup if audio plugin is unavailable.
    }
  }

  Future<void> startBgm() async {
    if (_isTestEnv || !bgmNotifier.value || _bgmPlaying) return;
    try {
      _bgmPlayer ??= AudioPlayer();
      await _bgmPlayer!.setReleaseMode(ReleaseMode.loop);
      await _bgmPlayer!.setVolume(0.28);
      await _bgmPlayer!.play(AssetSource('audio/spiritual_bgm.wav'));
      _bgmPlaying = true;
    } catch (_) {}
  }

  Future<void> stopBgm() async {
    if (_isTestEnv) return;
    try {
      await _bgmPlayer?.pause();
      _bgmPlaying = false;
    } catch (_) {}
  }

  Future<void> toggleBgm() async {
    await setBgmEnabled(!bgmNotifier.value);
  }

  Future<void> setBgmEnabled(bool enabled) async {
    bgmNotifier.value = enabled;
    if (_isTestEnv) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kBgmKey, enabled);
      if (enabled) {
        await startBgm();
      } else {
        await stopBgm();
      }
    } catch (_) {}
  }

  Future<void> setSfxEnabled(bool enabled) async {
    sfxNotifier.value = enabled;
    if (_isTestEnv) return;
    try {
      final SharedPreferences prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_kSfxKey, enabled);
    } catch (_) {}
  }

  Future<void> playTap() async {
    if (_isTestEnv || !sfxNotifier.value) return;
    try {
      _sfxPlayer ??= AudioPlayer();
      await _sfxPlayer!.stop();
      await _sfxPlayer!.play(AssetSource('audio/chime_tap.wav'));
    } catch (_) {}
  }

  Future<void> playReveal() async {
    if (_isTestEnv || !sfxNotifier.value) return;
    try {
      _sfxPlayer ??= AudioPlayer();
      await _sfxPlayer!.stop();
      await _sfxPlayer!.play(AssetSource('audio/sacred_reveal.wav'));
    } catch (_) {}
  }
}
