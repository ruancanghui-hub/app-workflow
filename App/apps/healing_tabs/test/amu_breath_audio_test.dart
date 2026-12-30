import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/domain/services/sound_audio_player.dart';
import 'package:healing_tabs/features/breath/amu_breath_audio.dart';
import 'package:healing_tabs/features/tabs/home/home_scene_catalog.dart';

import 'fake_sound_audio_player.dart';

class _Player extends FakeSoundAudioPlayer implements SoundAudioVolume {
  @override
  double volume = .8;
  final levels = <double>[];
  final startedAt = <double>[];
  final loaded = <String>[];
  Completer<void>? loadGate, gainGate;
  bool failLoad = false;
  bool failGain = false;

  @override
  Future<void> setVolume(double value) async {
    levels.add(value);
    await gainGate?.future;
    if (failGain) {
      failGain = false;
      throw StateError('gain unavailable');
    }
    volume = value;
  }

  @override
  Future<void> prepareAsset(String assetPath) async {
    loaded.add(assetPath);
    await loadGate?.future;
    if (failLoad) throw StateError('unavailable');
    await super.prepareAsset(assetPath);
  }

  @override
  Future<void> play() {
    startedAt.add(volume);
    return super.play();
  }
}

void main() {
  late _Player player;
  late AppAudioCoordinator audio;
  late AmuBreathAudio breath;

  setUp(() {
    Get.testMode = true;
    player = _Player();
    audio = Get.put(AppAudioCoordinator(player));
    breath = AmuBreathAudio(night: false);
  });

  tearDown(() async {
    await breath.close();
    breath.dispose();
    Get.reset();
    player.disposeForTest();
  });

  Future<void> frame({
    bool playing = true,
    bool muted = false,
    double expansion = 0,
    double fade = 1,
    bool ended = false,
  }) async {
    breath.sync(
      playing: playing,
      muted: muted,
      expansion: expansion,
      fade: fade,
      ended: ended,
    );
    await Future<void>.delayed(Duration.zero);
  }

  test('练习前不抢声，从静音淡入，随吸气增强、屏息稳定、呼气渐弱，收尾恢复引擎音量', () async {
    await frame(playing: false);
    await frame(muted: true);
    expect(player.loaded, isEmpty);
    await frame(fade: 0);
    expect(player.startedAt.single, 0);
    expect(player.loaded.single, 'assets/sounds/森林溪流.mp3');
    expect(audio.isHomeScenePlaying('forest_stream'), isTrue);
    expect(audio.hasPlayerSession, isFalse);
    await frame();
    expect(player.volume, closeTo(.8 * .34, .002));
    await frame(expansion: .5);
    expect(player.volume, closeTo(.8 * .34 * 1.75, .002));
    await frame(expansion: 1);
    expect(player.volume, closeTo(.8 * .85, .002));
    final writes = player.levels.length;
    for (var i = 0; i < 60; i++) {
      await frame(expansion: 1);
    }
    expect(player.levels, hasLength(writes));
    await frame(expansion: .5, fade: .5);
    expect(player.volume, closeTo(.8 * .34 * 1.75 * .5, .002));
    await frame(fade: 0);
    expect(player.volume, 0);
    await frame(playing: false, ended: true);
    expect(player.volume, .8);
    expect(player.isPlaying, isFalse);
    expect(audio.activeOwner.value, AppAudioOwner.none);
  });

  test('夜间采用较低的湖声，暂停静音不重新加载，下一次练习可重新开始', () async {
    breath.dispose();
    breath = AmuBreathAudio(night: true, coordinator: audio);
    await frame(expansion: 1);
    expect(player.loaded.single, 'assets/sounds/湖畔月夜.wav');
    expect(player.volume, closeTo(.8 * .55, .002));
    await frame(playing: false);
    expect(player.isPlaying, isFalse);
    await frame();
    expect(player.isPlaying, isTrue);
    await frame(muted: true);
    expect(player.isPlaying, isFalse);
    await frame(expansion: .9, muted: true);
    expect(player.isPlaying, isFalse);
    await frame(expansion: .5);
    expect(player.isPlaying, isTrue);
    expect(player.loaded, hasLength(1));
    await breath.close();
    await frame();
    expect(player.loaded, hasLength(2));
    expect(player.isPlaying, isTrue);
  });

  test('沿用正在播放的声音，不换曲也不改变播放位置，练习后保留原有播放状态', () async {
    await audio.playHomeScene('forest', 'forest-birds');
    await player.seek(const Duration(seconds: 56));
    await frame(expansion: .7);
    expect(player.volume, lessThan(.8));
    expect(player.loaded.single, 'forest-birds');
    await breath.close();
    expect(audio.isHomeScenePlaying('forest'), isTrue);
    expect(player.volume, .8);
    expect(await audio.position, const Duration(seconds: 56));
    expect(player.startedAt, hasLength(1));
  });

  test('不唤醒暂停的专注声，释放后不会误恢复原专注', () async {
    await audio.playSoundAsset(
      'focus',
      HomeSceneCatalog.soundAssets.first,
      scenario: 'focus',
    );
    await audio.pause();
    await frame(muted: true);
    expect(audio.isPlayerSoundSession('focus'), isTrue);
    expect(player.isPlaying, isFalse);
    await frame();
    expect(audio.isHomeScenePlaying('forest_stream'), isTrue);
    await breath.close();
    expect(audio.activeOwner.value, AppAudioOwner.none);
    expect(player.isPlaying, isFalse);
    expect(player.volume, .8);
    expect(player.startedAt, hasLength(2));
  });

  test('拒绝接管外部暂停和新音源，包括重播同名声景', () async {
    await frame(expansion: .5);
    await audio.pause();
    await frame(expansion: 1);
    expect(player.isPlaying, isFalse);
    await audio.playHomeScene('forest_stream', 'a-different-track');
    expect(player.startedAt.last, .8);
    await frame(expansion: .8);
    await frame(muted: true);
    await breath.close();
    expect(player.volume, .8);
    expect(player.isPlaying, isTrue);
    expect(audio.isHomeScenePlaying('forest_stream'), isTrue);
  });

  test('准备中离开，即便加载迟到也不漏音，等待关闭后播放归属和音量都复原', () async {
    player.loadGate = Completer<void>();
    await frame(expansion: .6);
    expect(player.loaded, hasLength(1));
    final closing = breath.close();
    breath.dispose();
    player.loadGate!.complete();
    await closing;
    expect(player.isPlaying, isFalse);
    expect(player.startedAt.every((v) => v == 0), isTrue);
    expect(audio.activeOwner.value, AppAudioOwner.none);
    expect(player.volume, .8);
  });

  test('准备中切换到全局播放器，迟到的呼吸声不得占用播放权', () async {
    player.loadGate = Completer<void>();
    await frame();
    await audio.playSoundAsset(
      'user-track',
      HomeSceneCatalog.soundAssets.first,
    );
    player.loadGate!.complete();
    await breath.close();
    expect(player.startedAt.single, .8);
    expect(audio.isPlayerSoundPlaying('user-track'), isTrue);
  });

  test('原生音量写入阻塞时只追最新帧，不积压过期增益', () async {
    await frame();
    final count = player.levels.length;
    player.gainGate = Completer<void>();
    await frame(expansion: .2);
    for (final level in [.3, .4, .5, .9, 1.0]) {
      await frame(expansion: level);
    }
    expect(player.levels.length, count + 1);
    player.gainGate!.complete();
    await Future<void>.delayed(Duration.zero);
    expect(player.levels.length, count + 2);
    expect(player.volume, closeTo(.8 * .85, .002));
  });

  test('加载失败时恢复原音量，不逐帧重试，可静音再重开恢复', () async {
    player.failLoad = true;
    await frame();
    expect(breath.failed.value, isTrue);
    expect(player.volume, .8);
    expect(player.isPlaying, isFalse);
    await frame(expansion: .5);
    expect(player.loaded, hasLength(1));
    player.failLoad = false;
    await frame(muted: true);
    await frame();
    expect(breath.failed.value, isFalse);
    expect(player.isPlaying, isTrue);
    expect(player.loaded, hasLength(2));
  });

  test('系统拒绝一次音量写入时静默停止练习声并还原音量', () async {
    await frame();
    player.failGain = true;
    await frame(expansion: 1);
    expect(breath.failed.value, isTrue);
    expect(player.isPlaying, isFalse);
    expect(player.volume, .8);
  });

  test('原声景开始、练习收尾均做交叉淡变，不在边界突然静音', () async {
    await audio.playHomeScene('lake', 'lake');
    await frame(fade: 0);
    expect(player.volume, .8);
    await frame(fade: .5);
    expect(player.volume, closeTo(.8 * .67, .002));
    await frame();
    expect(player.volume, closeTo(.8 * .34, .002));
    await frame(fade: .5);
    expect(player.volume, closeTo(.8 * .67, .002));
    await frame(fade: 0);
    expect(player.volume, .8);
    await breath.close();
    expect(player.volume, .8);
    expect(player.levels.every((v) => v > 0), isTrue);
  });

  test('主动暂停后退出，从静音平滑恢复原声景', () async {
    await audio.playHomeScene('lake', 'lake');
    await frame();
    await frame(playing: false);
    expect(player.isPlaying, isFalse);
    await breath.close();
    expect(player.startedAt.last, 0);
    expect(player.levels, containsAllInOrder([0.0, .4, .8]));
    expect(player.volume, .8);
    expect(audio.isHomeScenePlaying('lake'), isTrue);
  });

  test('静音退出和外部暂停退出时，均不意外重启原声景', () async {
    await audio.playHomeScene('lake', 'lake');
    await frame(muted: true);
    expect(player.isPlaying, isFalse);
    await breath.close();
    expect(player.isPlaying, isFalse);
    await audio.resume();
    await frame();
    await frame(muted: true);
    await breath.close();
    expect(player.isPlaying, isFalse);
    expect(player.volume, .8);
    await audio.resume();
    await frame();
    await audio.pause();
    await frame(playing: false);
    await breath.close();
    expect(player.isPlaying, isFalse);
    expect(player.volume, .8);
  });

  test('提前关闭临时练习声会渐弱到零，再释放播放器和复位音量', () async {
    await frame(expansion: 1);
    final before = player.volume;
    final index = player.levels.length;
    await breath.close();
    final fade = player.levels.sublist(index, player.levels.length - 1);
    expect(fade.length, greaterThan(1));
    expect(fade.first, lessThan(before));
    expect(fade.last, closeTo(0, .0001));
    expect(fade, orderedEquals(fade.toList()..sort((a, b) => b.compareTo(a))));
    expect(player.isPlaying, isFalse);
    expect(player.volume, .8);
  });
}
