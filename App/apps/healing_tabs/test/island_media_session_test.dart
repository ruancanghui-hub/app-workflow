import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/core/audio/healing_audio_handler.dart';
import 'package:healing_tabs/features/tabs/home/home_scene_catalog.dart';

import 'fake_sound_audio_player.dart';

class _Engine extends FakeSoundAudioPlayer {
  int starts = 0, loads = 0;
  bool failLoad = false, failPlay = false;
  Completer<void>? playGate, loadGate;
  Completer<Duration>? positionGate;

  @override
  Future<Duration> get position => positionGate?.future ?? super.position;

  @override
  Future<void> prepareAsset(String assetPath) async {
    loads++;
    if (loadGate != null) await loadGate!.future;
    if (failLoad) throw StateError('prepare failed');
    await super.prepareAsset(assetPath);
  }

  @override
  Future<void> play() async {
    starts++;
    // The engine can briefly report "playing" before failing to start.
    await super.play();
    if (playGate != null) await playGate!.future;
    if (failPlay) throw StateError('play failed');
  }
}

class _Handler extends HealingAudioHandler {
  int permissionChecks = 0;
  final coverGate = Completer<Uri?>();

  @override
  Future<void> ensureNotificationPermission() async {
    permissionChecks++;
  }

  @override
  Future<Uri?> resolveArtUri(String cover) =>
      cover == 'slow' ? coverGate.future : super.resolveArtUri(cover);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Engine engine;
  late AppAudioCoordinator audio;
  late _Handler handler;

