import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/haptics/healing_haptics.dart';
import '../../core/widgets/island_press.dart';
import 'island_icons.dart';
import 'island_time.dart';
import 'nature_score.dart';

/// The sky and lake remain the stage. Only transport and three faders
/// occupy the lower shore, leaving the cabin and its reflection unobscured.
class NaturePlayer extends StatefulWidget {
  const NaturePlayer({
    super.key,
    required this.minute,
    required this.score,
    required this.playing,
    required this.busy,
    required this.preview,
    required this.onChange,
    required this.onCommit,
    required this.onTime,
    required this.onClose,
    required this.onPlay,
  });

  final int minute;
  final NatureScore score;
  final bool playing, busy, preview;
  final ValueChanged<NatureScore> onChange;
  final VoidCallback onCommit, onTime, onClose, onPlay;

  @override
  State<NaturePlayer> createState() => _NaturePlayerState();
}

class _NaturePlayerState extends State<NaturePlayer> {
  bool _clear = false;
  final _last = <NatureVoice, int>{};

  void _change(NatureScore score) {
    widget.onChange(score);
    widget.onCommit();
  }

  void _shift(int delta) {
    HealingHaptics.selection();
    const presets = NatureScore.presets;
    _change(presets[(widget.score.lead.index + delta) % presets.length]);
  }

