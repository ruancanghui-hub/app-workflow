import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:get/get.dart';

import '../../data/health/playback_window_recorder.dart';
import '../../domain/models/sound_asset.dart';
import '../../domain/services/sound_audio_player.dart';
import '../../features/tabs/home/home_scene_controller.dart';
import 'healing_audio_handler.dart';

enum AppAudioOwner { none, homeScene, player }

/// 全局唯一音频会话：应用内持续播放，仅在新音频明确开播时替换。
class AppAudioCoordinator extends GetxService {
  AppAudioCoordinator(this._player) {
    _playingSub = _player.playingStream.listen(_onEnginePlaying);
    final events = _events;
    if (events != null) {
      _interruptionSub = events.interruptions.listen((_) {
        // Cancels a pending activation or beforeHomeResume, even when the
        // decoder is still paused and cannot emit another "false" event.
        ++_transportVersion;
        unawaited(_syncPlayerHeartRate(playing: false));
      });
    }
  }

  final SoundAudioPlayer _player;
  StreamSubscription<bool>? _playingSub;
  StreamSubscription<void>? _interruptionSub;

  final activeOwner = AppAudioOwner.none.obs;
  final activeContentId = RxnString();
  final isPlaying = false.obs;
  final nowPlayingTitle = RxnString();
  final nowPlayingSubtitle = RxnString();
  final nowPlayingCover = RxnString();

  /// Engine position for lock-screen / notification progress.
  Stream<Duration> get positionStream => _player.positionStream;

  SoundPlaybackEvents? get _events =>
      _player is SoundPlaybackEvents ? _player as SoundPlaybackEvents : null;

  Stream<Duration> get positionDiscontinuities =>
      _events?.positionDiscontinuities ?? const Stream.empty();

  Future<Duration> get position => _player.position;

  Duration? get duration => _player.duration;

  /// `sleep` / `meditation` 等；仅冥想落播放时间窗。
  String? _playerScenario;
  var _playerWindowActive = false;

  bool get hasPlayerSession =>
      activeOwner.value == AppAudioOwner.player &&
      (activeContentId.value?.isNotEmpty ?? false);

  /// A background layer (e.g. a breathing exercise) does not opt in unless
  /// the caller supplies a title. It remains independent of the mini player.
  bool get hasSystemMediaSession =>
      hasPlayerSession ||
      (activeOwner.value == AppAudioOwner.homeScene &&
          (activeContentId.value?.isNotEmpty ?? false) &&
          (nowPlayingTitle.value?.trim().isNotEmpty ?? false));

  bool get _shouldRecordMeditationWindow => _playerScenario == 'meditation';

  void _onEnginePlaying(bool playing) {
    if (activeOwner.value == AppAudioOwner.none) {
      if (isPlaying.value) isPlaying.value = false;
      return;
    }
    if (isPlaying.value != playing) {
      isPlaying.value = playing;
      _syncHomeSoundEnabled();
    }
    // 不在此联动心率：playingStream 与 stop()/play() 时序交错时，
    // 晚到的 false 会把刚 acquire 的监测关掉。
  }

  // A gain envelope belongs to exactly one source, even when another page
  // replaces it with the same asset ID. Reset it before the next track plays.
  int _sourceVersion = 0;
  int get sourceVersion => _sourceVersion;
  Future<void> setNatureLevels({
    required double wind,
    required double rain,
    required double stream,
  }) async {
    final mixer = _player;
    if (mixer is! NatureMixer) throw UnsupportedError('No nature mixer');
    await (mixer as NatureMixer).setNatureLevels(
      wind: wind,
      rain: rain,
      stream: stream,
    );
  }

  /// Reapply scene settings before an in-app or system resume.
  Future<void> Function()? beforeHomeResume;

  bool get hasSessionGain => _baseline != null;
  double? _baseline;
  Future<void>? _gainWrite;

  Future<void> setSessionGain(double gain) async {
    final player = _player;
    if (player is! SoundAudioVolume) return;
    _baseline ??= player.volume;
    _gainWrite = player.setVolume(_baseline! * gain.clamp(0.0, 1.0));
    await _gainWrite;
  }

