import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/data/just_audio_player_service.dart';
import 'package:healing_tabs/domain/services/sound_audio_player.dart';
import 'package:just_audio/just_audio.dart';

class _Track extends Fake implements AudioPlayer {
  final _events = StreamController<bool>.broadcast(sync: true);
  final levels = <double>[];
  final starts = <double>[];
  Completer<void>? volumeGate, loadGate, _play;
  int stops = 0, pending = 0, maxPending = 0;
  bool disposed = false, fail = false;
  String? asset;
  LoopMode? loop;

  @override
  bool playing = false;
  @override
  double volume = 1;

  @override
  Stream<bool> get playingStream => Stream<bool>.multi((out) {
    out.add(playing);
    out.onCancel = _events.stream.listen(out.add).cancel;
  });

  @override
  Future<Duration?> setAsset(
    String assetPath, {
    String? package,
    bool preload = true,
    Duration? initialPosition,
    dynamic tag,
  }) async {
    asset = assetPath;
    await loadGate?.future;
    if (fail) throw StateError('load failed');
    return const Duration(minutes: 1);
  }

  @override
  Future<void> setVolume(double value) async {
    if (disposed) throw StateError('track already disposed');
    volume = value;
    levels.add(value);
    pending++;
    if (pending > maxPending) maxPending = pending;
    await volumeGate?.future;
    pending--;
  }

  @override
  Future<void> setLoopMode(LoopMode mode) async => loop = mode;

  @override
  Future<void> play() async {
    if (disposed) throw StateError('track already disposed');
    if (playing) return;
    playing = true;
    starts.add(volume);
    _events.add(true);
    _play = Completer<void>();
    await _play!.future;
  }

  @override
  Future<void> pause() async {
    if (!playing) return;
    playing = false;
    _events.add(false);
    _play!.complete();
  }

  @override
  Future<void> stop() async {
    stops++;
    await pause();
  }

  @override
  Future<void> dispose() async {
    await pause();
    disposed = true;
    await _events.close();
  }
}

