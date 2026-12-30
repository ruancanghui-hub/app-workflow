import 'dart:ui' show ImageFilter;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../../core/haptics/healing_haptics.dart';
import '../../island/island_catalog.dart';
import '../../navigation/app_navigation.dart';
import '../../tabs/home/home_scene_catalog.dart';
import '../island_focus.dart';

export '../island_focus.dart' show FocusEndCallback, openIslandFocus;

typedef _Selection = ({String soundId, int minutes});

Future<void> showFocusStartSheet(
  BuildContext context, {
  String? soundId,
  int initialMinutes = 15,
  FocusEndCallback? onFocusEnd,
  Future<void> Function(bool muted)? onBreathe,
}) async {
  final selection = await showModalBottomSheet<_Selection>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) =>
        _FocusStartSheet(soundId, initialMinutes, onFocusEnd != null),
  );
  if (selection == null || !context.mounted) return;
  if (onFocusEnd == null) {
    return openFocusSession(
      soundId: selection.soundId,
      minutes: selection.minutes,
    );
  }
  await openIslandFocus(
    context,
    soundId: selection.soundId,
    target: Duration(minutes: selection.minutes),
    onFocusEnd: onFocusEnd,
    onBreathe: onBreathe,
  );
}

class _FocusStartSheet extends StatefulWidget {
  const _FocusStartSheet(this.soundId, this.initialMinutes, this.island);
  final String? soundId;
  final int initialMinutes;
  final bool island;

  @override
  State<_FocusStartSheet> createState() => _FocusStartSheetState();
}

class _FocusStartSheetState extends State<_FocusStartSheet> {
  int get _minMinutes => widget.island ? 1 : 3;
  int get _maxMinutes => widget.island ? 90 : 180;
  late final List<HomeScene> _scenes = [
    if (widget.island && widget.soundId == natureFocusScene.id)
      natureFocusScene
    else if (widget.island &&
        !HomeSceneCatalog.sceneIds.contains(widget.soundId))
      ?IslandCatalog.byId[widget.soundId],
    ...HomeSceneCatalog.scenes,
  ];

  late int _minutes;
  late String _soundId;
  late FixedExtentScrollController _minuteController;
  var _starting = false;

  @override
  void initState() {
    super.initState();
    _minutes = widget.initialMinutes.clamp(_minMinutes, _maxMinutes);
    _soundId = _scenes.any((s) => s.id == widget.soundId)
        ? widget.soundId!
        : 'forest_stream';
    _minuteController = FixedExtentScrollController(
      initialItem: _minutes - _minMinutes,
    );
  }

  @override
  void dispose() {
    _minuteController.dispose();
    super.dispose();
  }

  HomeScene get _scene => _scenes.firstWhere((s) => s.id == _soundId);

  Future<void> _pickTheme() async {
    final scenes = _scenes;
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF2A2F3A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(8, 16, 8, 24),
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  widget.island ? '选择声景' : '选择白噪音',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              ...scenes.map(
                (s) => ListTile(
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(20),
                    child: Image.asset(
                      s.backgroundAsset,
                      cacheWidth: 144,
                      excludeFromSemantics: true,
                      width: 40,
                      height: 40,
                      fit: BoxFit.cover,
                    ),
                  ),
                  title: Text(
                    s.title,
                    style: const TextStyle(color: Colors.white),
                  ),
                  subtitle: Text(
                    s.copy,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                  onTap: () => Navigator.of(ctx).pop(s.id),
                ),
              ),
            ],
          ),
        );
      },
    );
    if (picked != null && mounted) {
      setState(() => _soundId = picked);
    }
  }

  void _startFocus() {
    if (_starting) return;
    setState(() => _starting = true);
    HealingHaptics.medium();
    Navigator.of(context).pop((soundId: _soundId, minutes: _minutes));
  }

  Widget _islandDuration() {
    final large = MediaQuery.textScalerOf(context).scale(14) > 19;
    return Column(
      children: [
        Text(
          '专注时长：$_minutes 分钟',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w500,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
        ),
        Semantics(
          label: '调整专注时长',
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 2,
              activeTrackColor: Colors.white,
              inactiveTrackColor: Colors.white30,
              thumbColor: Colors.white,
              overlayColor: Colors.white12,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 9),
            ),
            child: Slider(
              min: _minMinutes.toDouble(),
              max: _maxMinutes.toDouble(),
              value: _minutes.toDouble(),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 24),
              semanticFormatterCallback: (v) => '${v.round()} 分钟',
              onChanged: (v) => setState(() => _minutes = v.round()),
            ),
          ),
        ),
        Material(
          color: Colors.black12,
          borderRadius: BorderRadius.circular(30),
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: LayoutBuilder(
              builder: (context, box) => Wrap(
                children: [
                  for (final value in const [15, 25, 45, 60])
                    SizedBox(
                      width: box.maxWidth / (large ? 2 : 4),
                      child: Semantics(
                        selected: value == _minutes,
                        child: TextButton(
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            minimumSize: const Size.square(48),
                            foregroundColor: Colors.white,
                            backgroundColor: value == _minutes
                                ? Colors.white24
                                : null,
                          ),
                          onPressed: () => setState(() => _minutes = value),
                          child: Text('$value 分'),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    final itemCount = _maxMinutes - _minMinutes + 1;
    final contrast = MediaQuery.highContrastOf(context);
    final content = Material(
      color: !widget.island
          ? const Color(0xE6282E3A)
          : contrast
          ? const Color(0xff162840)
          : const Color(0xdd17324b),
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.island ? '专注设置' : '心流专注',
              style: const TextStyle(
                color: Colors.white,
                fontSize: 18,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (widget.island) ...[
              const SizedBox(height: 20),
              _islandDuration(),
            ] else ...[
              const SizedBox(height: 8),
              SizedBox(
                height: 160,
                child: CupertinoTheme(
                  data: const CupertinoThemeData(brightness: Brightness.dark),
                  child: CupertinoPicker(
                    scrollController: _minuteController,
                    itemExtent: 40,
                    onSelectedItemChanged: (index) {
                      setState(() => _minutes = _minMinutes + index);
                    },
                    children: [
                      for (var i = 0; i < itemCount; i++)
                        Center(
                          child: Text(
                            '${_minMinutes + i} 分钟',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 22,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              Text(
                '专注时长：$_minutes 分钟',
                style: const TextStyle(color: Color(0x99FFFFFF), fontSize: 13),
              ),
            ],
            const SizedBox(height: 18),
            Material(
              color: widget.island ? Colors.white10 : const Color(0xFF1F2530),
              borderRadius: BorderRadius.circular(18),
              child: InkWell(
                onTap: _pickTheme,
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(22),
                        child: Image.asset(
                          _scene.backgroundAsset,
                          cacheWidth: 144,
                          excludeFromSemantics: true,
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _scene.title,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              widget.island ? '声景' : '专注助手',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: Colors.white38),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton(
                onPressed: _starting ? null : _startFocus,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFF1A1F28),
                  disabledBackgroundColor: Colors.white70,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
                child: Text(
                  _starting ? '启动中…' : '开始专注',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(12, 0, 12, 12 + bottom),
      child: !widget.island || contrast
          ? content
          : ClipRRect(
              borderRadius: BorderRadius.circular(28),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: content,
              ),
            ),
    );
  }
}