  Future<void> restoreSessionGain() async {
    final player = _player;
    final baseline = _baseline;
    if (player is! SoundAudioVolume || baseline == null) return;
    try {
      await _gainWrite;
    } catch (_) {
      // A rejected platform write must not prevent restoring user volume.
    }
    _gainWrite = null;
    _baseline = null;
    await player.setVolume(baseline);
  }

  Future<void> playHomeScene(
    String sceneId,
    String assetPath, {
    double? initialGain,
    String? title,
    String? subtitle,
    String? coverImageAsset,
  }) => _replaceSource(
    owner: AppAudioOwner.homeScene,
    id: sceneId,
    prepare: () => _player.prepareAsset(assetPath),
    initialGain: initialGain,
    title: title,
    subtitle: subtitle,
    cover: coverImageAsset,
  );

  Future<void> playSoundAsset(
    String soundId,
    SoundAsset asset, {
    String? title,
    String? subtitle,
    String? coverImageAsset,
    String scenario = 'sleep',
  }) => _replaceSource(
    owner: AppAudioOwner.player,
    id: soundId,
    prepare: () => _player.prepare(asset),
    title: title == null || title.trim().isEmpty ? asset.title : title,
    subtitle: subtitle ?? asset.subtitle,
    cover: coverImageAsset,
    scenario: scenario,
  );

  Future<void> _replaceSource({
    required AppAudioOwner owner,
    required String id,
    required Future<void> Function() prepare,
    double? initialGain,
    String? title,
    String? subtitle,
    String? cover,
    String? scenario,
  }) async {
    final version = ++_sourceVersion;
    final command = ++_transportVersion;
    final previousWindow = _syncPlayerHeartRate(playing: false);
    // A lock-screen command during loading must never start the old decoder.
    _clearSession();
    try {
      await Future.wait([previousWindow, _player.stop()]);
      if (version != _sourceVersion) return;
      await restoreSessionGain();
      if (version != _sourceVersion) return;
      if (owner == AppAudioOwner.player &&
          Get.isRegistered<HealingAudioHandler>()) {
        await Get.find<HealingAudioHandler>().ensureNotificationPermission();
        if (version != _sourceVersion) return;
      }
      if (initialGain != null) {
        await setSessionGain(initialGain);
        if (version != _sourceVersion) return;
      }
      await prepare();
      if (version != _sourceVersion) return;
      if (command != _transportVersion) {
        throw StateError('Playback interrupted');
      }
      await _player.play();
      if (version != _sourceVersion) return;
      if (command != _transportVersion) {
        throw StateError('Playback interrupted');
      }
    } catch (_) {
      if (version != _sourceVersion) return;
      try {
        await _player.stop();
      } catch (_) {
        // Preserve the load error for the caller's retry UI.
      }
      if (version != _sourceVersion) return;
      await restoreSessionGain();
      rethrow;
    }

    // The duration and metadata now refer to the same prepared source.
    if (title != null && title.trim().isNotEmpty) {
      nowPlayingTitle.value = title.trim();
      nowPlayingSubtitle.value = subtitle;
      nowPlayingCover.value = cover;
    }
    _playerScenario = scenario;
    activeContentId.value = id;
    activeOwner.value = owner;
    isPlaying.value = true;
    _syncHomeSoundEnabled();
    if (owner == AppAudioOwner.player) {
      await _syncPlayerHeartRate(playing: true);
    }
  }

  // A pause may supersede a pending resume without changing the source.
  int _transportVersion = 0;

  /// 从暂停恢复，不重新 prepare（避免重头播放）。
  Future<void> resume() async {
    if (activeOwner.value == AppAudioOwner.none) return;
    final version = _sourceVersion;
    final command = ++_transportVersion;
    final beforeResume = beforeHomeResume;
    try {
      if (activeOwner.value == AppAudioOwner.homeScene &&
          beforeResume != null) {
        await beforeResume();
        if (version != _sourceVersion ||
            command != _transportVersion ||
            activeOwner.value != AppAudioOwner.homeScene) {
          return;
        }
      }
      await _player.play();
    } catch (_) {
      if (version != _sourceVersion || command != _transportVersion) return;
      // Some engines emit "playing" before reporting a startup failure.
      // Keep the prepared track available for a retry.
      try {
        await _player.pause();
      } catch (_) {
        // The original play failure is the actionable error.
      }
      if (version != _sourceVersion || command != _transportVersion) return;
      isPlaying.value = false;
      _syncHomeSoundEnabled();
      rethrow;
    }
    if (version != _sourceVersion || command != _transportVersion) return;
    isPlaying.value = true;
    _syncHomeSoundEnabled();
    if (activeOwner.value == AppAudioOwner.player) {
      await _syncPlayerHeartRate(playing: true);
    }
  }

