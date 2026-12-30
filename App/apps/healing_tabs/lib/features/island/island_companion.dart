import 'dart:async';
import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/island_press.dart';
import 'amu_growth.dart';
import 'amu_journal.dart';
import 'amu_motion.dart';
import 'island_icons.dart';
import 'island_time.dart';

Future<void> showIslandCompanion(
  BuildContext context, {
  required IslandPeriod period,
  required int days,
  required AmuGrowth growth,
  required VoidCallback onBreathe,
  AmuMemory? welcome,
}) async {
  final route = CupertinoPageRoute<void>(
    builder: (_) => _CompanionPage(
      period: period,
      days: days,
      growth: growth,
      welcome: welcome,
      onBreathe: onBreathe,
    ),
  );
  await Navigator.of(context).push(route);
}

class _CompanionPage extends StatefulWidget {
  const _CompanionPage({
    required this.period,
    required this.days,
    required this.growth,
    required this.onBreathe,
    this.welcome,
  });
  final IslandPeriod period;
  final int days;
  final AmuGrowth growth;
  final VoidCallback onBreathe;
  final AmuMemory? welcome;

  @override
  State<_CompanionPage> createState() => _CompanionPageState();
}

class _CompanionPageState extends State<_CompanionPage> {
  Timer? _returnToRest;
  Offset? _contact;
  int _touch = 0;
  bool _responding = false;
  String? _note;
  bool get _night => widget.period == IslandPeriod.night;
  AmuGrowth get _growth => widget.growth;

  @override
  void initState() {
    super.initState();
    if (widget.welcome != null) {
      _responding = true;
      _restAfter(const Duration(milliseconds: 6100));
    }
  }

  @override
  void dispose() {
    _returnToRest?.cancel();
    super.dispose();
  }

  void _restAfter(Duration delay) {
    _returnToRest?.cancel();
    _returnToRest = Timer(delay, () {
      if (mounted) {
        setState(() {
          _responding = false;
          _note = null;
        });
      }
    });
  }

  Future<void> _pet() async {
    setState(() {
      _contact = null;
      _responding = true;
      _touch++;
    });
    _restAfter(const Duration(milliseconds: 3900));
    try {
      final dew = await _growth.pet();
      if (!mounted || dew == 0 || !_responding) return;
      final change = newestDiscovery(_growth.dew, dew);
      setState(
        () => _note = change == null ? '今日初见 · 露珠 +1' : '露珠 +1 · 发现$change',
      );
    } catch (_) {
      if (mounted && _responding) setState(() => _note = '暂时无法保存，轻触可重试');
    }
  }

