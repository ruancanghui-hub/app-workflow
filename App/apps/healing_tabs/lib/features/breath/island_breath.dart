import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter/services.dart';

import '../island/amu_growth.dart';
import '../island/amu_journal.dart';
import '../island/island_icons.dart';
import '../island/island_time.dart';
import 'amu_breath_audio.dart';
import 'breath_landscape.dart';
import 'breath_pace.dart';
import 'breath_settings.dart';

Future<void> showIslandBreath(
  BuildContext context, {
  required IslandPeriod period,
  required AmuGrowth growth,
  bool muted = false,
  bool fromFocus = false,
}) async {
  final reduce = MediaQuery.disableAnimationsOf(context);
  final route = PageRouteBuilder<void>(
    transitionDuration: Duration(milliseconds: reduce ? 0 : 480),
    reverseTransitionDuration: Duration(milliseconds: reduce ? 0 : 320),
    pageBuilder: (_, _, _) => IslandBreathPage(
      period: period,
      growth: growth,
      muted: muted,
      fromFocus: fromFocus,
    ),
    transitionsBuilder: (_, animation, _, child) => FadeTransition(
      opacity: animation.drive(CurveTween(curve: Curves.easeInOut)),
      child: child,
    ),
  );
  await Navigator.of(context).push(route);
  await route.completed;
}

class IslandBreathPage extends StatefulWidget {
  const IslandBreathPage({
    super.key,
    required this.period,
    required this.growth,
    this.muted = false,
    this.fromFocus = false,
    this.audio,
  });

  final IslandPeriod period;
  final AmuGrowth growth;
  final bool muted, fromFocus;
  final AmuBreathAudio? audio;

  @override
  State<IslandBreathPage> createState() => _IslandBreathPageState();
}

enum _View { ready, running, paused, saving, saved, failed }