void main() {
  late _Track wind;
  late List<_Track> layers;
  late JustAudioPlayerService player;
  late AppAudioCoordinator audio;
  late _Track Function() makeTrack;

  void testMix(String label, Future<void> Function() body) {
    test(label, () async {
      wind = _Track();
      layers = [];
      makeTrack = _Track.new;
      player = JustAudioPlayerService.forTest(wind, () {
        final track = makeTrack();
        layers.add(track);
        return track;
      });
      audio = AppAudioCoordinator(player);
      try {
        await body();
      } finally {
        audio.onClose();
        await player.dispose();
      }
    });
  }

  Future<void> start() =>
      audio.playHomeScene('island_nature', NatureMixer.asset);
  Future<void> settle() async {
    // Wait for the completed ramp, including asynchronous native writes.
    int writes() =>
        layers.fold<int>(wind.levels.length, (sum, p) => sum + p.levels.length);
    for (var n = 0; n < 30; n++) {
      final before = writes();
      await Future<void>.delayed(const Duration(milliseconds: 80));
      if (writes() == before) return;
    }
    fail('Volume writes did not settle');
  }

  testMix('仅按需解码，三条包内录音淡入和循环，满档有峰值余量，静止后不再写音量', () async {
    await player.setNatureLevels(wind: 1, rain: 0, stream: 0);
    await start();
    expect(wind.asset, endsWith('moodist_nature_wind-in-trees.mp3'));
    expect(wind.starts.single, 0);
    expect(layers, isEmpty);
    await Future<void>.delayed(const Duration(milliseconds: 35));
    expect(wind.volume, inExclusiveRange(0, .48));
    await settle();
    expect(wind.volume, .48);
    await player.setNatureLevels(wind: 1, rain: 1, stream: 1);
    await settle();
    expect(layers, hasLength(2));
    final rain = layers.first;
    final stream = layers.last;
    expect(rain.asset, endsWith('moodist_rain_light-rain.mp3'));
    expect(stream.asset, endsWith('moodist_nature_river.mp3'));
    for (final track in [wind, rain, stream]) {
      expect(track.loop, LoopMode.one);
      expect(track.playing, isTrue);
      expect(track.volume, greaterThan(0));
    }
    final peak = .66 * wind.volume + .97 * rain.volume + .39 * stream.volume;
    expect(peak, closeTo(.93, .0001));
    final writes = rain.levels.length;
    await settle();
    expect(rain.levels, hasLength(writes));
    await player.setNatureLevels(wind: .75, rain: 0, stream: 0);
    await settle();
    expect(wind.starts, hasLength(1));
    expect(rain.playing || stream.playing, isFalse);
    expect(rain.volume, 0);
    expect(stream.volume, 0);
  });

  testMix('系统中断、暂停继续和呼吸全局增益同步，换回普通音源释放副轨且不重复 stop', () async {
    await player.setVolume(.8);
    await player.setNatureLevels(wind: .5, rain: .5, stream: .5);
    await start();
    await settle();
    final tracks = [wind, ...layers];
    final levels = tracks.map((p) => p.volume).toList();
    await audio.setSessionGain(.25);
    await settle();
    for (final (i, track) in tracks.indexed) {
      expect(track.volume, closeTo(levels[i] * .25, .0001));
    }
    await wind.pause();
    await Future<void>.delayed(Duration.zero);
    expect(tracks.every((p) => !p.playing), isTrue);
    expect(audio.isPlaying.value, isFalse);
    unawaited(wind.play());
    await settle();
    expect(tracks.every((p) => p.playing), isTrue);
    await audio.pause();
    await Future<void>.delayed(Duration.zero);
    expect(tracks.every((p) => !p.playing), isTrue);
    await audio.resume();
    expect(wind.starts.last, 0);
    await settle();
    expect(tracks.every((p) => p.playing), isTrue);
    await audio.playHomeScene('forest_stream', 'assets/sounds/森林溪流.mp3');
    await settle();
    expect(wind.asset, 'assets/sounds/森林溪流.mp3');
    expect(wind.stops, 1);
    expect(wind.volume, .8);
    expect(wind.starts.last, .8);
    expect(layers.every((p) => p.disposed && !p.playing), isTrue);
    await player.setNatureLevels(wind: 0, rain: 0, stream: 0);
    await settle();
    expect(wind.volume, .8);
    expect(wind.playing, isTrue);
  });

  testMix('平台写入延迟时高频拖动仅保留最后一组目标，不排队或重启播放器', () async {
    await start();
    await settle();
    wind.volumeGate = Completer<void>();
    await player.setNatureLevels(wind: 0, rain: 0, stream: 0);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final count = wind.levels.length;
    for (var i = 0; i < 100; i++) {
      await player.setNatureLevels(wind: i / 200, rain: .3, stream: 0);
    }
    await settle();
    expect(wind.levels, hasLength(count));
    wind.volumeGate!.complete();
    await Future<void>.delayed(Duration.zero);
    await settle();
    expect(wind.maxPending, 1);
    expect(wind.volume, closeTo(.48 * .495, .0001));
    expect(wind.starts, hasLength(1));
    expect(layers.single.volume, .3);
  });

  testMix('溪流解码中切源，迟到的加载不会重新出声或调节新曲目', () async {
    await start();
    await settle();
    final gate = Completer<void>();
    makeTrack = () => _Track()..loadGate = gate;
    await player.setNatureLevels(wind: .5, rain: 0, stream: .5);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(layers.single.asset, endsWith('river.mp3'));
    await audio.playHomeScene('old', 'old.mp3');
    gate.complete();
    await settle();
    expect(layers.single.starts, isEmpty);
    expect(layers.single.disposed, isTrue);
    expect(wind.asset, 'old.mp3');
    expect(wind.playing, isTrue);
    expect(wind.volume, 1);
  });

  testMix('副轨解码失败清理整组，下一次可以重新加载', () async {
    makeTrack = () => _Track()..fail = true;
    await player.setNatureLevels(wind: .5, rain: .3, stream: 0);
    await expectLater(start(), throwsStateError);
    expect(layers.single.disposed, isTrue);
    expect(wind.playing, isFalse);
    expect(wind.volume, 1);
    makeTrack = _Track.new;
    await start();
    await settle();
    expect(wind.playing && layers.last.playing, isTrue);
    expect(layers.last.volume, .3);
  });
}
