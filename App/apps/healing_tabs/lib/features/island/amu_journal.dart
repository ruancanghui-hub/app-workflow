import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'amu_growth.dart';
import 'island_icons.dart';
import 'island_landscape.dart';
import 'island_time.dart';

String focusLength(int seconds) {
  final minutes = seconds ~/ 60;
  final left = seconds % 60;
  if (minutes == 0) return '$left 秒';
  return left == 0 ? '$minutes 分钟' : '$minutes 分 $left 秒';
}

const _stages = [
  (0, '初遇', '晨间松岛', IslandPeriod.morning),
  (AmuGrowth.butterflyDew, '相识', '林间白蝶', IslandPeriod.noon),
  (AmuGrowth.fireflyDew, '相伴', '湖畔萤火', IslandPeriod.night),
  (AmuGrowth.petalDew, '相依', '暮色花雨', IslandPeriod.dusk),
];

String? newestDiscovery(int total, int added) {
  for (final (threshold, _, name, _) in _stages.reversed) {
    if (threshold > total - added && threshold <= total) return name;
  }
  return null;
}

Future<void> _sheet(
  BuildContext context,
  Widget body,
) => showModalBottomSheet<void>(
  context: context,
  backgroundColor: Colors.transparent,
  isScrollControlled: true,
  useSafeArea: true,
  sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
      ? AnimationStyle.noAnimation
      : null,
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        enabled: !MediaQuery.highContrastOf(context),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: MediaQuery.highContrastOf(context)
                  ? const [Color(0xff182f48), Color(0xff0b1929)]
                  : const [
                      Color(0xf0385068),
                      Color(0xf4132c40),
                      Color(0xfd091b2e),
                    ],
            ),
          ),
          child: DefaultTextStyle(
            style: const TextStyle(
              color: Colors.white,
              fontSize: 15,
              height: 1.5,
            ),
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 16),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 14, 24, 16),
                child: body,
              ),
            ),
          ),
        ),
      ),
    ),
  ),
);

class _SheetTitle extends StatelessWidget {
  const _SheetTitle(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 21,
            fontWeight: FontWeight.w600,
            letterSpacing: .8,
          ),
        ),
      ),
      IconButton(
        tooltip: '关闭',
        icon: const IslandIcon(IslandGlyph.close, size: 21),
        onPressed: () => Navigator.pop(context),
      ),
    ],
  );
}

Future<void> showAmuJournal(
  BuildContext context,
  AmuGrowth growth, {
  bool memories = false,
}) => _sheet(context, _JournalBody(growth, memories));

class _JournalBody extends StatelessWidget {
  const _JournalBody(this.growth, this.memories);
  final AmuGrowth growth;
  final bool memories;

  String get _summary {
    final activities = [
      if (growth.focusCount > 0) '专注了 ${focusLength(growth.focusSeconds)}',
      if (growth.breathRounds > 0)
        '呼吸了 ${growth.breathRounds} 轮'
      else if (growth.breathCount > 0)
        '做了 ${growth.breathCount} 次呼吸练习',
    ];
    return '和${growth.name}一起${activities.join('，')}';
  }

  @override
  Widget build(BuildContext context) {
    final next = growth.nextDew;
    final total = growth.dew;
    const pale = TextStyle(fontSize: 14, color: Color(0xffd6e6f4), height: 1.6);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SheetTitle(memories ? '共同回忆' : '露珠与成长'),
        const SizedBox(height: 14),
        if (memories) ...[
          if (growth.memoryCount == 0)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 22),
              child: Text('和${growth.name}一起专注或呼吸后，第一段回忆就会留在这里。', style: pale),
            )
          else ...[
            Text(_summary),
            const SizedBox(height: 12),
            if (growth.memoryCount > 8) const Text('最近 8 次', style: pale),
            for (final entry in growth.recent) ...[
              const Divider(color: Colors.white24, height: 24),
              _MemoryRow(entry, pale),
            ],
          ],
        ] else ...[
          Row(
            children: [
              const Icon(
                Icons.water_drop_outlined,
                size: 31,
                color: Color(0xffdaefff),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  '$total 滴露珠',
                  style: const TextStyle(
                    fontSize: 27,
                    letterSpacing: .7,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            next == null
                ? '四处风景都已遇见，新的露珠会继续留下。'
                : '再收集 ${next - total} 滴，就能看见${_stages.firstWhere((s) => s.$1 == next).$3}。',
            style: pale,
          ),
          const SizedBox(height: 22),
          for (final (threshold, stage, name, period) in _stages)
            _Place(
              name: name,
              period: period,
              stage: stage,
              threshold: threshold,
              total: total,
            ),
          const Divider(color: Colors.white24, height: 32),
          Text(
            '每天第一次抚摸${growth.name}可收获 1 滴。每次专注，每满 5 分钟收获 1 滴。完成一组节拍呼吸，或自由呼吸满 1 分钟后结束，可收获 2 滴。离岛多久都不会减少。',
            style: pale,
          ),
        ],
      ],
    );
  }
}

