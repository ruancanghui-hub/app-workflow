import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/audio/app_audio_coordinator.dart';
import '../../domain/services/sound_audio_player.dart';
import '../island/island_catalog.dart';
import '../island/island_icons.dart';
import '../island/nature_score.dart';
import '../tabs/home/home_scene_catalog.dart';

typedef FocusEndCallback =
    Future<void> Function({
      required String sessionId,
      required int seconds,
      required bool completed,
    });

typedef _Receipt = ({int seconds, bool completed});

/// Only offered when entering island focus with a nature mix selected.
const natureFocusScene = HomeScene(
  id: NatureScore.id,
  title: '自然声景',
  copy: '沿用岛上的松风、细雨与溪流',
  backgroundAsset: 'assets/images/island/forest.png',
  soundAsset: NatureMixer.asset,
);

/// Only the island opts in. Ordinary playback and meditation cannot generate
/// a focus receipt. Wait for the reverse transition before starting a welcome.
Future<void> openIslandFocus(
  BuildContext context, {
  required String soundId,
  required Duration target,
  required FocusEndCallback onFocusEnd,
  Future<void> Function(bool muted)? onBreathe,
  Stopwatch? stopwatch,
}) async {
  if (ModalRoute.isCurrentOf(context) == false || target.inSeconds < 1) return;
  final scene = soundId == NatureScore.id
      ? natureFocusScene
      : IslandCatalog.byId[soundId]!;
  final sessionId = 'focus-${DateTime.now().microsecondsSinceEpoch}';
  final page = _FocusPage(scene, target, stopwatch, onBreathe);
  final route = MediaQuery.disableAnimationsOf(context)
      ? PageRouteBuilder<_Receipt>(
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          pageBuilder: (_, _, _) => page,
        )
      : CupertinoPageRoute<_Receipt>(
          fullscreenDialog: true,
          builder: (_) => page,
        );
  final receipt = await Navigator.of(context).push(route);
  if (receipt == null) return;
  await route.completed;
  if (!context.mounted) return;
  await onFocusEnd(
    sessionId: sessionId,
    seconds: receipt.seconds,
    completed: receipt.completed,
  );
}

class _FocusPage extends StatefulWidget {
  const _FocusPage(this.scene, this.target, this.stopwatch, this.onBreathe);

  final HomeScene scene;
  final Duration target;
  final Stopwatch? stopwatch;
  final Future<void> Function(bool muted)? onBreathe;

