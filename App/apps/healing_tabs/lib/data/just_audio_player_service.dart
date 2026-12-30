import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

import '../domain/models/sound_asset.dart';
import '../domain/services/sound_audio_player.dart';
import 'sound_playback_resolver.dart';

part 'nature_mix.dart';

class JustAudioPlayerService
    implements SoundAudioVolume, NatureMixer, SoundPlaybackEvents {
  JustAudioPlayerService() : _player = _newDecoder(), _layer = _newDecoder;

  // One audio session for the whole mix. just_audio otherwise reports "playing"
  // before AVAudioSession has granted activation, and can auto-resume after calls.
  static AudioPlayer _newDecoder() => AudioPlayer(
    handleAudioSessionActivation: false,
    handleInterruptions: false,
  );

  @visibleForTesting
  JustAudioPlayerService.forTest(
    this._player,
    this._layer, {
    AudioSession? session,
  }) : _session = session,
       _sessionConfigured = session == null;

  final AudioPlayer _player;
  final AudioPlayer Function() _layer;
  AudioSession? _session;
  StreamSubscription<AudioInterruptionEvent>? _calls;
  StreamSubscription<void>? _route;
  final _interruptions = StreamController<void>.broadcast(sync: true);
  var _sessionConfigured = false;
  int _playTicket = 0;
  var _prepared = false;
  int _version = 0;
  Future<void>? _stopping;
  _NatureMix? _mix;
  List<double> _levels = _NatureMix.calibrate(1, 0, 0);

  @override
  double get volume => _mix?.master ?? _player.volume;

  @override
  Future<void> setVolume(double value) async {
    final mix = _mix;
    if (mix == null) return _player.setVolume(value);
    mix.master = value.clamp(0.0, 1.0);
    mix.schedule();
  }

  @override
  Future<void> setNatureLevels({
    required double wind,
    required double rain,
    required double stream,
  }) async {
    _levels = _NatureMix.calibrate(wind, rain, stream);
    final mix = _mix;
    if (mix == null) return;
    mix.levels = _levels;
    mix.schedule();
  }

  @override
  Stream<Duration> get positionStream => _player.positionStream;

  @override
  Stream<Duration> get positionDiscontinuities => _player
      .positionDiscontinuityStream
      .map((event) => event.event.updatePosition);

  @override
  Stream<void> get interruptions => _interruptions.stream;

  @override
  Stream<bool> get playingStream => _player.playingStream;

  @override
  Future<Duration> get position async => _player.position;

  @override
  Duration? get duration => _player.duration;

  Future<void> _ensureSession() async {
    if (_sessionConfigured) return;
    final session = _session ??= await AudioSession.instance;
    _route ??= session.becomingNoisyEventStream.listen((_) => _interrupt());
    _calls ??= session.interruptionEventStream.listen((event) {
      // An end notification alone cannot establish the user's intent or route.
      if (event.begin) _interrupt();
    });
    await session.configure(
      const AudioSessionConfiguration(
        avAudioSessionCategory: AVAudioSessionCategory.playback,
        avAudioSessionMode: AVAudioSessionMode.defaultMode,
        androidAudioAttributes: AndroidAudioAttributes(
          contentType: AndroidAudioContentType.music,
          usage: AndroidAudioUsage.media,
        ),
        androidAudioFocusGainType: AndroidAudioFocusGainType.gain,
        androidWillPauseWhenDucked: true,
      ),
    );
    _sessionConfigured = true;
  }

  Future<void> _interrupt() async {
    _interruptions.add(null);
    try {
      await pause();
    } catch (error) {
      debugPrint('[HealingAudio] interruption pause failed: $error');
    }
  }

  @override
  Future<void> prepare(SoundAsset asset) =>
      prepareAsset(resolveSoundPlaybackUri(asset));

  @override
  Future<void> prepareAsset(String assetPath) async {
    // The coordinator usually stopped the previous source already. Avoid
    // tearing down the decoder (and seeking the old source) twice.
    if (_prepared || _stopping != null) await stop();
    final version = ++_version;
    await _ensureSession();
    if (version != _version) return;
    _prepared = true;
    try {
      if (assetPath == NatureMixer.asset) {
        final mix = _mix = _NatureMix(_player, _layer, _levels);
        await mix.prepare();
      } else {
        if (assetPath.startsWith('http://') ||
            assetPath.startsWith('https://')) {
          await _player.setUrl(assetPath);
        } else {
          await _player.setAsset(assetPath);
        }
        if (version == _version) await _player.setLoopMode(LoopMode.one);
      }
    } catch (_) {
      if (version != _version) return;
      await stop();
      rethrow;
    }
  }

  @override
  Future<void> play() async {
    if (!_prepared) throw StateError('No prepared audio');
    if (_player.playing) return;
    final ticket = ++_playTicket;
    final session = _session;
    if (session != null) {
      final granted = await session.setActive(true);
      if (ticket != _playTicket) return;
      if (!granted) throw StateError('Audio session unavailable');
    }
    await _start(_player);
  }

  @override
  Future<void> pause() async {
    ++_playTicket;
    final mix = _mix;
    await Future.wait([if (mix != null) mix.pause(), _player.pause()]);
  }

  @override
  Future<void> stop() async {
    ++_playTicket;
    ++_version;
    if (!_prepared) return _stopping;
    _prepared = false;
    final mix = _mix;
    _mix = null;
    try {
      await (_stopping = _stop(mix));
    } finally {
      _stopping = null;
    }
  }

  Future<void> _stop(_NatureMix? mix) async {
    await Future.wait([if (mix != null) mix.dispose(), _player.stop()]);
    if (mix != null) await _player.setVolume(mix.master);
  }

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> dispose() async {
    await _calls?.cancel();
    await _route?.cancel();
    await stop();
    await _player.dispose();
    await _interruptions.close();
  }
}

// Looping sources complete play() only when paused or stopped.
Future<void> _start(AudioPlayer player) async {
  final started = Completer<void>();
  final subscription = player.playingStream.listen((playing) {
    if (playing && !started.isCompleted) started.complete();
  });
  try {
    await Future.any([player.play(), started.future]);
  } finally {
    await subscription.cancel();
  }
}
