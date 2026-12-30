part of 'just_audio_player_service.dart';

/// The original player owns the system session, transport and wind layer.
/// Only positive rain/stream levels need additional decoders.
class _NatureMix {
  _NatureMix(this._wind, this._layer, this.levels)
    : master = _wind.volume,
      _players = [_wind, null, null];

  static const _assets = [
    'assets/sounds/moodist_nature_wind-in-trees.mp3',
    'assets/sounds/moodist_rain_light-rain.mp3',
    'assets/sounds/moodist_nature_river.mp3',
  ];

  // Bundled loops measure -23.9 / -30.3 / -28.0 LUFS. Match loudness
  // first, then retain headroom even if the measured true peaks coincide.
  static List<double> calibrate(double wind, double rain, double stream) {
    final w = wind.clamp(0.0, 1.0) * .48;
    final r = rain.clamp(0.0, 1.0);
    final s = stream.clamp(0.0, 1.0) * .77;
    final peak = .66 * w + .97 * r + .39 * s;
    final gain = peak > .93 ? .93 / peak : 1.0;
    return [w * gain, r * gain, s * gain];
  }

  final AudioPlayer _wind;
  final AudioPlayer Function() _layer;
  final List<AudioPlayer?> _players;
  final _current = [0.0, 0.0, 0.0];
  List<double> levels;
  double master;
  StreamSubscription<bool>? _transport;
  Timer? _timer;
  Future<void>? _pausing;
  bool _closed = false, _running = false, _writing = false, _dirty = false;
  int _ramp = 0;

  Future<void> prepare() async {
    await Future.wait([
      for (var i = 0; i < _assets.length; i++)
        if (i == 0 || levels[i] > 0) _load(i),
    ]);
    if (_closed) return;
    // Also handles phone calls, headphone removal and system resumption.
    _transport = _wind.playingStream.distinct().listen(_follow);
  }

  Future<void> _load(int index) async {
    final player = _players[index] ??= _layer();
    try {
      await player.setVolume(0);
      if (_closed) return;
      await player.setAsset(_assets[index]);
      if (!_closed) await player.setLoopMode(LoopMode.one);
    } catch (_) {
      if (_closed) return;
      if (index != 0) {
        _players[index] = null;
        await player.dispose();
      }
      rethrow;
    }
  }

  void _follow(bool playing) {
    if (_closed || playing == _running || playing != _wind.playing) return;
    if (playing) {
      _running = true;
      schedule();
    } else {
      unawaited(pause());
    }
  }

  // Pause all decoders immediately. A delayed wind stream event must not
  // leave rain playing after a route change or a lock-screen pause.
  Future<void> pause() async {
    if (_running) {
      _running = false;
      ++_ramp;
      _timer?.cancel();
      _timer = null;
      _pausing = _pauseLayers();
    }
    await _pausing;
  }

  Future<void> _pauseLayers() async {
    // A resumed session may have a different master gain or entirely new
    // levels. Start it quietly, never with an audible slice of stale wind.
    _current.fillRange(0, _current.length, 0);
    await Future.wait([
      if (_wind.volume > 0) _wind.setVolume(0),
      for (final player in _players.skip(1).nonNulls)
        if (player.playing) player.pause(),
    ]);
  }

  // One outstanding native update per channel, even during fast scrubbing
  // and breathing envelopes. A settled mix has no timer or volume traffic.
  void schedule() {
    if (_closed || !_running) return;
    _dirty = true;
    if (_writing || _timer != null) return;
    _timer = Timer(const Duration(milliseconds: 25), _tick);
  }

  Future<void> _tick() async {
    _timer = null;
    if (_closed || !_running) return;
    _writing = true;
    _dirty = false;
    try {
      await Future.wait([
        for (var i = 0; i < levels.length; i++) _update(i, _ramp),
      ]);
    } catch (_) {
      // Silence all tracks together on a failed native write or late load.
      if (!_closed) await _wind.pause();
    } finally {
      _writing = false;
      if (_dirty) schedule();
    }
  }

  Future<void> _update(int index, int ramp) async {
    if (_players[index] == null) {
      if (levels[index] == 0) return;
      await _load(index);
    }
    if (_closed || !_running || _ramp != ramp) return;
    final player = _players[index]!;
    final target = levels[index];
    final delta = target - _current[index];
    // Exponential easing lets a new touch retarget the fade in flight.
    final value = delta.abs() < .002 ? target : _current[index] + delta * .30;
    _current[index] = value;
    if (target != value) _dirty = true;
    final gain = value * master;
    if (gain != player.volume) await player.setVolume(gain);
    if (_closed || !_running || _ramp != ramp || index == 0) return;
    if (value > 0 && !player.playing) {
      await _start(player);
    } else if (value == 0 && player.playing) {
      await player.pause();
    }
  }

  Future<void> dispose() async {
    _closed = true;
    _timer?.cancel();
    await Future.wait([
      if (_transport != null) _transport!.cancel(),
      for (final player in _players.skip(1).nonNulls) player.dispose(),
    ]);
  }
}