  Future<void> pause() async {
    if (activeOwner.value == AppAudioOwner.none) return;
    final version = _sourceVersion;
    final command = ++_transportVersion;
    isPlaying.value = false;
    await _player.pause();
    if (version != _sourceVersion || command != _transportVersion) return;
    _syncHomeSoundEnabled();
    if (activeOwner.value == AppAudioOwner.player) {
      await _syncPlayerHeartRate(playing: false);
    }
  }

  Future<void> togglePlayerPlayPause() async {
    if (!hasPlayerSession) return;
    if (isPlaying.value) {
      await pause();
    } else {
      await resume();
    }
  }

  /// 停止播放器会话并清除迷你条元数据。
  Future<void> stopPlayer() async {
    if (activeOwner.value != AppAudioOwner.player) return;
    await _stopSession();
  }

  Future<void> stopSystemMedia() async {
    if (hasSystemMediaSession) await _stopSession();
  }

  Future<void> _stopSession() async {
    final version = ++_sourceVersion;
    final window = _syncPlayerHeartRate(playing: false);
    _clearSession();
    await Future.wait([window, _player.stop()]);
    if (version != _sourceVersion) return;
    await restoreSessionGain();
  }

  Future<void> releaseOwner(AppAudioOwner owner) async {
    if (activeOwner.value == owner && owner != AppAudioOwner.none) {
      await _stopSession();
    }
  }

  void _clearSession() {
    isPlaying.value = false;
    activeOwner.value = AppAudioOwner.none;
    activeContentId.value = null;
    _playerScenario = null;
    _clearNowPlayingMeta();
    _syncHomeSoundEnabled();
  }

  bool isHomeScenePlaying(String sceneId) =>
      activeOwner.value == AppAudioOwner.homeScene &&
      activeContentId.value == sceneId &&
      isPlaying.value;

  bool isPlayerSoundPlaying(String soundId) =>
      activeOwner.value == AppAudioOwner.player &&
      activeContentId.value == soundId &&
      isPlaying.value;

  bool isPlayerSoundSession(String soundId) =>
      activeOwner.value == AppAudioOwner.player &&
      activeContentId.value == soundId;

  Future<void> _syncPlayerHeartRate({required bool playing}) async {
    if (!_shouldRecordMeditationWindow) {
      if (_playerWindowActive) {
        _playerWindowActive = false;
        if (Get.isRegistered<PlaybackWindowRecorder>()) {
          await Get.find<PlaybackWindowRecorder>().end();
        }
      }
      return;
    }
    final recorder = Get.isRegistered<PlaybackWindowRecorder>()
        ? Get.find<PlaybackWindowRecorder>()
        : null;
    if (recorder == null) return;
    if (playing) {
      if (_playerWindowActive) return;
      _playerWindowActive = true;
      await recorder.begin(
        contentId: activeContentId.value ?? 'unknown',
        title: nowPlayingTitle.value ?? '冥想',
      );
      debugPrint('[PlaybackWindow] started meditation');
    } else if (_playerWindowActive) {
      _playerWindowActive = false;
      await recorder.end();
      debugPrint('[PlaybackWindow] ended meditation');
    }
  }

  void _clearNowPlayingMeta() {
    nowPlayingTitle.value = null;
    nowPlayingSubtitle.value = null;
    nowPlayingCover.value = null;
  }

  void _syncHomeSoundEnabled() {
    if (!Get.isRegistered<HomeSceneController>()) return;
    final home = Get.find<HomeSceneController>();
    home.soundEnabled.value =
        activeOwner.value == AppAudioOwner.homeScene && isPlaying.value;
  }

  @override
  void onClose() {
    unawaited(_syncPlayerHeartRate(playing: false));
    unawaited(_playingSub?.cancel() ?? Future<void>.value());
    _playingSub = null;
    unawaited(_interruptionSub?.cancel());
    _interruptionSub = null;
    beforeHomeResume = null;
    super.onClose();
  }
}