  @override
  State<_FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends State<_FocusPage> with WidgetsBindingObserver {
  final _audio = Get.find<AppAudioCoordinator>();
  late final _clock = widget.stopwatch ?? Stopwatch();
  late final HomeScene _scene;
  late final Worker _worker;
  Timer? _next;
  Future<void>? _audioCommand;
  int? _sourceVersion;
  bool _silent = false;
  bool _failed = false;
  bool _ending = false;
  bool _foreground = true;
  bool _breathing = false;
  bool _resumeOnForeground = false;
  _Receipt? _receipt;

  bool get _mix => _scene.id == NatureScore.id;
  AppAudioOwner get _owner =>
      _mix ? AppAudioOwner.homeScene : AppAudioOwner.player;
  bool get _matchesScene =>
      _audio.activeOwner.value == _owner &&
      _audio.activeContentId.value == _scene.id;
  bool get _ownsTrack =>
      _sourceVersion == _audio.sourceVersion && _matchesScene;
  // A completed breathing track releases its owner. Any other source still
  // claimed on return (including from background) has playback priority.
  bool get _canAutoResume =>
      _silent || _ownsTrack || _audio.activeOwner.value == AppAudioOwner.none;
  bool get _busy =>
      _audioCommand != null || _ending || _breathing || _resumeOnForeground;

  @override
  void initState() {
    super.initState();
    _scene = widget.scene;
    // Adopt the live mix only on entry. A later reload, even of the same
    // content ID, belongs to the page that requested it.
    if (_mix && _matchesScene) _sourceVersion = _audio.sourceVersion;
    WidgetsBinding.instance.addObserver(this);
    _worker = everAll([
      _audio.isPlaying,
      _audio.activeOwner,
      _audio.activeContentId,
    ], (_) => _syncPlayback());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _setPlayback(play: true);
    });
  }

  // An interruption or a pause from the lock screen suspends elapsed time.
  void _syncPlayback() {
    if (!mounted || _busy || _sourceVersion == null) return;
    if (!_ownsTrack) _sourceVersion = null;
    _setRunning(_sourceVersion != null && _audio.isPlaying.value);
  }

  void _setRunning(bool running) {
    if (running && !(_silent && !_foreground)) {
      _clock.start();
    } else {
      _clock.stop();
    }
    _refresh();
  }

  // Use the monotonic stopwatch as the only source of elapsed time. Each
  // one-shot timer just refreshes the display at the next second boundary.
  void _refresh() {
    _next?.cancel();
    final left = widget.target - _clock.elapsed;
    if (left <= Duration.zero) {
      unawaited(_finish());
      return;
    }
    if (_clock.isRunning) {
      final fraction = left.inMicroseconds % Duration.microsecondsPerSecond;
      _next = Timer(
        fraction == 0
            ? const Duration(seconds: 1)
            : Duration(milliseconds: (fraction + 999) ~/ 1000),
        _refresh,
      );
    }
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (_breathing) return;
    if (_ending) {
      _returnWhenVisible();
    } else if (_foreground && _resumeOnForeground) {
      _resumeOnForeground = false;
      if (_canAutoResume) {
        _setPlayback(play: true);
      } else {
        _setRunning(false);
      }
    } else if (_foreground) {
      _refresh();
    } else if (_silent && state == AppLifecycleState.paused) {
      _setRunning(false);
    }
  }

  // Freeze first, before the shared player can emit any child-session events.
  // Returning from a silent detour may leave the original track loaded.
  Future<void> _breathe() async {
    final open = widget.onBreathe;
    if (open == null || _busy || _failed || !_foreground) return;
    final wasRunning = _clock.isRunning;
    _clock.stop();
    _next?.cancel();
    if (_clock.elapsed >= widget.target) return _finish();
    setState(() => _breathing = true);
    try {
      if (_ownsTrack && _audio.isPlaying.value) await _audio.pause();
    } catch (_) {
      await _release();
      if (mounted) {
        setState(() {
          _breathing = false;
          _failed = true;
        });
      }
      return;
    }
    try {
      if (mounted && _foreground) await open(_silent);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            behavior: SnackBarBehavior.floating,
            margin: EdgeInsets.fromLTRB(22, 0, 22, 180),
            content: Text('呼吸练习暂时无法打开'),
          ),
        );
      }
    }
    if (!mounted) return _release();
    _breathing = false;
    if (!_ownsTrack) _sourceVersion = null;
    if (!_canAutoResume || (!wasRunning && !_audio.isPlaying.value)) {
      setState(() {});
      return;
    }
    if (wasRunning && !_foreground) {
      _resumeOnForeground = true;
      return;
    }
    await _setPlayback(play: wasRunning);
  }

  Future<void> _release() async {
    if (!_ownsTrack) return;
    _sourceVersion = null;
    final release = _mix ? _audio.releaseOwner(_owner) : _audio.stopPlayer();
    final version = _audio.sourceVersion;
    try {
      await release;
    } catch (_) {
      if (version == _audio.sourceVersion && _matchesScene) {
        try {
          await _audio.releaseOwner(_owner);
        } catch (_) {
          // A failed audio engine must not strand the focus receipt.
          debugPrint('Focus audio release unavailable');
        }
      }
    }
  }

  Future<void> _changeAudio(bool play, bool silent) async {
    if (!mounted || _ending) return;
    if (silent) {
      await _release();
    } else if (!play) {
      if (_ownsTrack) await _audio.pause();
    } else if (_ownsTrack) {
      if (!_audio.isPlaying.value) await _audio.resume();
    } else {
      final loading = _mix
          ? _audio.playHomeScene(
              _scene.id,
              _scene.soundAsset,
              title: _scene.title,
              subtitle: '心流专注',
              coverImageAsset: _scene.backgroundAsset,
            )
          : _audio.playSoundAsset(
              _scene.id,
              IslandCatalog.assets[_scene.id]!,
              scenario: 'focus',
              subtitle: '心流专注',
              coverImageAsset: _scene.backgroundAsset,
            );
      // The coordinator reserves its source version before the first await.
      _sourceVersion = _audio.sourceVersion;
      await loading;
    }
  }

  Future<void> _setPlayback({required bool play, bool? silent}) async {
    if (_busy) return;
    final mute = silent ?? _silent;
    _clock.stop();
    _next?.cancel();
    _failed = false;
    _audioCommand = Future<void>.microtask(() => _changeAudio(play, mute));
    setState(() {});
    try {
      await _audioCommand;
      _silent = mute;
    } catch (_) {
      _failed = true;
    } finally {
      _audioCommand = null;
      if (mute || !_ownsTrack) _sourceVersion = null;
    }
    if (_ending) return;
    if (!mounted || _failed) {
      await _release();
      if (mounted && !_ending) setState(() {});
      return;
    }
    _setRunning(play && (_silent || (_ownsTrack && _audio.isPlaying.value)));
  }

  Future<void> _finish() async {
    if (_ending || _breathing || !mounted) return;
    _ending = true;
    _next?.cancel();
    _clock.stop();
    final elapsed = _clock.elapsed;
    setState(() {});
    // A late audio start must be drained before handing control back.
    try {
      await _audioCommand;
    } catch (_) {
      // The playback action handles preparation errors.
    }
    await _release();
    if (!mounted) return;
    _receipt = (
      seconds: elapsed.inSeconds.clamp(0, widget.target.inSeconds),
      completed: elapsed >= widget.target,
    );
    _returnWhenVisible();
  }

  void _returnWhenVisible() {
    if (!_foreground ||
        _receipt == null ||
        !mounted ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final result = _receipt;
    _receipt = null;
    Navigator.of(context).pop(result);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_receipt != null && ModalRoute.isCurrentOf(context) == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _returnWhenVisible());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _worker.dispose();
    _next?.cancel();
    _clock.stop();
    if (_audioCommand == null && !_ending && !_breathing) unawaited(_release());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final running = _clock.isRunning;
    final compact = MediaQuery.sizeOf(context).height < 700;
    final milliseconds = (widget.target - _clock.elapsed).inMilliseconds.clamp(
      0,
      widget.target.inMilliseconds,
    );
    final remaining = (milliseconds + 999) ~/ 1000;
    final minutes = (remaining ~/ 60).toString().padLeft(2, '0');
    final rest = (remaining % 60).toString().padLeft(2, '0');
    final status = _breathing
        ? '已暂停'
        : _failed
        ? '声音暂时无法播放'
        : _busy
        ? '请稍候'
        : running
        ? '专注中'
        : '已暂停';
    final action = _failed
        ? '重试播放'
        : running
        ? '暂停专注'
        : '继续专注';
    return PopScope<_Receipt>(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _finish();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: const Color(0xff10273e),
          body: Stack(
            fit: StackFit.expand,
            children: [
              Image.asset(
                _scene.backgroundAsset,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xa4001a2b),
                      Color(0xaa091b30),
                      Color(0x29001729),
                      Color(0xd701182a),
                      Color(0xe9031629),
                    ],
                    stops: [0, .32, .48, .72, 1],
                  ),
                ),
              ),
              SafeArea(
                child: DefaultTextStyle(
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const SizedBox(width: 48),
                            const Expanded(
                              child: Text(
                                '心流专注',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 18,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: _silent ? '打开声音' : '静音',
                              color: Colors.white,
                              onPressed: _busy
                                  ? null
                                  : () => _setPlayback(
                                      play: running || _failed,
                                      silent: !_silent,
                                    ),
                              icon: Icon(
                                _silent
                                    ? Icons.volume_off_outlined
                                    : Icons.volume_up_outlined,
                              ),
                            ),
                          ],
                        ),
                        Spacer(flex: compact ? 1 : 2),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$minutes:$rest',
                            style: const TextStyle(
                              fontSize: 78,
                              height: 1.18,
                              fontWeight: FontWeight.w200,
                              letterSpacing: -2,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          status,
                          textAlign: TextAlign.center,
                          style: const TextStyle(letterSpacing: 2),
                        ),
                        const Spacer(flex: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const IslandIcon(IslandGlyph.wave, size: 22),
                            const SizedBox(width: 10),
                            Flexible(child: Text(_scene.title)),
                          ],
                        ),
                        const SizedBox(height: 18),
                        IconButton.filled(
                          tooltip: action,
                          onPressed: _busy
                              ? null
                              : () => _setPlayback(play: !running),
                          style: IconButton.styleFrom(
                            fixedSize: const Size.square(74),
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xff10273e),
                          ),
                          icon: _failed
                              ? const Icon(Icons.refresh_rounded)
                              : IslandIcon(
                                  running
                                      ? IslandGlyph.pause
                                      : IslandGlyph.play,
                                  color: const Color(0xff10273e),
                                  size: 30,
                                ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            if (_failed || widget.onBreathe != null) ...[
                              Flexible(
                                child: TextButton(
                                  onPressed: _busy
                                      ? null
                                      : _failed
                                      ? () => _setPlayback(
                                          play: true,
                                          silent: true,
                                        )
                                      : _breathe,
                                  style: TextButton.styleFrom(
                                    minimumSize: const Size(98, 48),
                                    foregroundColor: Colors.white,
                                  ),
                                  child: Text(
                                    _failed ? '静音继续' : '呼吸片刻',
                                    style: const TextStyle(fontSize: 15),
                                  ),
                                ),
                              ),
                              const SizedBox(
                                height: 14,
                                child: VerticalDivider(color: Colors.white38),
                              ),
                            ],
                            Flexible(
                              child: TextButton(
                                onPressed: _ending || _breathing
                                    ? null
                                    : _finish,
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(98, 48),
                                  foregroundColor: Colors.white,
                                ),
                                child: const Text(
                                  '结束专注',
                                  style: TextStyle(fontSize: 15),
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: compact ? 8 : 20),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
