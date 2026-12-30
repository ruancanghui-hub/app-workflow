import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../../core/haptics/healing_haptics.dart';
import '../../core/widgets/island_press.dart';
import 'island_icons.dart';
import 'island_time.dart';

/// Home controls are laid out independently of the 1.x design canvas.
class IslandHome extends StatelessWidget {
  const IslandHome({
    super.key,
    required this.period,
    required this.days,
    required this.track,
    required this.playing,
    required this.busy,
    required this.dockInset,
    required this.calm,
    required this.preview,
    required this.forest,
    required this.onTime,
    required this.onCalm,
    required this.onPartner,
    this.companionName = '阿沐',
    required this.onSound,
    required this.onPlay,
    required this.onTool,
  });
  final IslandPeriod period;
  final int days;
  final String track;
  final String companionName;
  final bool playing, busy, calm, preview, forest;
  final double dockInset;
  final VoidCallback onTime, onCalm, onPartner, onSound, onPlay;
  final ValueChanged<IslandGlyph> onTool;
  static const _tools = {
    IslandGlyph.focus: '专注',
    IslandGlyph.breath: '呼吸',
    IslandGlyph.meditate: '冥想',
    IslandGlyph.sleep: '伴睡',
  };

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final w = size.width, h = size.height;
    final top = math.max(MediaQuery.paddingOf(context).top + 12, h * .078);
    final large = MediaQuery.textScalerOf(context).scale(14) > 20;
    final toolGap = w * .022;
    final toolWidth = (w * .91 - (large ? 1 : 3) * toolGap) / (large ? 2 : 4);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 400);
    final photoWidth = math.max(w, h * .5);
    final photoHeight = photoWidth * 2;
    final lift = dockInset + (h * .042).clamp(18.0, 38.0);
    final reduced = MediaQuery.disableAnimationsOf(context);
    return DefaultTextStyle(
      style: const TextStyle(
        color: Colors.white,
        fontSize: 16,
        fontWeight: FontWeight.w400,
      ),
      child: BackdropGroup(
        child: Stack(
          fit: StackFit.expand,
          children: [
            IgnorePointer(
              ignoring: preview,
              child: _LakeTouch(
                forest: forest,
                onTap: onCalm,
                onHold: calm ? null : onTime,
              ),
            ),
            if (!forest && !calm && !preview)
              Positioned(
                left: w * .5 - photoWidth * .038 - w * .08,
                top: h * .5 - photoHeight * .02 - math.max(h * .04, 24),
                width: w * .16,
                height: math.max(h * .08, 48),
                child: IslandPress(
                  label: '小屋，打开伴睡',
                  onTap: () => onTool(IslandGlyph.sleep),
                  child: const SizedBox.expand(),
                ),
              ),
            Positioned(
              left: w * .06,
              right: w * .06,
              top: top,
              child: IgnorePointer(
                ignoring: calm || preview,
                child: AnimatedOpacity(
                  duration: duration,
                  opacity: calm ? 0 : 1,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.topLeft,
                          child: IslandPress(
                            label:
                                '${period.greeting}，相伴第 $days 天，${period.name}，切换昼夜',
                            onTap: onTime,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                AnimatedSwitcher(
                                  duration: duration,
                                  layoutBuilder: (current, old) => Stack(
                                    alignment: Alignment.centerLeft,
                                    children: [...old, ?current],
                                  ),
                                  child: Text(
                                    period.greeting,
                                    key: ValueKey(period),
                                    style: TextStyle(
                                      height: 1.27,
                                      fontSize: h < 720 ? 28 : 32,
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: .3,
                                      shadows: const [
                                        Shadow(
                                          blurRadius: 9,
                                          color: Color(0x24131e3b),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  spacing: 6,
                                  children: [
                                    Text('相伴第 $days 天', style: _detail),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            shape: BoxShape.circle,
                                          ),
                                          child: SizedBox.square(dimension: 2),
                                        ),
                                        const SizedBox(width: 6),
                                        Text(period.name, style: _detail),
                                        const SizedBox(width: 2),
                                        const IslandIcon(
                                          IslandGlyph.down,
                                          size: 14,
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      IslandPress(
                        label: '进入全景',
                        onTap: onCalm,
                        child: const SizedBox.square(
                          dimension: 48,
                          child: Center(
                            child: _Orb(
                              IslandGlyph.expand,
                              diameter: 41,
                              iconSize: 21,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      IslandPress(
                        label: '我的伙伴$companionName',
                        onTap: onPartner,
                        child: const SizedBox.square(
                          dimension: 48,
                          child: Center(
                            child: IslandIcon(IslandGlyph.tail, size: 40),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              left: w * .045,
              right: w * .045,
              bottom: lift,
              child: IgnorePointer(
                ignoring: calm || preview,
                child: AnimatedOpacity(
                  duration: duration,
                  opacity: calm || preview ? 0 : 1,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(left: 7, right: 1),
                        child: Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: IslandPress(
                                  label: '更换声景，$track',
                                  onTap: onSound,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      minHeight: 48,
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        PlaybackWave(playing: playing),
                                        const SizedBox(width: 10),
                                        Flexible(
                                          child: Text(
                                            track,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 16,
                                              letterSpacing: .48,
                                              fontWeight: FontWeight.w500,
                                              shadows: [
                                                Shadow(
                                                  blurRadius: 8,
                                                  color: Color(0x6607182d),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        const IslandIcon(
                                          IslandGlyph.down,
                                          size: 17,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            IslandPress(
                              label: playing ? '暂停声景' : '播放声景',
                              onTap: busy
                                  ? null
                                  : () {
                                      HealingHaptics.selection();
                                      onPlay();
                                    },
                              child: SizedBox.square(
                                dimension: 48,
                                child: Center(
                                  child: DecoratedBox(
                                    decoration: const BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Color(0xfff4f8fb),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Color(0x2503182c),
                                          offset: Offset(0, 3),
                                          blurRadius: 14,
                                        ),
                                      ],
                                    ),
                                    child: SizedBox.square(
                                      dimension: 39,
                                      child: AnimatedSwitcher(
                                        duration: reduced
                                            ? Duration.zero
                                            : const Duration(milliseconds: 230),
                                        child: busy
                                            ? reduced
                                                  ? const Icon(
                                                      Icons.more_horiz,
                                                      color: _playerInk,
                                                      size: 20,
                                                    )
                                                  : const SizedBox.square(
                                                      dimension: 17,
                                                      child:
                                                          CircularProgressIndicator(
                                                            strokeWidth: 1.6,
                                                            color: _playerInk,
                                                          ),
                                                    )
                                            : Transform.translate(
                                                key: ValueKey(playing),
                                                offset: Offset(
                                                  playing ? 0 : 1,
                                                  0,
                                                ),
                                                child: IslandIcon(
                                                  playing
                                                      ? IslandGlyph.pause
                                                      : IslandGlyph.play,
                                                  color: _playerInk,
                                                  size: 20,
                                                ),
                                              ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: (h * .023).clamp(10.0, 24.0)),
                      Wrap(
                        spacing: toolGap,
                        runSpacing: toolGap,
                        children: [
                          for (final t in _tools.entries)
                            IslandPress(
                              label: t.value,
                              onTap: () => onTool(t.key),
                              child: SizedBox(
                                width: toolWidth - .01,
                                child: large
                                    ? Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          _Orb(
                                            t.key,
                                            diameter: 48,
                                            iconSize: 25,
                                          ),
                                          const SizedBox(width: 8),
                                          Flexible(
                                            child: Text(t.value, style: _label),
                                          ),
                                        ],
                                      )
                                    : Column(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          _Orb(
                                            t.key,
                                            diameter: (w * .136).clamp(
                                              46.0,
                                              56.0,
                                            ),
                                            iconSize: 28,
                                          ),
                                          const SizedBox(height: 7),
                                          Text(t.value, style: _label),
                                        ],
                                      ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (calm)
              Positioned(
                top: top,
                right: w * .06,
                child: IslandPress(
                  label: '退出全景',
                  onTap: onCalm,
                  child: const SizedBox.square(
                    dimension: 48,
                    child: Center(
                      child: _Orb(
                        IslandGlyph.collapse,
                        diameter: 41,
                        iconSize: 21,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static const _playerInk = Color(0xff213954);
  static const _detail = TextStyle(
    fontSize: 14.5,
    letterSpacing: .29,
    height: 1.45,
    shadows: [Shadow(color: Color(0x5507182d), blurRadius: 7)],
  );
  static const _label = TextStyle(
    fontSize: 14,
    letterSpacing: .42,
    fontWeight: FontWeight.w500,
    height: 1.45,
    shadows: [Shadow(color: Color(0x440b2a4c), blurRadius: 4)],
  );
}

class _Orb extends StatelessWidget {
  const _Orb(this.glyph, {required this.diameter, required this.iconSize});
  final IslandGlyph glyph;
  final double diameter, iconSize;

  @override
  Widget build(BuildContext context) {
    final high = MediaQuery.highContrastOf(context);
    return ClipOval(
      child: BackdropFilter.grouped(
        enabled: !high,
        filter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
        child: Container(
          height: diameter,
          width: diameter,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: high
                  ? const [Color(0xff192f4b), Color(0xff112639)]
                  : const [
                      Color(0x57ffffff),
                      Color(0x25c4e0ff),
                      Color(0x1ed9ebff),
                    ],
            ),
          ),
          child: IslandIcon(glyph, size: iconSize),
        ),
      ),
    );
  }
}

class PlaybackWave extends StatelessWidget {
  const PlaybackWave({super.key, required this.playing});
  final bool playing;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    duration: MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 900),
    tween: Tween(begin: 0, end: playing ? 1 : 0),
    builder: (_, value, child) =>
        CustomPaint(size: const Size(23, 23), painter: _Wave(value)),
  );
}

/// One short flourish per playback change. No idle frame callbacks.
class _Wave extends CustomPainter {
  const _Wave(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..strokeWidth = 2.3
      ..strokeCap = StrokeCap.round
      ..color = Color.lerp(Colors.white, const Color(0xffb8f9e4), progress)!;
    final pulse = math.sin(progress * math.pi);
    for (var i = 0; i < 5; i++) {
      final x = size.width * (.08 + i * .21);
      final base = const [3.0, 6.0, 8.5, 6.0, 3.0][i];
      final target = const [5.0, 9.0, 5.5, 7.5, 4.0][i];
      final r =
          base +
          (target - base) * progress +
          2 * pulse * math.sin(4 * math.pi * progress + i);
      canvas.drawLine(
        Offset(x, size.height / 2 - r),
        Offset(x, size.height / 2 + r),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_Wave old) => progress != old.progress;
}

class _LakeTouch extends StatefulWidget {
  const _LakeTouch({
    required this.forest,
    required this.onTap,
    required this.onHold,
  });
  final bool forest;
  final VoidCallback onTap;
  final VoidCallback? onHold;

  @override
  State<_LakeTouch> createState() => _LakeTouchState();
}

class _LakeTouchState extends State<_LakeTouch> {
  Offset? _water;
  int _touch = 0;

  void _tap(TapUpDetails details) {
    final point = details.localPosition;
    if (!widget.forest &&
        point.dy > context.size!.height * .52 &&
        !MediaQuery.disableAnimationsOf(context)) {
      setState(() {
        _water = point;
        _touch++;
      });
    }
    widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTapUp: _tap,
      onLongPress: widget.onHold == null
          ? null
          : () {
              HealingHaptics.light();
              widget.onHold?.call();
            },
      child: Stack(
        children: [
          if (_water != null &&
              !widget.forest &&
              !MediaQuery.disableAnimationsOf(context))
            Positioned(
              left: _water!.dx - 80,
              top: _water!.dy - 20,
              child: RepaintBoundary(
                child: TweenAnimationBuilder<double>(
                  key: ValueKey(_touch),
                  duration: const Duration(milliseconds: 1050),
                  tween: Tween(begin: 0, end: 1),
                  onEnd: () => setState(() => _water = null),
                  builder: (_, t, _) => CustomPaint(
                    size: const Size(160, 40),
                    painter: _Ripple(t),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Ripple extends CustomPainter {
  const _Ripple(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    for (final delay in const [0.0, .18, .35]) {
      if (t < delay) break;
      final p = (t - delay) / (1 - delay);
      final radius = 2 + 76 * Curves.easeOut.transform(p);
      pen.color = const Color(0xfff5f9ff).withValues(alpha: .48 * (1 - p));
      canvas.drawOval(
        Rect.fromCenter(
          center: size.center(Offset.zero),
          width: 2 * radius,
          height: radius * .32,
        ),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_Ripple old) => t != old.t;
}