  void _toggle(NatureVoice voice) {
    final score = widget.score;
    final level = score.level(voice);
    if (level > 0) _last[voice] = level;
    _change(score.withLevel(voice, level == 0 ? _last[voice] ?? 60 : 0));
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final safe = MediaQuery.viewPaddingOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final h = size.height;
    final still = MediaQuery.disableAnimationsOf(context);
    final compact = h < 712 || scale > 1.35;
    final top = math.max(12.0, safe.top + 9);
    final bottom = math.max(safe.bottom + 11, h * .056);
    final hidden = widget.preview || _clear;
    final minute = widget.minute;
    final period = IslandPeriod.at(minute);
    String pad(int n) => n.toString().padLeft(2, '0');
    final clock = '${pad(minute ~/ 60)}:${pad(minute % 60)}';
    final title = widget.score.title;
    final high = MediaQuery.highContrastOf(context);
    final duration = Duration(milliseconds: still ? 0 : 300);
    return DefaultTextStyle(
      style: const TextStyle(color: Colors.white, fontSize: 15),
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: () => setState(() => _clear = !_clear),
          ),
          IgnorePointer(
            ignoring: hidden,
            child: AnimatedOpacity(
              duration: duration,
              opacity: hidden ? 0 : 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      const Color(0x52072037),
                      const Color(0x520b213b),
                      Colors.transparent,
                      Colors.transparent,
                      Color(high || compact ? 0xed06192d : 0xb4061b30),
                      const Color(0x90021427),
                    ],
                    stops: [
                      0,
                      .18,
                      .31,
                      compact ? .4 : .535,
                      compact ? .6 : .69,
                      1,
                    ],
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    size.width * .055,
                    top,
                    size.width * .055,
                    bottom,
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          _icon(
                            '收起自然声景',
                            const IslandIcon(IslandGlyph.down),
                            widget.onClose,
                          ),
                          Expanded(
                            child: Center(
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                  ),
                                ),
                                onPressed: widget.onTime,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(period.icon, size: 18),
                                    const SizedBox(width: 7),
                                    Flexible(
                                      child: Text(
                                        scale > 1.55
                                            ? period.name
                                            : '${period.name}  $clock',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          letterSpacing: .8,
                                          fontWeight: FontWeight.w500,
                                          fontFeatures: [
                                            FontFeature.tabularFigures(),
                                          ],
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 4),
                                    const IslandIcon(
                                      IslandGlyph.down,
                                      size: 14,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          _icon(
                            '仅看自然声景',
                            const IslandIcon(IslandGlyph.expand, size: 21),
                            () => setState(() => _clear = true),
                          ),
                        ],
                      ),
                      Expanded(
                        child: LayoutBuilder(
                          builder: (context, c) {
                            final showTitle = c.maxHeight > 315 && scale < 2.2;
                            final content = Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final voice in NatureVoice.values)
                                  _fader(voice, scale, compact),
                                SizedBox(
                                  height: compact
                                      ? 8
                                      : (h * .026).clamp(12.0, 28.0),
                                ),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    _icon(
                                      '上一组自然声景',
                                      const Icon(
                                        Icons.skip_previous_rounded,
                                        size: 32,
                                      ),
                                      () => _shift(-1),
                                    ),
                                    SizedBox(width: size.width * .085),
                                    _transport(compact, still),
                                    SizedBox(width: size.width * .085),
                                    _icon(
                                      '下一组自然声景',
                                      const Icon(
                                        Icons.skip_next_rounded,
                                        size: 32,
                                      ),
                                      () => _shift(1),
                                    ),
                                  ],
                                ),
                              ],
                            );
                            return Column(
                              children: [
                                if (showTitle) ...[
                                  SizedBox(height: compact ? 6 : h * .034),
                                  _SwipeTitle(
                                    onShift: _shift,
                                    child: SizedBox(
                                      width: double.infinity,
                                      child: Semantics(
                                        header: true,
                                        child: AnimatedSwitcher(
                                          duration: duration,
                                          child: Text(
                                            title,
                                            key: ValueKey(title),
                                            textAlign: TextAlign.center,
                                            style: TextStyle(
                                              fontSize: compact ? 25 : 32,
                                              letterSpacing: 5,
                                              fontWeight: FontWeight.w400,
                                              height: 1.45,
                                              shadows: const [
                                                Shadow(
                                                  blurRadius: 13,
                                                  color: Color(0x980b1e32),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                                Expanded(
                                  child: Align(
                                    alignment: Alignment.bottomCenter,
                                    child: ConstrainedBox(
                                      constraints: const BoxConstraints(
                                        maxWidth: 428,
                                      ),
                                      child: SingleChildScrollView(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: size.width * .025,
                                        ),
                                        child: content,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_clear)
            Positioned(
              top: top,
              right: size.width * .055,
              child: _icon(
                '显示声景控制',
                const IslandIcon(IslandGlyph.collapse, size: 21),
                () => setState(() => _clear = false),
              ),
            ),
        ],
      ),
    );
  }

  Widget _icon(String label, Widget child, VoidCallback tap) => IconButton(
    tooltip: label,
    onPressed: tap,
    color: Colors.white,
    constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
    icon: child,
  );

  Widget _transport(bool compact, bool still) {
    final size = compact ? 60.0 : 72.0;
    final playing = widget.playing;
    return IslandPress(
      label: widget.busy
          ? '正在加载自然声景'
          : playing
          ? '暂停自然声景'
          : '播放自然声景',
      onTap: widget.busy ? null : widget.onPlay,
      child: Container(
        width: size,
        height: size,
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xfffeffff), Color(0xffe4f2f3), Color(0xffc7e0ec)],
          ),
          boxShadow: [
            BoxShadow(
              color: Color(0x2e00112b),
              blurRadius: 16,
              offset: Offset(0, 7),
            ),
          ],
        ),
        child: Center(
          child: widget.busy
              ? still
                    ? const Icon(Icons.more_horiz, color: Color(0xff163747))
                    : const CupertinoActivityIndicator(color: Color(0xff163747))
              : Transform.translate(
                  offset: Offset(playing ? 0 : 1.5, 0),
                  child: IslandIcon(
                    playing ? IslandGlyph.pause : IslandGlyph.play,
                    size: 29,
                    color: const Color(0xff163747),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _fader(NatureVoice voice, double scale, bool compact) {
    final score = widget.score;
    final level = score.level(voice);
    final enabled = level > 0;
    final label = voice.label;
    final color = enabled ? Colors.white : const Color(0xffbdcddd);
    final tiny = scale > 1.55;
    return SizedBox(
      height: compact ? 52 : 56,
      child: Row(
        children: [
          Semantics(
            button: true,
            excludeSemantics: true,
            label: enabled ? '静音$label' : '开启$label',
            onTap: () => _toggle(voice),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => _toggle(voice),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IslandIcon(
                      switch (voice) {
                        NatureVoice.wind => IslandGlyph.breath,
                        NatureVoice.rain => IslandGlyph.rain,
                        NatureVoice.stream => IslandGlyph.stream,
                      },
                      size: 23,
                      color: color,
                    ),
                    if (!tiny) ...[
                      const SizedBox(width: 10),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 15,
                          color: color,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Semantics(
              label: '$label音量',
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: CustomPaint(painter: _Waveform(voice, level)),
                    ),
                  ),
                  SliderTheme(
                    data: SliderTheme.of(context).copyWith(
                      trackHeight: 0,
                      thumbShape: const RoundSliderThumbShape(
                        enabledThumbRadius: 5.5,
                        elevation: 0,
                        pressedElevation: 0,
                      ),
                      thumbColor: Colors.white,
                      overlayColor: const Color(0x28ffffff),
                      showValueIndicator: ShowValueIndicator.never,
                    ),
                    child: SizedBox(
                      height: 48,
                      child: Slider(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        value: level.toDouble(),
                        max: 100,
                        onChanged: (v) =>
                            widget.onChange(score.withLevel(voice, v.round())),
                        onChangeEnd: (_) => widget.onCommit(),
                        semanticFormatterCallback: (v) => '${v.round()}%',
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!tiny)
            ExcludeSemantics(
              child: SizedBox(
                width: 48 * scale,
                child: Text(
                  '$level%',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontSize: 13,
                    color: color,
                    fontWeight: FontWeight.w500,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Waveform extends CustomPainter {
  const _Waveform(this.voice, this.level);
  final NatureVoice voice;
  final int level;
  @override
  void paint(Canvas canvas, Size size) {
    final n = math.max(1, (size.width / 3.45).floor());
    final brush = Paint()
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.45;
    for (var i = 0; i <= n; i++) {
      final x = i * size.width / n;
      final p = i * .37 + voice.index * 2;
      final height =
          1.15 +
          (1 + math.sin(p)) * (1.9 + 1.35 * math.cos(3.9 * p)) +
          1.1 * math.cos(5.7 * p).abs();
      brush.color = i * 100 < n * level
          ? const Color(0xffe6f6ff)
          : const Color(0x60e3f1ff);
      canvas.drawLine(
        Offset(x, size.height * .5 - height),
        Offset(x, size.height * .5 + height),
        brush,
      );
    }
  }

  @override
  bool shouldRepaint(_Waveform old) => old.voice != voice || old.level != level;
}

/// A drag recognizer may report an end for an already accepted pointer when
/// iOS interrupts it. Only an actual up event should commit an audio change.
class _SwipeTitle extends StatefulWidget {
  const _SwipeTitle({required this.onShift, required this.child});
  final ValueChanged<int> onShift;
  final Widget child;
  @override
  State<_SwipeTitle> createState() => _SwipeTitleState();
}

class _SwipeTitleState extends State<_SwipeTitle> {
  int? _pointer;
  Offset _origin = Offset.zero;
  double _travel = 0;

  void _reset() {
    if (_pointer == null) return;
    setState(() {
      _pointer = null;
      _travel = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (_pointer != null) {
          _reset();
          return;
        }
        _pointer = e.pointer;
        _origin = e.position;
      },
      onPointerMove: (e) {
        if (e.pointer != _pointer) return;
        final delta = e.position - _origin;
        if (delta.dy.abs() > 52) {
          _reset();
          return;
        }
        if (!reduced) setState(() => _travel = delta.dx.clamp(-100, 100) * .18);
      },
      onPointerCancel: (e) {
        if (e.pointer == _pointer) _reset();
      },
      onPointerUp: (e) {
        if (e.pointer != _pointer) return;
        final delta = e.position - _origin;
        _reset();
        if (delta.dx.abs() >= 40 && delta.dx.abs() > delta.dy.abs() * 1.5) {
          widget.onShift(delta.dx < 0 ? 1 : -1);
        }
      },
      child: AnimatedSlide(
        duration: _pointer != null || reduced
            ? Duration.zero
            : const Duration(milliseconds: 235),
        curve: Curves.easeOutCubic,
        offset: Offset(_travel / MediaQuery.sizeOf(context).width, 0),
        child: widget.child,
      ),
    );
  }
}
