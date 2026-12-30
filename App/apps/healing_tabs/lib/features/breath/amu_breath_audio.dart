import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../core/audio/app_audio_coordinator.dart';
import '../tabs/home/home_scene_catalog.dart';

/// A foreground envelope for one breathing exercise. The animation clock
/// drives [sync]; no audio timer or second player can drift from the scene.
class AmuBreathAudio {
  AmuBreathAudio({required this.night, AppAudioCoordinator? coordinator})
    : _audio =
          coordinator ??
          (Get.isRegistered<AppAudioCoordinator>()
              ? Get.find<AppAudioCoordinator>()
              : null);

  final bool night;
  final AppAudioCoordinator? _audio;
  final _failed = ValueNotifier(false);
  ValueListenable<bool> get failed => _failed;

  int? _version;
  bool _borrowed = false;
  bool _pausedHere = false;
  bool _disposed = false;
  bool _audible = false;
  bool _muted = false;
  bool _finished = false;
  double _gain = 0, _dry = 0;
  double? _written;

  // One native operation at a time. Keep only the newest frame if loading or
  // a platform write takes longer than a display tick.
  bool _dirty = false;
  Future<void>? _pending;

  void sync({
    required bool playing,
    required bool muted,
    required double expansion,
    required double fade,
    bool ended = false,
  }) {
    if (_disposed) return;
    _muted = muted;
    if (ended) {
      unawaited(close());
      return;
    }
    if (!playing && _version == null && !_audible) return;
    if (_version != null && _version != _audio?.sourceVersion) return;
    final audible = playing && !muted;
    // Approximately 8 dB of variation. Both bundled recordings are quiet;
    // the night recording is naturally louder so use a lower ceiling.
    final level = (night ? .22 : .34) * (1 + 1.5 * expansion.clamp(0.0, 1.0));
    final mix = fade.clamp(0.0, 1.0);
    _dry = 1 - mix;
    _gain = level * mix;
    if (audible == _audible && !_finished) {
      if (audible && _target == _written) return;
      if (!audible && _audio?.isPlaying.value != true) return;
    }
    if (audible && !_audible) _failed.value = false;
    _finished = false;
    _audible = audible;
    if (!_failed.value) unawaited(_schedule());
  }

  // Crossfade an existing soundscape to and from the exercise envelope.
  // A temporary track instead fades to and from silence.
  double get _target => ((_gain + (_borrowed ? _dry : 0)) * 256).round() / 256;

  Future<void> _schedule() {
    _dirty = true;
    return _pending ??= Future<void>.microtask(_drain);
  }

  Future<void> _drain() async {
    try {
      while (_dirty) {
        _dirty = false;
        try {
          if (_finished) {
            await _release();
          } else {
            await _apply();
          }
        } catch (_) {
          await _release();
          if (!_disposed && !_finished) {
            _dirty = false;
            _failed.value = true;
          }
        }
      }
    } finally {
      _pending = null;
    }
  }

  Future<void> _apply() async {
    final audio = _audio;
    if (audio == null) {
      if (_audible) throw StateError('No audio coordinator');
      return;
    }
    if (_version == null) {
      _borrowed = audio.isPlaying.value;
      if (_borrowed) {
        _version = audio.sourceVersion;
      } else {
        if (!_audible) return;
        final scene = HomeSceneCatalog.scenes.firstWhere(
          (s) => s.id == (night ? 'lakeside_moon' : 'forest_stream'),
        );
        // Start silent, including during a delayed load that outlives the UI.
        final prepared = audio.playHomeScene(
          scene.id,
          scene.soundAsset,
          initialGain: 0,
        );
        _version = audio.sourceVersion;
        _written = 0;
        await prepared;
      }
    }
    // A newer player / even a reload of the same sound has priority.
    if (_version != audio.sourceVersion || _finished) return;
    if (!_audible) {
      if (audio.isPlaying.value) {
        _pausedHere = true;
        await audio.pause();
      }
      return;
    }
    final target = _target;
    if (target != _written) {
      _written = target;
      await audio.setSessionGain(target);
    }
    // Never undo an external pause (e.g. a phone call).
    if (_pausedHere &&
        _audible &&
        !_finished &&
        _version == audio.sourceVersion) {
      _pausedHere = false;
      await audio.resume();
    }
  }

  // An early exit can occur mid-inhale. Return to the dry track (or
  // silence) over 240 ms without introducing a second clock during practice.
  Future<void> _fadeOut(AppAudioCoordinator audio, int version) async {
    if (_borrowed && _muted && audio.isPlaying.value) {
      await audio.pause();
      return;
    }
    var start = _written ?? 1;
    if (_borrowed && _pausedHere && !_muted) {
      start = 0;
      await audio.setSessionGain(0);
      if (audio.sourceVersion != version) return;
      await audio.resume();
    }
    if (!audio.isPlaying.value || !audio.hasSessionGain) return;
    final change = (_borrowed ? 1.0 : 0.0) - start;
    if (change.abs() < .01) return;
    for (var step = 1; step <= 10; step++) {
      if (_disposed || !_finished) return;
      await Future<void>.delayed(const Duration(milliseconds: 24));
      if (_disposed || !_finished || audio.sourceVersion != version) return;
      final t = step / 10;
      await audio.setSessionGain(start + change * t * t * (3 - 2 * t));
    }
  }

  Future<void> _release() async {
    final audio = _audio;
    final version = _version;
    _version = null;
    try {
      if (audio == null || version == null || version != audio.sourceVersion) {
        return;
      }
      try {
        if (_finished && !_disposed) await _fadeOut(audio, version);
      } finally {
        if (audio.sourceVersion == version) {
          if (_borrowed || audio.activeOwner.value == AppAudioOwner.none) {
            await audio.restoreSessionGain();
          } else {
            await audio.releaseOwner(AppAudioOwner.homeScene);
          }
        }
      }
    } catch (_) {
      // Avoid propagating platform failures into the exercise or its receipt.
      if (!_disposed) _failed.value = true;
    } finally {
      _pausedHere = false;
      _written = null;
    }
  }

  /// Saving, leaving and disposing share a single release of the same source.
  Future<void> close() {
    if (_finished) return _pending ?? Future<void>.value();
    _finished = true;
    _audible = false;
    return _schedule();
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    unawaited(close());
    _failed.dispose();
  }
}
