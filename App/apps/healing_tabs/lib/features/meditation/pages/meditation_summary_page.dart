import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../app/routes/app_routes.dart';
import '../../../core/haptics/healing_haptics.dart';
import '../../island/amu_journal.dart' show focusLength;
import '../meditation_guide.dart';
import '../meditation_widgets.dart';

class MeditationSummaryPage extends StatefulWidget {
  const MeditationSummaryPage({super.key});
  @override
  State<MeditationSummaryPage> createState() => _MeditationSummaryPageState();
}

class _MeditationSummaryPageState extends State<MeditationSummaryPage> {
  static const _reflections = {
    '平复': '记住此刻的安静，带它去做下一件小事。',
    '放松': '留意肩颈的轻松，再慢慢活动手脚。',
    '仍有杂念': '注意到自己在走神，也是练习的一部分。',
  };

  late final MeditationResult _session;
  String? _emotion;

  @override
  void initState() {
    super.initState();
    final args = Get.arguments;
    // Earlier entry points pass the number of completed minutes.
    final time = Duration(minutes: args is int ? args.clamp(0, 90) : 0);
    _session = args is MeditationResult
        ? args
        : (guide: MeditationGuide.dawn, elapsed: time, target: time);
  }

  void _back() {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.popUntil(
        (route) => route.settings.name == AppRoutes.home || route.isFirst,
      );
    } else {
      Get.offNamed(AppRoutes.home);
    }
  }

  @override
  Widget build(BuildContext context) {
    final complete =
        _session.elapsed > Duration.zero && _session.elapsed >= _session.target;
    return MeditationScenery(
      guide: _session.guide,
      children: [
        Column(
          children: [
            SizedBox(height: MediaQuery.sizeOf(context).height * .065),
            Text(
              _session.guide.title,
              style: const TextStyle(letterSpacing: 3),
            ),
            const SizedBox(height: 12),
            Text(complete ? '练习完成' : '练习已结束', style: meditationTitle),
            const SizedBox(height: 12),
            Text(
              '静坐 ${focusLength(_session.elapsed.inSeconds)}',
              style: const TextStyle(fontSize: 18, letterSpacing: 1.2),
            ),
            const SizedBox(height: 60),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('现在感觉如何？', style: TextStyle(fontSize: 19)),
            const SizedBox(height: 20),
            MistGlass(
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    for (final label in _reflections.keys)
                      Expanded(
                        flex: label.length > 2 ? 4 : 3,
                        child: MeditationAction(label, () {
                          HealingHaptics.selection();
                          setState(
                            () => _emotion = _emotion == label ? null : label,
                          );
                        }, selected: _emotion == label),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Semantics(
              liveRegion: true,
              child: AnimatedSwitcher(
                duration: motion(context),
                child: Text(
                  _reflections[_emotion] ?? '不必急着回答，先感受一下自己。',
                  key: ValueKey(_emotion),
                ),
              ),
            ),
            const SizedBox(height: 40),
            MeditationAction('回到小岛', _back),
            const SizedBox(height: 12),
          ],
        ),
      ],
    );
  }
}
