import 'package:flutter/material.dart';

import '../../core/haptics/healing_haptics.dart';
import '../../core/widgets/island_press.dart';
import 'meditation_guide.dart';
import 'meditation_widgets.dart';

class MeditationPicker extends StatefulWidget {
  const MeditationPicker({
    super.key,
    required this.guide,
    required this.minutes,
    required this.onGuide,
    required this.onMinutes,
    required this.onStart,
  });

  final MeditationGuide guide;
  final int minutes;
  final ValueChanged<MeditationGuide> onGuide;
  final ValueChanged<int> onMinutes;
  final VoidCallback onStart;

  @override
  State<MeditationPicker> createState() => _MeditationPickerState();
}

class _MeditationPickerState extends State<MeditationPicker> {
  double get _tileWidth => (MediaQuery.textScalerOf(context).scale(14) * 2 + 8)
      .clamp(76.0, double.infinity);
  static const _presets = [3, 5, 10, 20];
  final _scroll = ScrollController();

  @override
  void didUpdateWidget(MeditationPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.guide == widget.guide || !_scroll.hasClients) return;
    final target =
        ((widget.guide.index + .5) * _tileWidth -
                _scroll.position.viewportDimension / 2)
            .clamp(0.0, _scroll.position.maxScrollExtent);
    final duration = motion(context);
    if (duration == Duration.zero) {
      _scroll.jumpTo(target);
    } else {
      _scroll.animateTo(target, duration: duration, curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _browse() async {
    final guide = await meditationSheet<MeditationGuide>(
      context,
      (_) => _GuideLibrary(selected: widget.guide),
    );
    if (mounted && guide != null) widget.onGuide(guide);
  }

  Future<void> _custom() async {
    var value = widget.minutes;
    final minutes = await meditationSheet<int>(
      context,
      (ctx) => StatefulBuilder(
        builder: (ctx, update) {
          return Column(
            children: [
              Text('自定时长', style: meditationTitle.copyWith(fontSize: 19)),
              const SizedBox(height: 16),
              Text('$value 分钟', style: meditationTitle),
              Row(
                children: [
                  IconButton(
                    tooltip: '减少一分钟',
                    color: Colors.white,
                    onPressed: value > 1 ? () => update(() => value--) : null,
                    icon: const Icon(Icons.remove_rounded),
                  ),
                  Expanded(
                    child: Slider(
                      value: value.toDouble(),
                      min: 1,
                      max: 90,
                      divisions: 89,
                      activeColor: const Color(0xFFA7E1D9),
                      semanticFormatterCallback: (v) => '${v.round()} 分钟',
                      onChanged: (v) => update(() => value = v.round()),
                    ),
                  ),
                  IconButton(
                    tooltip: '增加一分钟',
                    color: Colors.white,
                    onPressed: value < 90 ? () => update(() => value++) : null,
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              MeditationAction('确定', () => Navigator.pop(ctx, value)),
            ],
          );
        },
      ),
    );
    if (mounted && minutes != null) widget.onMinutes(minutes);
  }

  Future<void> _preview() async {
    final guide = widget.guide;
    final start = await meditationSheet<bool>(
      context,
      (ctx) => Column(
        children: [
          Text(guide.title, style: meditationTitle.copyWith(fontSize: 21)),
          const SizedBox(height: 8),
          Text(
            '${widget.minutes} 分钟  ·  ${guide.cues.length} 段文字引导',
            style: const TextStyle(color: Color(0xFFE2EEEE), fontSize: 14),
          ),
          const SizedBox(height: 18),
          for (final (i, cue) in guide.cues.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    meditationTime(guide.cueStart(i, widget.minutes * 60)),
                    style: const TextStyle(
                      color: Color(0xFFABE6DF),
                      fontSize: 15,
                      height: 1.7,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      cue,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        height: 1.6,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 22),
          MeditationAction(
            '开始这次练习',
            () => Navigator.pop(ctx, true),
            icon: Icons.play_arrow_rounded,
          ),
          TextButton(
            style: TextButton.styleFrom(
              foregroundColor: Colors.white,
              minimumSize: const Size(96, 48),
            ),
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('再看看'),
          ),
        ],
      ),
    );
    if (mounted && start == true) widget.onStart();
  }

  Widget _tile(MeditationGuide guide) {
    final chosen = widget.guide == guide;
    return IslandPress(
      label: guide.title,
      selected: chosen,
      onTap: () => widget.onGuide(guide),
      child: SizedBox(
        width: _tileWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedScale(
              scale: chosen ? 1 : .846,
              curve: Curves.easeOutCubic,
              duration: motion(context),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  boxShadow: chosen
                      ? const [
                          BoxShadow(
                            color: Color(0x9984DFDD),
                            blurRadius: 15,
                            spreadRadius: -1,
                          ),
                        ]
                      : null,
                ),
                child: ClipOval(
                  child: Image.asset(
                    guide.image,
                    fit: BoxFit.cover,
                    width: 60,
                    height: 60,
                    cacheWidth: 156,
                    color: chosen ? Colors.transparent : Colors.black26,
                    colorBlendMode: BlendMode.srcATop,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              guide.label,
              style: TextStyle(
                color: chosen ? Colors.white : const Color(0xFFD5E0E6),
                fontSize: 14,
                fontWeight: chosen ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
            const SizedBox(height: 6),
            AnimatedContainer(
              duration: motion(context),
              height: 3,
              width: chosen ? 16 : 0,
              decoration: BoxDecoration(
                color: const Color(0xFFCEF8EA),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(
    String title,
    String action,
    IconData icon,
    VoidCallback onTap, {
    int? count,
  }) {
    const tint = Color(0xFFC7F7EF);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        children: [
          Text(
            title,
            textAlign: TextAlign.left,
            style: const TextStyle(fontSize: 13, color: Color(0xFFD5E0E6)),
          ),
          IslandPress(
            label: count == null ? action : '$action，共 $count 个',
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 16, color: tint),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      action,
                      style: const TextStyle(fontSize: 13, color: tint),
                    ),
                  ),
                  if (count != null)
                    Text(
                      '  $count',
                      style: const TextStyle(fontSize: 13, color: tint),
                    ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: tint,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final custom = !_presets.contains(widget.minutes);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _section(
          '练习主题 · ${MeditationGroup.of(widget.guide).name}',
          '全部练习',
          Icons.grid_view_rounded,
          _browse,
          count: MeditationGuide.values.length,
        ),
        SizedBox(
          // The image, gap and selection mark have a fixed size. Allow the
          // label to grow with the user's text settings.
          height: 107 + MediaQuery.textScalerOf(context).scale(14) * 1.45,
          child: ListView.builder(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            itemExtent: _tileWidth,
            itemCount: MeditationGuide.values.length,
            itemBuilder: (_, i) =>
                Center(child: _tile(MeditationGuide.values[i])),
          ),
        ),
        _section('练习时长（分钟）', '预览引导', Icons.menu_book_rounded, _preview),
        const SizedBox(height: 4),
        MistGlass(
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Row(
              children: [
                for (final value in _presets)
                  Expanded(
                    child: MeditationAction(
                      '$value',
                      () => widget.onMinutes(value),
                      selected: widget.minutes == value,
                      label: '$value 分钟',
                    ),
                  ),
                Expanded(
                  child: MeditationAction(
                    custom ? '${widget.minutes}' : '自定',
                    _custom,
                    selected: custom,
                    label: custom ? '自定 ${widget.minutes} 分钟' : '自定时长',
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 18),
        MeditationAction('开始冥想', () {
          HealingHaptics.light();
          widget.onStart();
        }, icon: Icons.play_arrow_rounded),
        const SizedBox(height: 12),
      ],
    );
  }
}

class _GuideLibrary extends StatefulWidget {
  const _GuideLibrary({required this.selected});

  final MeditationGuide selected;

  @override
  State<_GuideLibrary> createState() => _GuideLibraryState();
}

class _GuideLibraryState extends State<_GuideLibrary> {
  late MeditationGroup _group = MeditationGroup.of(widget.selected);

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Semantics(
                header: true,
                child: Text(
                  '全部练习',
                  style: meditationTitle.copyWith(fontSize: 21),
                ),
              ),
            ),
            IconButton(
              tooltip: '关闭练习列表',
              color: Colors.white,
              icon: const Icon(Icons.close_rounded),
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final minWidth =
                MediaQuery.textScalerOf(context).scale(15) * 2 + 16;
            final columns = constraints.maxWidth / 4 >= minWidth ? 4 : 2;
            return Wrap(
              runSpacing: 6,
              children: [
                for (final group in MeditationGroup.values)
                  SizedBox(
                    width: constraints.maxWidth / columns,
                    child: MeditationAction(
                      group.name,
                      () => setState(() => _group = group),
                      selected: group == _group,
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        for (final guide in _group.guides)
          IslandPress(
            key: ValueKey(guide),
            label: '${guide.title}，${guide.subtitle}',
            selected: guide == widget.selected,
            onTap: () => Navigator.pop(context, guide),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Image.asset(
                      guide.image,
                      width: 56,
                      height: 56,
                      cacheWidth: 156,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          guide.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          guide.subtitle,
                          style: const TextStyle(
                            color: Color(0xFFD5E0E6),
                            fontSize: 13,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    guide == widget.selected
                        ? Icons.check_rounded
                        : Icons.chevron_right_rounded,
                    color: guide == widget.selected
                        ? const Color(0xFFA7E1D9)
                        : Colors.white54,
                    size: 20,
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}
