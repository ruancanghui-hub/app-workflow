import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/core/audio/healing_audio_handler.dart';
import 'package:healing_tabs/data/just_audio_player_service.dart';
import 'package:healing_tabs/domain/services/sound_audio_player.dart';
import 'package:healing_tabs/features/tabs/home/home_scene_catalog.dart';
import 'package:just_audio/just_audio.dart';

class _Session extends Fake implements AudioSession {
  final calls = StreamController<AudioInterruptionEvent>.broadcast(sync: true);
  final route = StreamController<void>.broadcast(sync: true);
  AudioSessionConfiguration? configured;
  Completer<bool>? activation;

  @override
  Stream<AudioInterruptionEvent> get interruptionEventStream => calls.stream;

  @override
  Stream<void> get becomingNoisyEventStream => route.stream;

  @override
  Future<void> configure(AudioSessionConfiguration configuration) async {
    configured = configuration;
  }

  @override
  Future<bool> setActive(
    bool active, {
    AVAudioSessionSetActiveOptions? avAudioSessionSetActiveOptions,
    AndroidAudioFocusGainType? androidAudioFocusGainType,
    AndroidAudioAttributes? androidAudioAttributes,
    bool? androidWillPauseWhenDucked,
    AudioSessionConfiguration fallbackConfiguration =
        const AudioSessionConfiguration.music(),
  }) async => await activation?.future ?? true;
}

class _Decoder extends Fake implements AudioPlayer {
  final _playing = StreamController<bool>.broadcast(sync: true);
  final jumps = StreamController<PositionDiscontinuity>.broadcast(sync: true);
  final loads = <String>[];
  Completer<void>? loading, _completion;
  bool disposed = false;
  int starts = 0;

  @override
  Stream<bool> get playingStream => _playing.stream;
  @override
  Stream<PositionDiscontinuity> get positionDiscontinuityStream => jumps.stream;
  @override
  bool playing = false;
  @override
  double volume = 1;
  @override
  Duration position = Duration.zero;
  @override
  Duration? duration;

  @override
  Future<void> setVolume(double value) async => volume = value;
  @override
  Future<void> setLoopMode(LoopMode mode) async => expect(mode, LoopMode.one);

  @override
  Future<Duration?> setAsset(
    String assetPath, {
    String? package,
    bool preload = true,
    Duration? initialPosition,
    dynamic tag,
  }) async {
    loads.add(assetPath);
    await loading?.future;
    position = Duration.zero;
    return duration = Duration(seconds: 60 * loads.length);
  }

  @override
  Future<void> play() async {
    starts++;
    playing = true;
    _completion = Completer<void>();
    _playing.add(true);
    await _completion!.future;
  }

  @override
  Future<void> pause() async {
    if (!playing) return;
    playing = false;
    _playing.add(false);
    _completion!.complete();
  }

  @override
  Future<void> stop() => pause();