  setUp(() {
    Get.testMode = true;
    engine = _Engine();
    audio = AppAudioCoordinator(engine);
    handler = _Handler()..attach(audio);
    Get.put<HealingAudioHandler>(handler);
  });
  tearDown(() async {
    audio.onClose();
    await engine.dispose();
    Get.reset();
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);

  Future<void> lake({String? cover = 'file:///lake.jpg'}) async {
    await audio.playHomeScene(
      'lake',
      'lake.wav',
      title: '湖畔月夜',
      subtitle: '云遥 · 晚安',
      coverImageAsset: cover,
    );
    await settle();
  }

  void expectIdle() {
    expect(handler.mediaItem.value, isNull);
    final state = handler.playbackState.value;
    expect(state.playing, isFalse);
    expect(state.processingState, AudioProcessingState.idle);
    expect(state.controls, isEmpty);
  }

  test('明确命名的小岛曲目可由媒体中心暂停、继续和停止，保持 homeScene 归属且不请求通知权限', () async {
    await lake();
    expect(audio.activeOwner.value, AppAudioOwner.homeScene);
    expect(audio.hasPlayerSession, isFalse);
    expect(audio.hasSystemMediaSession, isTrue);
    final item = handler.mediaItem.value!;
    expect(item.id, 'lake');
    expect(item.title, '湖畔月夜');
    expect(item.artist, '云遥 · 晚安');
    expect(item.artUri, Uri.parse('file:///lake.jpg'));
    expect(item.duration, engine.duration);
    expect(handler.playbackState.value.playing, isTrue);
    expect(handler.playbackState.value.controls, [
      MediaControl.pause,
      MediaControl.stop,
    ]);
    await engine.seek(const Duration(seconds: 12));
    await handler.pause();
    expect(engine.isPlaying, isFalse);
    expect(handler.playbackState.value.controls, [
      MediaControl.play,
      MediaControl.stop,
    ]);
    await handler.play();
    expect(audio.isHomeScenePlaying('lake'), isTrue);
    expect(engine.loads, 1);
    expect(await engine.position, const Duration(seconds: 12));
    await audio.stopPlayer();
    expect(engine.isPlaying, isTrue);
    await handler.stop();
    expect(engine.isPlaying, isFalse);
    expect(audio.activeOwner.value, AppAudioOwner.none);
    expect(audio.nowPlayingTitle.value, isNull);
    expect(handler.permissionChecks, 0);
    expectIdle();
  });

  test('无标题临时呼吸声不发布、不能被系统按钮暂停、停止或重启', () async {
    await lake();
    for (final title in [null, '  ']) {
      await audio.playHomeScene(
        'forest_stream',
        'breath.mp3',
        title: title,
        subtitle: '临时声',
        coverImageAsset: 'file:///leaf.png',
      );
      await settle();
      expect(audio.hasSystemMediaSession, isFalse);
      expect(audio.nowPlayingSubtitle.value, isNull);
      expect(audio.nowPlayingCover.value, isNull);
      expectIdle();
      await handler.pause();
      await handler.stop();
      expect(audio.isHomeScenePlaying('forest_stream'), isTrue);
      await audio.pause();
      await handler.play();
      expect(engine.isPlaying, isFalse);
    }
    expect(handler.permissionChecks, 0);
  });

  test('常规播放器继续使用原有通知权限和播放控制', () async {
    await lake();
    await audio.playSoundAsset(
      'track',
      HomeSceneCatalog.soundAssets.first,
      title: '独立播放',
    );
    await settle();
    expect(audio.hasPlayerSession, isTrue);
    expect(handler.permissionChecks, 1);
    expect(handler.mediaItem.value!.title, '独立播放');
    await handler.pause();
    await handler.play();
    expect(audio.isPlayerSoundPlaying('track'), isTrue);
    await handler.stop();
    expectIdle();
  });

  test('封面和进度迟到时，不能回写到新会话或已停止的媒体中心', () async {
    final delayed = engine.positionGate = Completer<Duration>();
    await lake(cover: 'slow');
    expect(handler.mediaItem.value!.title, '湖畔月夜');
    engine.positionGate = null;
    await audio.playHomeScene(
      'pine',
      'pine.mp3',
      title: '松间听雨',
      coverImageAsset: 'file:///pine.jpg',
    );
    await settle();
    handler.coverGate.complete(Uri.parse('file:///late.jpg'));
    delayed.complete(const Duration(minutes: 2));
    await settle();
    expect(handler.mediaItem.value!.title, '松间听雨');
    expect(handler.mediaItem.value!.artUri, Uri.parse('file:///pine.jpg'));
    expect(handler.playbackState.value.updatePosition, Duration.zero);
    await handler.stop();
    expectIdle();
  });

  test('先前的封面完成加载时，已切换到静默系统会话的呼吸声不会重现媒体卡', () async {
    await lake(cover: 'slow');
    await audio.playHomeScene('breathing', 'breathing.wav');
    await settle();
    handler.coverGate.complete(Uri.parse('file:///late.jpg'));
    await settle();
    expectIdle();
    expect(engine.isPlaying, isTrue);
  });

  for (final load in [true, false]) {
    test('普通声景${load ? "加载" : "播放"}失败后清除旧会话并允许重试', () async {
      await audio.playSoundAsset('old', HomeSceneCatalog.soundAssets.first);
      await settle();
      engine.failLoad = load;
      engine.failPlay = !load;
      await expectLater(lake(), throwsStateError);
      await settle();
      expect(audio.activeOwner.value, AppAudioOwner.none);
      expect(audio.activeContentId.value, isNull);
      expect(audio.nowPlayingTitle.value, isNull);
      expect(audio.isPlaying.value, isFalse);
      expect(engine.isPlaying, isFalse);
      expectIdle();
      engine.failLoad = engine.failPlay = false;
      await lake();
      expect(audio.isHomeScenePlaying('lake'), isTrue);
    });
  }

  test('系统恢复失败保留暂停状态，下一次继续不重载', () async {
    await lake();
    await handler.pause();
    engine.failPlay = true;
    await expectLater(handler.play(), throwsStateError);
    await settle();
    expect(audio.isPlaying.value, isFalse);
    expect(engine.isPlaying, isFalse);
    expect(handler.playbackState.value.playing, isFalse);
    expect(handler.mediaItem.value!.id, 'lake');
    engine.failPlay = false;
    await handler.play();
    expect(audio.isHomeScenePlaying('lake'), isTrue);
    expect(engine.loads, 1);
  });

  test('过期的加载错误和恢复错误均不停止后来播放的同名声源', () async {
    final load = engine.loadGate = Completer<void>();
    final loading = lake();
    await settle();
    engine.loadGate = null;
    await lake();
    load.completeError(StateError('late load'));
    await loading;
    expect(audio.isHomeScenePlaying('lake'), isTrue);
    await audio.pause();
    final play = engine.playGate = Completer<void>();
    final resuming = audio.resume();
    await settle();
    engine.playGate = null;
    await lake(cover: 'file:///new.jpg');
    play.completeError(StateError('late play'));
    await resuming;
    await settle();
    expect(engine.isPlaying, isTrue);
    expect(audio.isHomeScenePlaying('lake'), isTrue);
    expect(handler.mediaItem.value!.artUri, Uri.parse('file:///new.jpg'));
  });
}