  void _back() => Navigator.of(context).pop();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _growth,
    builder: (context, _) => _content(context),
  );

  Widget _content(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final screen = MediaQuery.sizeOf(context);
    final horizontal = screen.width * .07;
    final compact =
        screen.height < 695 || MediaQuery.textScalerOf(context).scale(15) > 19;
    final initialWelcome = widget.welcome != null && _touch == 0;
    final reaction = _touch + (widget.welcome == null ? 0 : 1);
    final high = MediaQuery.highContrastOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: const Color(0xff142d47),
        body: DefaultTextStyle(
          style: const TextStyle(
            color: Colors.white,
            fontSize: 15,
            height: 1.42,
            shadows: [Shadow(color: Color(0xaa102139), blurRadius: 7)],
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              AmuPortrait(
                night: _night,
                looking: _responding && !_night,
                response: reaction,
              ),
              if (widget.period == IslandPeriod.dusk ||
                  widget.period == IslandPeriod.noon)
                IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.center,
                        colors: widget.period == IslandPeriod.dusk
                            ? const [
                                Color(0x883b274e),
                                Color(0x5fe27554),
                                Colors.transparent,
                              ]
                            : const [
                                Color(0x990872af),
                                Color(0x77afdff3),
                                Colors.transparent,
                              ],
                      ),
                    ),
                  ),
                ),
              IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: high
                          ? const [
                              Color(0xc008172a),
                              Color(0x9008172a),
                              Color(0x0708172a),
                              Color(0xc308172a),
                              Color(0xff08172a),
                            ]
                          : const [
                              Color(0x50061229),
                              Color(0x1e061229),
                              Colors.transparent,
                              Color(0x90061c2c),
                              Color(0xee031325),
                            ],
                      stops: const [0, .19, .46, .78, 1],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: screen.width * .33,
                right: 0,
                top: screen.height * (_night ? .495 : .385),
                height: screen.height * (_night ? .175 : .30),
                child: GestureDetector(
                  key: const ValueKey('amu-touch'),
                  excludeFromSemantics: true,
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (d) => setState(() => _contact = d.localPosition),
                  onTapCancel: () => setState(() => _contact = null),
                  onTap: _pet,
                  child: _contact == null
                      ? null
                      : LayoutBuilder(
                          builder: (_, box) => DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: RadialGradient(
                                center: Alignment(
                                  _contact!.dx * 2 / box.maxWidth - 1,
                                  _contact!.dy * 2 / box.maxHeight - 1,
                                ),
                                radius: .36,
                                colors: const [
                                  Color(0x47ffdfb2),
                                  Color(0x00ffefca),
                                ],
                              ),
                            ),
                          ),
                        ),
                ),
              ),
              if (_responding && !reduce)
                Positioned(
                  top: screen.height * (_night ? .54 : .435),
                  left: screen.width * (_night ? .47 : .57),
                  child: const IgnorePointer(
                    child: ExcludeSemantics(child: _Heart()),
                  ),
                ),
              SafeArea(
                minimum: EdgeInsets.only(bottom: compact ? 8 : 18),
                child: Column(
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: screen.width * .04,
                      ),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 68,
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: IconButton(
                                tooltip: '返回',
                                onPressed: _back,
                                color: Colors.white,
                                icon: const RotatedBox(
                                  quarterTurns: 1,
                                  child: IslandIcon(IslandGlyph.down),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              widget.welcome == null ? '我的伙伴' : '专注完成',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Semantics(
                            label: '露珠与成长，${_growth.dew} 滴',
                            button: true,
                            excludeSemantics: true,
                            onTap: () => showAmuJournal(context, _growth),
                            child: IslandPress(
                              onTap: () => showAmuJournal(context, _growth),
                              child: SizedBox(
                                width: 68,
                                height: 48,
                                child: Center(
                                  child: DecoratedBox(
                                    decoration: BoxDecoration(
                                      color: const Color(0x56152843),
                                      borderRadius: BorderRadius.circular(30),
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                        vertical: 6,
                                      ),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.water_drop_outlined,
                                              size: 16,
                                              color: Color(0xffdfecff),
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              '${_growth.dew}',
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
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
                    Expanded(
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          Positioned(
                            top: compact ? 4 : screen.height * .023,
                            left: horizontal,
                            right: horizontal,
                            child: IgnorePointer(
                              child: Semantics(
                                liveRegion: true,
                                child: _caption(initialWelcome, compact),
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment.bottomCenter,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxHeight:
                                    screen.height * (compact ? .41 : .34),
                              ),
                              child: SingleChildScrollView(
                                padding: EdgeInsets.symmetric(
                                  horizontal: horizontal,
                                ),
                                child: _details(compact),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _caption(bool initialWelcome, bool compact) {
    final entry = widget.welcome;
    if (initialWelcome && entry != null) {
      final discovery = newestDiscovery(_growth.dew, entry.dew);
      return Column(
        children: [
          Text(
            '欢迎回来',
            style: TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: compact ? 22 : 29,
              letterSpacing: 1.4,
            ),
          ),
          const SizedBox(height: 7),
          Text(
            '专注 ${focusLength(entry.seconds)}${entry.dew > 0 ? '  ·  露珠 +${entry.dew}' : ''}',
            textAlign: TextAlign.center,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
          const SizedBox(height: 12),
          if (!compact)
            _pill(
              discovery != null
                  ? '${_growth.name}陪你发现了$discovery'
                  : (_night
                        ? '${_growth.name}睡得正香，尾尖轻轻动了动'
                        : '${_growth.name}在湖边等你'),
            ),
        ],
      );
    }
    if (!_responding && !_night) return const SizedBox.shrink();
    final text = _night
        ? (_responding ? '它睡得很香，尾尖轻轻动了动。' : '它把尾巴盖在鼻尖上，睡着了。')
        : '${_growth.name}转过头，把爪子搭了过来。';
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_note != null) _pill(_note!),
        if (!compact || _note == null) ...[
          SizedBox(height: compact ? 5 : 20),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
          ),
        ],
      ],
    );
  }

  Widget _pill(String text) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xb315304b),
      borderRadius: BorderRadius.circular(28),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 8),
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
    ),
  );

  Widget _details(bool compact) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          button: true,
          label: '给${_growth.name}改名',
          excludeSemantics: true,
          onTap: () => renameAmu(context, _growth),
          child: IslandPress(
            onTap: () => renameAmu(context, _growth),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      _growth.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: compact ? 24 : 30,
                        letterSpacing: 1.1,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 11),
                  const Icon(
                    Icons.edit_outlined,
                    size: 20,
                    color: Color(0xffdbe8ef),
                  ),
                ],
              ),
            ),
          ),
        ),
        Semantics(
          label: '相伴第 ${widget.days} 天，${_growth.stage}，查看成长',
          button: true,
          excludeSemantics: true,
          onTap: () => showAmuJournal(context, _growth),
          child: IslandPress(
            onTap: () => showAmuJournal(context, _growth),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 46),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text('相伴第 ${widget.days} 天  ·  ${_growth.stage}'),
                  ),
                  const SizedBox(width: 4),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Colors.white70,
                    size: 15,
                  ),
                ],
              ),
            ),
          ),
        ),
        SizedBox(height: compact ? 2 : 9),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: [
            _CompanionAction(
              label: _night ? '轻轻陪它' : '摸摸它',
              icon: const Icon(
                Icons.back_hand_outlined,
                color: Colors.white,
                size: 17,
              ),
              onPressed: _pet,
            ),
            if (widget.welcome != null)
              _CompanionAction(
                label: '回到小岛',
                icon: const Icon(
                  Icons.landscape_outlined,
                  color: Colors.white,
                  size: 19,
                ),
                onPressed: _back,
              )
            else
              _CompanionAction(
                label: '一起呼吸',
                icon: const IslandIcon(IslandGlyph.breath, size: 17),
                onPressed: () {
                  if (ModalRoute.isCurrentOf(context) == true) {
                    widget.onBreathe();
                  }
                },
              ),
          ],
        ),
        SizedBox(height: compact ? 8 : 22),
        const Divider(height: 1, color: Colors.white24),
        Semantics(
          label: '共同回忆，${_growth.memorySummary}',
          button: true,
          excludeSemantics: true,
          onTap: () => showAmuJournal(context, _growth, memories: true),
          child: IslandPress(
            onTap: () => showAmuJournal(context, _growth, memories: true),
            child: Padding(
              padding: EdgeInsets.only(top: compact ? 4 : 10),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '共同回忆',
                        style: TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 16,
                          letterSpacing: .5,
                        ),
                      ),
                    ),
                    if (_growth.recent.isNotEmpty)
                      Flexible(
                        flex: 2,
                        child: Text(
                          _growth.memorySummary,
                          style: const TextStyle(
                            color: Color(0xffdae6ef),
                            fontSize: 14,
                          ),
                        ),
                      ),
                    const SizedBox(width: 7),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.white70,
                      size: 17,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CompanionAction extends StatelessWidget {
  const _CompanionAction({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final Widget icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final contrast = MediaQuery.highContrastOf(context);
    final button = TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        shape: const StadiumBorder(),
        foregroundColor: Colors.white,
        backgroundColor: contrast
            ? const Color(0xff192e42)
            : const Color(0x6820334c),
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
      ),
      icon: icon,
      label: Text(label),
    );
    if (contrast) return button;
    return ClipRRect(
      borderRadius: BorderRadius.circular(64),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: button,
      ),
    );
  }
}

class _Heart extends StatelessWidget {
  const _Heart();

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 1800),
      child: const Icon(
        Icons.favorite_rounded,
        size: 24,
        color: Color(0xfffff7e9),
        shadows: [Shadow(color: Color(0xffffc5b5), blurRadius: 12)],
      ),
      builder: (_, t, child) {
        final visibility = t < .3 ? t / .3 : (1 - t) / .7;
        return Transform.translate(
          offset: Offset(0, -40 * t),
          child: Transform.scale(
            scale: .25 + .85 * (t / .3).clamp(0, 1),
            child: Opacity(opacity: visibility.clamp(0, 1), child: child),
          ),
        );
      },
    );
  }
}