class _MemoryRow extends StatelessWidget {
  const _MemoryRow(this.entry, this.secondary);
  final AmuMemory entry;
  final TextStyle secondary;

  @override
  Widget build(BuildContext context) {
    final length = focusLength(entry.seconds);
    final date = entry.day.replaceAll('-', ' / ');
    final mode = entry.pattern == '4-7-8' ? '4-7-8 呼吸' : entry.pattern;
    final (title, subtitle) = switch (mode) {
      null => ('${entry.completed ? "完成专注" : "专注片刻"} · $length', date),
      '自由呼吸' when entry.rounds > 0 => (
        '自由呼吸 · 共 $length',
        '$date · 含 ${entry.rounds} 轮节拍',
      ),
      _ when entry.rounds > 0 => (
        '$mode · ${entry.rounds} 轮',
        '$date · $length',
      ),
      _ => ('$mode · $length', date),
    };
    return MergeSemantics(
      child: Row(
        children: [
          Icon(
            entry.isBreath ? Icons.air_rounded : Icons.eco_outlined,
            size: 22,
            color: const Color(0xffc4e4db),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title),
                Text(subtitle, style: secondary),
              ],
            ),
          ),
          if (entry.dew > 0) Text('+${entry.dew} 滴', style: secondary),
        ],
      ),
    );
  }
}

class _Place extends StatelessWidget {
  const _Place({
    required this.name,
    required this.stage,
    required this.period,
    required this.threshold,
    required this.total,
  });
  final String name, stage;
  final IslandPeriod period;
  final int threshold, total;

  @override
  Widget build(BuildContext context) {
    final seen = total >= threshold;
    return TextButton(
      onPressed: !seen
          ? null
          : () => Navigator.of(context).push(
              CupertinoPageRoute<void>(
                builder: (_) => Scaffold(
                  backgroundColor: const Color(0xff14283f),
                  body: Stack(
                    fit: StackFit.expand,
                    children: [
                      IslandLandscape(
                        minutes: period.anchor,
                        scrubbing: false,
                        forest: false,
                        visible: true,
                        dew: total,
                      ),
                      SafeArea(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(22, 12, 22, 24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              IconButton.filledTonal(
                                style: IconButton.styleFrom(
                                  backgroundColor: const Color(0x77081e32),
                                ),
                                tooltip: '返回成长记录',
                                icon: const Icon(
                                  Icons.chevron_left_rounded,
                                  color: Colors.white,
                                ),
                                onPressed: () => Navigator.pop(context),
                              ),
                              const Spacer(),
                              Text(
                                name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 28,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1.4,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${period.name} · $stage',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 56),
        alignment: Alignment.centerLeft,
        foregroundColor: Colors.white,
        disabledForegroundColor: const Color(0xffb1c7da),
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 9),
        textStyle: const TextStyle(fontSize: 15),
      ),
      child: Row(
        children: [
          Icon(
            seen
                ? Icons.check_circle_outline_rounded
                : Icons.radio_button_unchecked_outlined,
            size: 19,
          ),
          const SizedBox(width: 14),
          Expanded(child: Text('$stage  ·  $name')),
          if (!seen)
            Text('$threshold 滴')
          else ...[
            const Text('回看'),
            const Icon(Icons.chevron_right, size: 19),
          ],
        ],
      ),
    );
  }
}

Future<void> renameAmu(BuildContext context, AmuGrowth growth) =>
    _sheet(context, _Rename(growth));

class _Rename extends StatefulWidget {
  const _Rename(this.growth);
  final AmuGrowth growth;
  @override
  State<_Rename> createState() => _RenameState();
}

class _RenameState extends State<_Rename> {
  late final _text = TextEditingController(text: widget.growth.name);
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_busy) return;
    final value = _text.value;
    if (value.isComposingRangeValid && !value.composing.isCollapsed) return;
    final error = AmuGrowth.nameError(value.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.growth.rename(value.text);
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = '暂时无法保存，请稍后再试';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _SheetTitle('给它取个名字'),
      const SizedBox(height: 15),
      TextField(
        autofocus: true,
        controller: _text,
        enabled: !_busy,
        style: const TextStyle(fontSize: 21, color: Colors.white),
        cursorColor: Colors.white,
        onChanged: (_) {
          if (_error != null) setState(() => _error = null);
        },
        onSubmitted: (_) => _save(),
        decoration: InputDecoration(
          filled: true,
          fillColor: Colors.black12,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(20),
            borderSide: BorderSide.none,
          ),
          hintText: '伙伴名字',
          hintStyle: const TextStyle(color: Colors.white70),
          helperText: '1 至 12 个字',
          helperStyle: const TextStyle(color: Colors.white70, fontSize: 13),
          errorText: _error,
          errorStyle: const TextStyle(color: Color(0xffffd2bf), fontSize: 14),
        ),
      ),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: _busy ? null : _save,
        style: FilledButton.styleFrom(
          backgroundColor: Colors.white,
          foregroundColor: const Color(0xff153045),
          minimumSize: const Size(48, 52),
        ),
        child: Text(_busy ? '保存中' : '保存名字'),
      ),
    ],
  );
}
