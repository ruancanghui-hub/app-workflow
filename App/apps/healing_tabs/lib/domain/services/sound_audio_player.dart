import '../models/sound_asset.dart';

abstract class SoundAudioPlayer {
  Stream<Duration> get positionStream;

  /// 引擎是否正在出声（just_audio playing）。
  Stream<bool> get playingStream;

  Future<Duration> get position;

  /// 当前素材时长；未知时为 null。
  Duration? get duration;

  Future<void> prepare(SoundAsset asset);

  /// 直接加载 pubspec 中声明的包内音频路径（如 `assets/sounds/foo.mp3`）。
  Future<void> prepareAsset(String assetPath);

  Future<void> play();

  Future<void> pause();

  Future<void> stop();

  Future<void> seek(Duration position);

  Future<void> dispose();
}

/// Optional native events. An interruption may arrive before playback starts.
abstract interface class SoundPlaybackEvents {
  Stream<void> get interruptions;

  /// Seek and loop events without a periodic background progress timer.
  Stream<Duration> get positionDiscontinuities;
}

/// Optional per-engine gain. This must not change the device volume.
abstract interface class SoundAudioVolume implements SoundAudioPlayer {
  double get volume;

  Future<void> setVolume(double value);
}

/// Optional offline layers. Levels are relative to the current session gain.
abstract interface class NatureMixer {
  static const asset = 'island:nature';

  Future<void> setNatureLevels({
    required double wind,
    required double rain,
    required double stream,
  });
}
