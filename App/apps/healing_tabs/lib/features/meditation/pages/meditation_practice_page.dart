import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/audio/app_audio_coordinator.dart';
import '../../../core/haptics/healing_haptics.dart';
import '../../../core/widgets/island_press.dart';
import '../../island/amu_journal.dart' show focusLength;
import '../meditation_guide.dart';
import '../meditation_picker.dart';
import '../meditation_widgets.dart';

class MeditationPracticePage extends StatefulWidget {
  const MeditationPracticePage({super.key, this.stopwatch});

  final Stopwatch? stopwatch;

  @override
  State<MeditationPracticePage> createState() => _MeditationPracticePageState();
}

class _MeditationPracticePageState extends State<MeditationPracticePage>
    with WidgetsBindingObserver {
  late final _clock = widget.stopwatch ?? Stopwatch();
  late int _minutes;
  MeditationGuide _guide = MeditationGuide.dawn;
  bool _started = false;
  bool _exiting = false;
  bool _finished = false;
  bool _audioChanging = false;
  Timer? _tick;

  Duration get _target => Duration(minutes: _minutes);

  @override
  void initState() {
    super.initState();
    final value = Get.arguments;
    _minutes = value is int ? value.clamp(1, 90) : 5;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && _clock.isRunning) _pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tick?.cancel();
    _clock.stop();
    super.dispose();
  }

  void _setGuide(MeditationGuide guide) {
    if (_guide == guide) return;
    HealingHaptics.selection();
    setState(() => _guide = guide);
  }

  void _setDuration(int value) {
    if (_minutes == value) return;
    HealingHaptics.selection();
    setState(() => _minutes = value);
  }

  void _resume() {
    if (_finished || _clock.isRunning) return;
    _clock.start();
    setState(() => _started = true);
    _scheduleTick();
  }

  // The timer only wakes the UI. Elapsed time always comes from the monotonic
  // clock, so delayed frames and partial seconds at pause don't change duration.
  void _scheduleTick() {
    if (_clock.elapsed >= _target) return _finish();
    _tick = Timer(
      Duration(milliseconds: 1000 - _clock.elapsedMilliseconds % 1000),
      () {
        if (!mounted || !_clock.isRunning) return;
        setState(() {});
        _scheduleTick();
      },
    );
  }

  void _pause() {
    _tick?.cancel();
    _clock.stop();
    if (_clock.elapsed >= _target) return _finish();
    setState(() {});
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    _tick?.cancel();
    _clock.stop();
    final MeditationResult result = (
      guide: _guide,
      elapsed: _clock.elapsed < _target ? _clock.elapsed : _target,
      target: _target,
    );
    Get.offNamed(AppRoutes.meditationSummary, arguments: result);
  }

  Future<void> _confirmExit() async {
    if (_finished || _exiting) return;
    final wasRunning = _clock.isRunning;
    _pause();
    if (_finished) return;
    _exiting = true;
    final end = await meditationSheet<bool>(
      context,
      (ctx) => Column(
        children: [
          Text('要结束这次冥想吗？', style: meditationTitle.copyWith(fontSize: 19)),
          const SizedBox(height: 14),
          Text(
            '本次已练习 ${focusLength(_clock.elapsed.inSeconds)}',
            style: const TextStyle(color: Colors.white, fontSize: 15),
          ),
          const SizedBox(height: 24),
          MeditationAction(
            wasRunning ? '继续练习' : '返回练习',
            () => Navigator.pop(ctx, false),
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              minimumSize: const Size(96, 52),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('确认结束'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    _exiting = false;
    if (end == true) {
      _finish();
    } else if (wasRunning &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
      _resume();
    }
  }

  Future<void> _toggleSound(AppAudioCoordinator audio) async {
    if (_audioChanging) return;
    _audioChanging = true;
    try {
      if (audio.isPlaying.value) {
        await audio.pause();
      } else if (audio.activeOwner.value == AppAudioOwner.none) {
        final scene = _guide.scene;
        await audio.playHomeScene(
          scene.id,
          scene.soundAsset,
          title: scene.title,
          subtitle: '冥想 · ${_guide.title}',
          coverImageAsset: scene.backgroundAsset,
        );
      } else {
        await audio.resume();
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('暂时无法切换声音，请稍后再试')));
      }
    } finally {
      _audioChanging = false;
    }
  }

  Widget _control(
    IconData icon,
    String label,
    VoidCallback onTap, {
    double size = 48,
  }) => IslandPress(
    label: label,
    onTap: onTap,
    child: MistGlass(
      child: SizedBox.square(
        dimension: size,
        child: Icon(icon, size: size * .49, color: Colors.white),
      ),
    ),
  );

  Widget _header() {
    final audio = Get.isRegistered<AppAudioCoordinator>()
        ? Get.find<AppAudioCoordinator>()
        : null;
    return Row(
      children: [
        _control(
          _started ? Icons.close_rounded : Icons.arrow_back_ios_new_rounded,
          _started ? '退出冥想' : '返回',
          _started ? _confirmExit : () => Navigator.maybePop(context),
        ),
        Expanded(
          child: Text(
            _started ? _guide.title : '冥想',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w500,
              letterSpacing: 2,
            ),
          ),
        ),
        if (audio != null)
          Obx(
            () => _control(
              audio.isPlaying.value
                  ? Icons.volume_up_rounded
                  : Icons.volume_off_rounded,
              audio.isPlaying.value ? '暂停小岛声景' : '播放小岛声景',
              () => _toggleSound(audio),
            ),
          )
        else
          const SizedBox(width: 48),
      ],
    );
  }

  List<Widget> _selection() => [
    Column(
      children: [
        _header(),
        SizedBox(
          height: (MediaQuery.sizeOf(context).height * .056).clamp(20, 64),
        ),
        AnimatedSwitcher(
          duration: motion(context),
          child: Column(
            key: ValueKey(_guide),
            children: [
              Text(_guide.title, style: meditationTitle),
              const SizedBox(height: 10),
              Text(_guide.subtitle),
            ],
          ),
        ),
        const SizedBox(height: 50),
      ],
    ),
    MeditationPicker(
      guide: _guide,
      minutes: _minutes,
      onGuide: _setGuide,
      onMinutes: _setDuration,
      onStart: _resume,
    ),
  ];

  List<Widget> _practice() {
    final seconds = (_target.inSeconds - _clock.elapsed.inSeconds).clamp(
      0,
      _target.inSeconds,
    );
    final stage = _guide.cueAt(_target.inSeconds - seconds, _target.inSeconds);
    final running = _clock.isRunning;
    return [
      _header(),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 18),
        child: Center(
          child: _StillLight(
            running: running,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  meditationTime(seconds),
                  semanticsLabel: '剩余 ${focusLength(seconds)}',
                  style: const TextStyle(
                    fontFeatures: [FontFeature.tabularFigures()],
                    fontWeight: FontWeight.w300,
                    fontSize: 46,
                    letterSpacing: 2,
                  ),
                ),
                Text(
                  running ? '第 ${stage + 1} / ${_guide.cues.length} 段' : '已暂停',
                  style: const TextStyle(fontSize: 14, letterSpacing: 2),
                ),
              ],
            ),
          ),
        ),
      ),
      Column(
        children: [
          Semantics(
            liveRegion: true,
            child: AnimatedSwitcher(
              duration: motion(context, 550),
              child: Padding(
                key: ValueKey(stage),
                padding: const EdgeInsets.symmetric(horizontal: 17),
                child: Text(
                  _guide.cues[stage],
                  style: const TextStyle(
                    fontSize: 19,
                    height: 1.8,
                    letterSpacing: 1.2,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < _guide.cues.length; i++)
                AnimatedContainer(
                  duration: motion(context, 520),
                  width: i == stage ? 28 : 6,
                  height: 6,
                  margin: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(5),
                    color: i == stage ? Colors.white : Colors.white38,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 44),
          _control(
            running ? Icons.pause_rounded : Icons.play_arrow_rounded,
            running ? '暂停练习' : '继续练习',
            running ? _pause : _resume,
            size: 66,
          ),
          const SizedBox(height: 12),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              minimumSize: const Size(96, 50),
            ),
            onPressed: _confirmExit,
            child: const Text('结束练习'),
          ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_started,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && _started) _confirmExit();
    },
    child: GestureDetector(
      excludeFromSemantics: true,
      onHorizontalDragEnd: _started
          ? null
          : (details) {
              final vx = details.primaryVelocity ?? 0;
              if (vx.abs() < 140) return;
              final guides = MeditationGuide.values;
              _setGuide(
                guides[(_guide.index + (vx < 0 ? 1 : -1)) % guides.length],
              );
            },
      child: MeditationScenery(
        guide: _guide,
        practicing: _started,
        children: _started ? _practice() : _selection(),
      ),
    ),
  );
}

class _StillLight extends StatefulWidget {
  const _StillLight({required this.running, required this.child});
  final bool running;
  final Widget child;

  @override
  State<_StillLight> createState() => _StillLightState();
}

class _StillLightState extends State<_StillLight>
    with SingleTickerProviderStateMixin {
  late final _light = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_StillLight oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.running != widget.running) _sync();
  }

  void _sync() {
    if (widget.running && !MediaQuery.disableAnimationsOf(context)) {
      if (!_light.isAnimating) _light.repeat(reverse: true);
    } else {
      _light.stop();
    }
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    alignment: Alignment.center,
    children: [
      RepaintBoundary(
        child: CustomPaint(
          painter: _Bloom(_light),
          size: const Size.square(244),
        ),
      ),
      widget.child,
    ],
  );
}

/// A slow, translucent petal pattern. Only this layer repaints during each tick.
class _Bloom extends CustomPainter {
  _Bloom(this.phase) : super(repaint: phase);
  final Animation<double> phase;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide / 2;
    final center = size.center(Offset.zero);
    final t = Curves.easeInOutSine.transform(phase.value);
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = const RadialGradient(
          colors: [Color(0xBF072332), Color(0x64072332), Color(0x00072332)],
          stops: [0, .52, 1],
        ).createShader(Offset.zero & size),
    );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(t * .4);
    final paint = Paint()..color = const Color(0x0DD6FCFF);
    for (var i = 0; i < 8; i++) {
      canvas.rotate(math.pi / 4);
      canvas.drawCircle(
        Offset(0, -r * (.24 + .1 * t)),
        r * (.57 + .06 * t),
        paint,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Bloom oldDelegate) => oldDelegate.phase != phase;
}