class _IslandBreathPageState extends State<IslandBreathPage>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _audio =
      widget.audio ??
      AmuBreathAudio(night: widget.period == IslandPeriod.night);
  late final Ticker _ticker;
  BreathPlan _plan = defaultBreathPlan;
  late final _frame = ValueNotifier(BreathFrame.at(_plan, Duration.zero));
  BreathFrame? _freeFrom;
  Duration _offset = Duration.zero;
  late bool _muted = widget.muted;
  bool _confirming = false, _leaving = false;
  Future<void>? _closingAudio;
  String _id = '';
  AmuMemory? _receipt;
  _View _view = _View.ready;

  BreathFrame get _beat => _frame.value;
  bool get _playing => _view == _View.running;
  bool get _active => _playing || _view == _View.paused;
  bool get _ready => _view == _View.ready;
  String get _backLabel => widget.fromFocus ? '回到专注' : '返回';

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_playing && state != AppLifecycleState.resumed) _pause();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _frame.dispose();
    _audio.dispose();
    super.dispose();
  }

  void _sound() {
    if (!_active || _closingAudio != null || _leaving) return;
    _audio.sync(
      playing: _playing,
      muted: _muted,
      expansion: _beat.expansion,
      fade: _beat.fade,
    );
  }

  // A repeat can start while the previous native request is in flight. Let
  // that session finish restoring the player, then sample only the latest beat.
  Future<void> _closeAudio() =>
      _closingAudio ??= _audio.close().whenComplete(() {
        _closingAudio = null;
        if (mounted) _sound();
      });

  void _tick(Duration elapsed) {
    if (!_playing) return;
    final time = _offset + elapsed;
    final next = BreathFrame.at(_plan, time, freeFrom: _freeFrom);
    final previous = _beat;
    if (!next.finished &&
        time - previous.elapsed < const Duration(milliseconds: 31) &&
        next.left == previous.left &&
        next.step == previous.step &&
        next.freeDuration?.inSeconds == previous.freeDuration?.inSeconds) {
      return;
    }
    _frame.value = next;
    if (next.finished) {
      unawaited(_save());
      return;
    }
    _sound();
    // Repaint the scene on every sample, rebuild text only at whole seconds.
    if (previous.step != next.step ||
        previous.left != next.left ||
        previous.roundsDone != next.roundsDone ||
        previous.freeDuration?.inSeconds != next.freeDuration?.inSeconds) {
      setState(() {});
    }
  }

  void _start() {
    if (_leaving || (!_ready && _view != _View.paused)) return;
    if (_ready) {
      _id = 'breath-${DateTime.now().microsecondsSinceEpoch}';
      _frame.value = BreathFrame.at(_plan, Duration.zero);
    }
    _offset = _beat.elapsed;
    setState(() => _view = _View.running);
    _ticker.start();
    _sound();
  }

  void _pause() {
    if (!_playing) return;
    _ticker.stop();
    setState(() => _view = _View.paused);
    _sound();
  }

  void _free() {
    if (!_active || _beat.isFree) return;
    _freeFrom = _beat;
    setState(
      () => _frame.value = BreathFrame.at(
        _plan,
        _beat.elapsed,
        freeFrom: _freeFrom,
      ),
    );
  }

  Future<void> _save() async {
    if (_leaving || (!_active && _view != _View.failed)) return;
    _ticker.stop();
    setState(() => _view = _View.saving);
    // The receipt depends only on active time, never on a platform audio ACK.
    unawaited(_closeAudio());
    try {
      _receipt = await widget.growth.recordBreath(
        sessionId: _id,
        seconds: _beat.elapsed.inSeconds,
        rounds: _beat.roundsDone,
        completed: _beat.earned,
        pattern: _beat.isFree ? BreathStep.free.label : _plan.pattern.title,
      );
      if (mounted) setState(() => _view = _View.saved);
    } catch (_) {
      if (mounted) setState(() => _view = _View.failed);
    }
  }

  Future<void> _back() async {
    if (_leaving || _view == _View.saving || _confirming) return;
    if (_active) {
      final playing = _playing;
      _pause();
      _confirming = true;
      final stop = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: const Color(0xff1b334b),
          title: const Text(
            '结束呼吸？',
            style: TextStyle(color: Colors.white, fontSize: 20),
          ),
          content: Text(
            _beat.elapsed.inSeconds == 0
                ? '这次练习还没有开始计时。'
                : '已练习的时间和完成的轮数会留在共同回忆里。',
            style: const TextStyle(color: Colors.white),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                minimumSize: const Size(48, 48),
              ),
              child: const Text('继续练习'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xffc8ebff),
                minimumSize: const Size(48, 48),
              ),
              child: const Text('确认结束'),
            ),
          ],
        ),
      );
      _confirming = false;
      if (!mounted) return;
      if (stop != true) {
        if (playing &&
            WidgetsBinding.instance.lifecycleState ==
                AppLifecycleState.resumed) {
          _start();
        }
        return;
      }
      if (_beat.elapsed.inSeconds > 0) {
        await _save();
        return;
      }
    }
    _leaving = true;
    // Allow the normal 240 ms fade before handing off to focus. A delayed
    // native callback can still finish cleanup under its source-version guard.
    await _closeAudio().timeout(
      const Duration(milliseconds: 350),
      onTimeout: () {},
    );
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _configure() async {
    if (_leaving) return;
    final plan = await editBreathPlan(context, _plan);
    if (plan == null || !mounted) return;
    setState(() {
      _plan = plan;
      _frame.value = BreathFrame.at(_plan, Duration.zero);
    });
  }

  void _again() {
    if (_leaving) return;
    setState(() {
      _freeFrom = null;
      _receipt = null;
      _frame.value = BreathFrame.at(_plan, Duration.zero);
      _view = _View.ready;
    });
  }

  void _toggle() {
    if (_audio.failed.value && _active) {
      _muted = true;
      _sound();
    }
    setState(() => _muted = !_muted);
    _sound();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final top = MediaQuery.paddingOf(context).top;
    final compact = size.height < 700;
    final done = !_active && !_ready;
    final available = math.max(90.0, size.height * .393 - top - 58);
    final diameter = math.min(
      available,
      math.min(size.width * .59, size.height * .264),
    );
    final center = (top + 48 + size.height * .39) / 2;
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        child: Scaffold(
          backgroundColor: const Color(0xff112947),
          body: DefaultTextStyle(
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              height: 1.36,
              shadows: [Shadow(color: Color(0x83102034), blurRadius: 8)],
            ),
            child: Stack(
              fit: StackFit.expand,
              children: [
                BreathLandscape(
                  period: widget.period,
                  frame: _frame,
                  practising: _active,
                  welcome: _view == _View.saved && _beat.earned,
                ),
                Positioned(top: top, left: 14, right: 14, child: _header(done)),
                Positioned(
                  top: center - diameter / 2,
                  height: diameter,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: done
                        ? _result()
                        : RepaintBoundary(child: _lens(diameter)),
                  ),
                ),
                SafeArea(
                  minimum: EdgeInsets.only(bottom: compact ? 12 : 24),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxHeight: size.height * .355,
                        maxWidth: 480,
                      ),
                      child: SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(
                          18,
                          4,
                          18,
                          compact ? 5 : 18,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (!done)
                              ValueListenableBuilder(
                                valueListenable: _audio.failed,
                                builder: (_, failed, _) => failed && _active
                                    ? TextButton.icon(
                                        onPressed: _toggle,
                                        icon: const Icon(
                                          Icons.refresh_rounded,
                                          size: 18,
                                        ),
                                        style: TextButton.styleFrom(
                                          foregroundColor: Colors.white,
                                          minimumSize: const Size(48, 48),
                                        ),
                                        label: const Text('声音暂不可用，轻点重试'),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                            if (_ready)
                              _readyActions(compact)
                            else if (_active)
                              _practiceActions(compact)
                            else
                              _resultActions(),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(bool done) => Row(
    children: [
      IconButton(
        tooltip: _active ? '结束练习' : _backLabel,
        onPressed: _view == _View.saving ? null : _back,
        icon: const RotatedBox(
          quarterTurns: 1,
          child: IslandIcon(IslandGlyph.down),
        ),
      ),
      Expanded(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            '与${widget.growth.name}一起呼吸',
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w500,
              letterSpacing: .8,
            ),
          ),
        ),
      ),
      if (done)
        const SizedBox.square(dimension: 48)
      else
        ValueListenableBuilder(
          valueListenable: _audio.failed,
          builder: (_, failed, _) => IconButton(
            tooltip: failed && _active
                ? '重试环境声'
                : _muted
                ? '开启环境声'
                : '关闭环境声',
            onPressed: _toggle,
            icon: Icon(
              _muted || failed && _active
                  ? Icons.volume_off_outlined
                  : Icons.volume_up_outlined,
              color: Colors.white,
              size: 24,
            ),
          ),
        ),
    ],
  );

  String _clock(Duration duration) =>
      '${(duration.inSeconds ~/ 60).toString().padLeft(2, '0')}:${(duration.inSeconds % 60).toString().padLeft(2, '0')}';

  Widget _lens(double diameter) {
    final free = _beat.isFree;
    final label = _ready ? _plan.pattern.title : _beat.step.label;
    final secondary = _ready
        ? '${_plan.rounds} 轮 · ${focusLength(_plan.pattern.seconds * _plan.rounds)}'
        : free
        ? _clock(_beat.freeDuration!)
        : '${_beat.left}';
    final spoken = _ready
        ? '$label，$secondary'
        : !_playing
        ? '已暂停，$label'
        : free
        ? label
        : '第 ${_beat.roundsDone + 1} 轮，$label';
    return Semantics(
      label: spoken,
      liveRegion: _active,
      excludeSemantics: true,
      child: SizedBox.square(
        dimension: diameter,
        child: CustomPaint(
          painter: BreathLens(
            _frame,
            still: MediaQuery.disableAnimationsOf(context),
            active: _active,
            high: MediaQuery.highContrastOf(context),
          ),
          child: Center(
            child: SizedBox(
              width: diameter * (_ready ? .68 : .55),
              height: diameter * .55,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: _ready && _plan.pattern == BreathPattern.deep
                            ? 38
                            : 28,
                        fontWeight:
                            _ready && _plan.pattern == BreathPattern.deep
                            ? FontWeight.w300
                            : FontWeight.w500,
                        letterSpacing: 2.6,
                      ),
                    ),
                    SizedBox(height: _ready ? 6 : 1),
                    Text(
                      secondary,
                      style: TextStyle(
                        fontSize: _ready
                            ? 15
                            : free
                            ? 33
                            : 50,
                        height: 1.15,
                        letterSpacing: .6,
                        fontWeight: _ready ? FontWeight.w500 : FontWeight.w300,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _readyActions(bool compact) => Column(
    children: [
      TextButton(
        onPressed: _configure,
        style: TextButton.styleFrom(
          foregroundColor: Colors.white,
          minimumSize: const Size(48, 48),
        ),
        child: Semantics(
          label: '调整呼吸节奏和轮数',
          excludeSemantics: true,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  _plan.pattern.instruction,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 15, letterSpacing: .3),
                ),
              ),
              const SizedBox(width: 9),
              const Icon(Icons.tune_rounded, size: 18),
            ],
          ),
        ),
      ),
      SizedBox(height: compact ? 8 : 18),
      _primary('开始呼吸', _start, icon: IslandGlyph.breath),
    ],
  );

  Widget _primary(String label, VoidCallback action, {IslandGlyph? icon}) =>
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 266),
        child: SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: action,
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xfff3f8fc),
              foregroundColor: const Color(0xff132c45),
              minimumSize: const Size(48, 56),
              textStyle: const TextStyle(
                fontSize: 17,
                letterSpacing: 1.4,
                fontWeight: FontWeight.w600,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[
                  IslandIcon(icon, color: const Color(0xff18324c), size: 22),
                  const SizedBox(width: 10),
                ],
                Flexible(child: Text(label, textAlign: TextAlign.center)),
              ],
            ),
          ),
        ),
      );

  Widget _secondary(String label, VoidCallback action) => TextButton(
    onPressed: action,
    style: TextButton.styleFrom(
      foregroundColor: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      minimumSize: const Size(48, 48),
    ),
    child: Text(
      label,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
    ),
  );

  Widget _practiceActions(bool compact) {
    final round = _beat.roundsDone + 1;
    final free = _beat.isFree;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          !_playing
              ? '已暂停'
              : free
              ? '跟随自己的节奏'
              : '第 $round 轮  ·  共 ${_plan.rounds} 轮',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, letterSpacing: 1),
        ),
        SizedBox(height: compact ? 12 : 24),
        Row(
          children: [
            Expanded(
              child: free ? const SizedBox() : _secondary('自由呼吸', _free),
            ),
            IconButton.filled(
              tooltip: _playing ? '暂停呼吸' : '继续呼吸',
              onPressed: _playing ? _pause : _start,
              style: IconButton.styleFrom(
                fixedSize: Size.square(compact ? 60 : 70),
                backgroundColor: const Color(0xfff5faff),
              ),
              icon: IslandIcon(
                _playing ? IslandGlyph.pause : IslandGlyph.play,
                size: 29,
                color: const Color(0xff18304a),
              ),
            ),
            Expanded(child: _secondary('结束呼吸', _back)),
          ],
        ),
      ],
    );
  }

  Widget _result() {
    final title = switch (_view) {
      _View.failed => '暂时无法保存',
      _View.saving => '正在记录',
      _ => _beat.earned ? '呼吸完成' : '练习结束',
    };
    final dew = _receipt?.dew ?? 0;
    final discovery = newestDiscovery(widget.growth.dew, dew);
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 30,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '${_beat.roundsDone > 0 ? "${_beat.roundsDone} 轮  ·  " : ""}${focusLength(_beat.elapsed.inSeconds)}${dew > 0 ? "  ·  露珠 +$dew" : ""}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (discovery != null) ...[
                const SizedBox(height: 14),
                Text('发现了$discovery'),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _resultActions() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (_view == _View.failed)
        _primary('重试保存', _save)
      else if (_view == _View.saved) ...[
        Text(
          _beat.earned
              ? (widget.period == IslandPeriod.night
                    ? '湖面静了下来，尾尖也不动了。'
                    : '雾散了，远山清晰起来。')
              : '这段时间已留在共同回忆里。',
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        _primary(widget.fromFocus ? '回到专注' : '完成', _back),
        if (!widget.fromFocus) _secondary('再来一次', _again),
      ],
    ],
  );
}