  @override
  Future<void> dispose() async {
    await pause();
    disposed = true;
    await _playing.close();
    await jumps.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Session session;
  late _Decoder main;
  late List<_Decoder> layers;
  late JustAudioPlayerService service;
  late AppAudioCoordinator audio;
  late HealingAudioHandler handler;
  final asset = HomeSceneCatalog.soundAssets.first;

  setUp(() {
    session = _Session();
    main = _Decoder();
    layers = [];
    service = JustAudioPlayerService.forTest(main, () {
      final decoder = _Decoder();
      layers.add(decoder);
      return decoder;
    }, session: session);
    audio = AppAudioCoordinator(service);
    handler = HealingAudioHandler()..attach(audio);
  });

  tearDown(() async {
    debugDefaultTargetPlatformOverride = null;
    audio.onClose();
    await service.dispose();
    await session.calls.close();
    await session.route.close();
  });

  Future<void> settle() => Future<void>.delayed(Duration.zero);
  Future<void> mix() async {
    await audio.setNatureLevels(wind: .3, rain: .5, stream: .6);
    await audio.playHomeScene(
      'island_nature',
      NatureMixer.asset,
      title: '自然声景',
      coverImageAsset: 'file:///mix.png',
    );
    await Future<void>.delayed(const Duration(milliseconds: 60));
  }

  test('混音三轨共用系统会话，锁屏与耳机均可连续暂停、恢复和停止', () async {
    await mix();
    expect(
      session.configured?.avAudioSessionCategory,
      AVAudioSessionCategory.playback,
    );
    expect(handler.mediaItem.value!.title, '自然声景');
    expect(handler.mediaItem.value!.artUri, Uri.parse('file:///mix.png'));
    expect(layers, hasLength(2));
    final all = [main, ...layers];
    expect(all.every((d) => d.playing), isTrue);
    main.position = const Duration(seconds: 17);
    for (var n = 0; n < 2; n++) {
      await handler.click();
      expect(all.every((d) => !d.playing), isTrue);
      final paused = handler.playbackState.value;
      expect(paused.updatePosition, main.position);
      expect(paused.processingState, AudioProcessingState.ready);
      expect(paused.systemActions, contains(MediaAction.playPause));
      expect(paused.controls, [MediaControl.play, MediaControl.stop]);
      await handler.click();
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(all.every((d) => d.playing && d.loads.length == 1), isTrue);
    }
    await handler.stop();
    expect(layers.every((d) => d.disposed), isTrue);
    expect(all.every((d) => !d.playing), isTrue);
    expect(handler.mediaItem.value, isNull);
    expect(handler.playbackState.value.systemActions, isEmpty);
    await handler.click();
    expect(main.playing, isFalse);
  });

  test('来电和耳机断开立即暂停全部轨道，中断结束不自动外放', () async {
    await mix();
    final all = [main, ...layers];
    session.calls.add(
      AudioInterruptionEvent(true, AudioInterruptionType.unknown),
    );
    expect(all.every((d) => !d.playing), isTrue);
    session.calls.add(
      AudioInterruptionEvent(false, AudioInterruptionType.pause),
    );
    await settle();
    expect(handler.playbackState.value.playing, isFalse);
    expect(handler.mediaItem.value!.id, 'island_nature');
    await handler.play();
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(all.every((d) => d.playing), isTrue);
    session.route.add(null);
    expect(all.every((d) => !d.playing), isTrue);
    await settle();
    expect(audio.isPlaying.value, isFalse);
    expect(handler.playbackState.value.playing, isFalse);
  });

  test('系统拒绝激活音频时连副轨都不启动，已暂停的单曲保持可重试', () async {
    final delayed = session.activation = Completer<bool>();
    final opening = mix();
    await settle();
    expect(layers, hasLength(2));
    delayed.complete(false);
    await expectLater(opening, throwsStateError);
    expect([main, ...layers].every((d) => d.starts == 0), isTrue);
    expect(layers.every((d) => d.disposed), isTrue);
    expect(handler.mediaItem.value, isNull);
    session.activation = null;
    await audio.playSoundAsset(asset.id, asset);
    await handler.pause();
    session.activation = Completer<bool>()..complete(false);
    await expectLater(handler.play(), throwsStateError);
    expect(handler.playbackState.value.playing, isFalse);
    expect(handler.mediaItem.value!.id, asset.id);
    session.activation = null;
    await handler.play();
    expect(audio.isPlaying.value, isTrue);
    expect(main.loads, hasLength(2));
  });

  test('锁屏恢复等待激活时拔掉耳机，即使系统随后批准也不启动', () async {
    await audio.playHomeScene('river', 'river.mp3', title: '河流');
    await handler.pause();
    final pending = session.activation = Completer<bool>();
    final resume = handler.play();
    await settle();
    session.route.add(null);
    pending.complete(true);
    await resume;
    expect(main.starts, 1);
    expect(handler.playbackState.value.playing, isFalse);
    expect(audio.isPlaying.value, isFalse);
  });

  test('切曲时旧控制失效，新曲目在准备后发布正确时长，失败则清空', () async {
    await audio.playHomeScene('river', 'river.mp3', title: '河流');
    await settle();
    expect(handler.mediaItem.value!.duration, const Duration(minutes: 1));
    final loading = main.loading = Completer<void>();
    final next = audio.playSoundAsset(asset.id, asset);
    await settle();
    expect(handler.mediaItem.value, isNull);
    await handler.click();
    expect(main.starts, 1);
    loading.complete();
    await next;
    await settle();
    expect(handler.mediaItem.value!.id, asset.id);
    expect(handler.mediaItem.value!.duration, const Duration(minutes: 2));
    final failed = main.loading = Completer<void>();
    final failing = audio.playSoundAsset('missing', asset);
    await settle();
    failed.completeError(StateError('missing asset'));
    await expectLater(failing, throwsStateError);
    expect(handler.mediaItem.value, isNull);
    expect(audio.activeOwner.value, AppAudioOwner.none);
    expect(main.playing, isFalse);
  });

  test('恢复前刷新混音设置，等待期间的暂停、切曲或拔耳机优先', () async {
    await mix();
    await handler.pause();
    for (final action in ['pause', 'route', 'switch']) {
      final gate = Completer<void>();
      audio.beforeHomeResume = () => gate.future;
      final pending = handler.play();
      await settle();
      expect(main.starts, 1);
      if (action == 'switch') {
        await audio.playSoundAsset(asset.id, asset);
        await handler.pause();
      } else if (action == 'route') {
        session.route.add(null);
      } else {
        await handler.pause();
      }
      gate.complete();
      await pending;
      expect(main.playing, isFalse);
    }
    audio.beforeHomeResume = () async => fail('单曲应跳过声景设置');
    await handler.play();
    expect(main.playing, isTrue);
  });

  test('iOS 循环回到起点时重新校准播放进度，未命名底声保持私有', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await audio.playHomeScene('river', 'river.mp3', title: '河流');
    await settle();
    final loop = PositionDiscontinuity(
      PositionDiscontinuityReason.autoAdvance,
      PlaybackEvent(updatePosition: main.duration!),
      PlaybackEvent(),
    );
    final state = handler.playbackState.value;
    expect(state.repeatMode, AudioServiceRepeatMode.one);
    main.jumps.add(loop);
    final restarted = handler.playbackState.value;
    expect(restarted.updatePosition, isNot(state.updatePosition));
    expect(restarted.updatePosition.inMilliseconds, inInclusiveRange(0, 1));
    main.jumps.add(loop);
    expect(handler.playbackState.value.updatePosition, Duration.zero);
    await audio.playHomeScene('breath', 'breath.mp3');
    await settle();
    main.jumps.add(loop);
    await handler.click();
    await handler.stop();
    expect(main.playing, isTrue);
    expect(
      handler.playbackState.value.processingState,
      AudioProcessingState.idle,
    );
    expect(handler.mediaItem.value, isNull);
  });
}
