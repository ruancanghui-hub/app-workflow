import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../core/haptics/healing_haptics.dart';
import '../../core/widgets/island_press.dart';
import 'island_icons.dart';

enum IslandPeriod {
  morning(436, '清晨', '早上好', Icons.wb_twilight_rounded),
  noon(800, '晴昼', '午安', Icons.wb_sunny_outlined),
  dusk(1092, '黄昏', '傍晚好', Icons.wb_twilight_outlined),
  night(1365, '夜晚', '晚上好', Icons.nightlight_outlined);

  const IslandPeriod(this.anchor, this.name, this.greeting, this.icon);
  final int anchor;
  final String name;
  final String greeting;
  final IconData icon;

  static IslandPeriod at(int minutes) => switch (minutes) {
    >= 300 && < 600 => morning,
    >= 600 && < 1020 => noon,
    >= 1020 && < 1260 => dusk,
    _ => night,
  };
}

int localMinutes() {
  final d = DateTime.now();
  return d.hour * 60 + d.minute;
}

String _clock(int value) =>
    '${(value ~/ 60).toString().padLeft(2, '0')}:${(value % 60).toString().padLeft(2, '0')}';

typedef IslandTime = ({int minute, bool automatic});

Future<IslandTime?> pickIslandTime(
  BuildContext context,
  IslandTime initial,
  ValueChanged<IslandTime> onPreview,
) {
  final reduce = MediaQuery.disableAnimationsOf(context);
  return showModalBottomSheet<IslandTime>(
    context: context,
    barrierColor: Colors.transparent,
    backgroundColor: Colors.transparent,
    elevation: 0,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: reduce
        ? AnimationStyle.noAnimation
        : const AnimationStyle(
            duration: Duration(milliseconds: 360),
            reverseDuration: Duration(milliseconds: 255),
          ),
    builder: (_) => _TimeSheet(initial: initial, onPreview: onPreview),
  );
}

class _TimeSheet extends StatefulWidget {
  const _TimeSheet({required this.initial, required this.onPreview});
  final IslandTime initial;
  final ValueChanged<IslandTime> onPreview;
  @override
  State<_TimeSheet> createState() => _TimeSheetState();
}

class _TimeSheetState extends State<_TimeSheet> {
  late IslandTime _time = widget.initial;

  void _toggleAutomatic() => _set(localMinutes(), auto: !_time.automatic);

  void _set(int value, {bool auto = false}) {
    if (_time.minute == value && _time.automatic == auto) return;
    if (_time.automatic != auto ||
        IslandPeriod.at(_time.minute) != IslandPeriod.at(value)) {
      HealingHaptics.selection();
    }
    setState(() => _time = (minute: value, automatic: auto));
    widget.onPreview(_time);
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final high = MediaQuery.highContrastOf(context);
    final big = MediaQuery.textScalerOf(context).scale(14) > 22;
    final minute = _time.minute;
    final period = IslandPeriod.at(minute);
    final colors = switch (period) {
      IslandPeriod.morning => const [Color(0xf648617d), Color(0xf217304d)],
      IslandPeriod.noon => const [Color(0xf637686e), Color(0xf217354f)],
      IslandPeriod.dusk => const [Color(0xf67e5159), Color(0xf22f2946)],
      IslandPeriod.night => const [Color(0xf6314269), Color(0xf20c1835)],
    };
    return Padding(
      padding: EdgeInsets.fromLTRB(
        size.width * .026,
        0,
        size.width * .026,
        math.max(MediaQuery.viewPaddingOf(context).bottom, size.height * .035),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        // This sheet covers a third of the moving landscape. Tint through
        // the gradient without a full backdrop read on every scrub frame.
        child: AnimatedContainer(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 360),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: high
                  ? const [Color(0xff192e42), Color(0xff10203a)]
                  : colors,
            ),
            borderRadius: BorderRadius.circular(32),
          ),
          child: DefaultTextStyle(
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontFamily: '.SF Pro Text',
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      const SizedBox(width: 48),
                      const Expanded(
                        child: Text(
                          '小岛时光',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 18,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '取消换光',
                        onPressed: () => Navigator.pop(context),
                        icon: const DecoratedBox(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Color(0x22ffffff),
                          ),
                          child: Padding(
                            padding: EdgeInsets.all(5),
                            child: IslandIcon(IslandGlyph.close, size: 18),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _clock(minute),
                    style: const TextStyle(
                      fontSize: 34,
                      fontWeight: FontWeight.w200,
                      fontFeatures: [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xff30375e),
                              Color(0xff505988),
                              Color(0xffe5a476),
                              Color(0xffaedefb),
                              Color(0xffefa995),
                              Color(0xff505988),
                              Color(0xff30375e),
                            ],
                            stops: [0, .19, .30, .55, .76, .89, 1],
                          ),
                        ),
                      ),
                      Semantics(
                        label: '预览一天的时间',
                        child: SliderTheme(
                          data: SliderTheme.of(context).copyWith(
                            trackHeight: 0,
                            thumbColor: Colors.white,
                            activeTrackColor: Colors.transparent,
                            inactiveTrackColor: Colors.transparent,
                            overlayColor: Colors.white12,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 10,
                            ),
                          ),
                          child: Slider(
                            value: minute.toDouble(),
                            max: 1439,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 15,
                            ),
                            semanticFormatterCallback: (v) => _clock(v.round()),
                            onChanged: (v) => _set(v.round()),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: Colors.black12,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: LayoutBuilder(
                        builder: (context, box) => Wrap(
                          children: [
                            for (final p in IslandPeriod.values)
                              SizedBox(
                                width: box.maxWidth / (big ? 2 : 4),
                                child: _preset(p, period == p),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 7),
                  Semantics(
                    toggled: _time.automatic,
                    label: '跟随本地时间',
                    onTap: _toggleAutomatic,
                    excludeSemantics: true,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _toggleAutomatic,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 52),
                        child: Row(
                          children: [
                            const Expanded(child: Text('跟随本地时间')),
                            CupertinoSwitch(
                              value: _time.automatic,
                              onChanged: (_) => _toggleAutomatic(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xff192c44),
                        minimumSize: const Size(0, 52),
                        textStyle: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: () => Navigator.pop(context, _time),
                      child: const Text('留在此刻'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _preset(IslandPeriod p, bool selected) {
    return IslandPress(
      selected: selected,
      label: p.name,
      onTap: () => _set(p.anchor),
      child: AnimatedContainer(
        key: ValueKey('light-${p.index}'),
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 210),
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(28),
          color: selected ? const Color(0x34ffffff) : Colors.transparent,
        ),
        child: Column(
          children: [
            Icon(p.icon, size: 19, color: Colors.white),
            const SizedBox(height: 3),
            Text(
              p.name,
              style: const TextStyle(fontSize: 13, color: Colors.white),
            ),
          ],
        ),
      ),
    );
  }
}
