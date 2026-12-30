import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:healing_tabs/app/routes/app_routes.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/features/meditation/meditation_guide.dart';
import 'package:healing_tabs/features/meditation/pages/meditation_practice_page.dart';
import 'package:healing_tabs/features/meditation/pages/meditation_summary_page.dart';
import 'package:healing_tabs/features/tabs/home/home_scene_catalog.dart';

import 'fake_sound_audio_player.dart';

void main() {
  late FakeSoundAudioPlayer player;
  late AppAudioCoordinator audio;

  setUp(() {
    Get.testMode = true;
    player = FakeSoundAudioPlayer();
    audio = Get.put(AppAudioCoordinator(player), permanent: true);
  });

  tearDown(() {
    Get.reset();
    player.disposeForTest();
  });

  Future<void> launch(
    WidgetTester t, {
    int minutes = 5,
    bool compact = false,
    bool reduce = true,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = compact ? const Size(320, 568) : const Size(390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      GetMaterialApp(
        initialRoute: AppRoutes.home,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: reduce,
            textScaler: TextScaler.linear(compact ? 1.65 : 1),
            padding: const EdgeInsets.only(top: 47, bottom: 34),
          ),
          child: child!,
        ),
        getPages: [
          GetPage(
            name: AppRoutes.home,
            page: () => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed: () => Get.toNamed(
                    AppRoutes.meditationPractice,
                    arguments: minutes,
                  ),
                  child: const Text('小岛'),
                ),
              ),
            ),
          ),
          GetPage(
            name: AppRoutes.meditationPractice,
            page: () =>
                MeditationPracticePage(stopwatch: t.binding.clock.stopwatch()),
          ),
          GetPage(
            name: AppRoutes.meditationSummary,
            page: MeditationSummaryPage.new,
          ),
        ],
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('小岛'));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> access(WidgetTester t) async {
    final handle = t.ensureSemantics();
    try {
      await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(t, meetsGuideline(textContrastGuideline));
    } finally {
      handle.dispose();
    }
  }

  test('保留八个经典主题，二十四个主题各有五段指引、包内画面和可播放的本地声景', () {
    final guides = MeditationGuide.values;
    final classics = guides.take(8);
    expect(classics.map((g) => g.title), [
      '晨光入湖',
      '林间听音',
      '身体扫描',
      '云过山间',
      '潮汐专注',
      '对己温柔',
      '日落归心',
      '月下入静',
    ]);
    expect(classics.map((g) => g.image).toSet(), hasLength(8));
    expect(classics.expand((g) => g.cues).toSet(), hasLength(40));
    expect(guides, hasLength(24));
    expect(guides.map((g) => g.title).toSet(), hasLength(24));
    expect(guides.map((g) => g.label).toSet(), hasLength(24));
    expect(guides.map((g) => g.image).toSet(), hasLength(24));
    expect(guides.expand((g) => g.cues).toSet(), hasLength(120));
    expect(
      guides.skip(8).map((g) => g.scene),
      unorderedEquals(islandEditions.take(16)),
    );
    expect(MeditationGroup.values, hasLength(4));
    expect(
      MeditationGroup.values.expand((g) => g.guides),
      unorderedEquals(guides),
    );
    for (final group in MeditationGroup.values) {
      expect(group.guides, hasLength(6));
    }
    for (final guide in guides) {
      expect(guide.cues, hasLength(5));
      expect(File(guide.image).lengthSync(), greaterThan(0));
      expect(File(guide.scene.soundAsset).lengthSync(), greaterThan(0));
      expect([0, 12, 34, 60, 88].map((s) => guide.cueAt(s, 100)), [
        0,
        1,
        2,
        3,
        4,
      ]);
      for (var m = 1; m <= 90; m++) {
        for (var index = 0; index < guide.cues.length; index++) {
          final start = guide.cueStart(index, 60 * m);
          expect(guide.cueAt(start, 60 * m), index);
          expect(guide.cueAt(start - 1, 60 * m), index - 1);
        }
      }
    }
  });

  testWidgets('逐组挑选新练习，保留时长，预览与实际练习的切换时间一致', (t) async {
    await launch(t);
    await tap(t, find.text('3'));
    await tap(t, find.text('全部练习'));
    await access(t);
    for (final group in MeditationGroup.values) {
      await tap(t, find.text(group.name));
      for (final guide in group.guides) {
        expect(
          find.bySemanticsLabel('${guide.title}，${guide.subtitle}'),
          findsOneWidget,
        );
      }
    }
    const guide = MeditationGuide.midnight;
    await tap(t, find.text(guide.title));
    expect(find.text('练习主题 · 夜晚'), findsOneWidget);
    expect(find.text(guide.label).hitTestable(), findsOneWidget);
    expect(player.isPlaying, isFalse);
    await tap(t, find.text('预览引导'));
    expect(find.text('3 分钟  ·  5 段文字引导'), findsOneWidget);
    expect(find.text('00:22'), findsOneWidget);
    for (final cue in guide.cues) {
      expect(find.text(cue), findsOneWidget);
    }
    await tap(t, find.text('开始这次练习'));
    await t.pump(const Duration(seconds: 21));
    expect(find.text(guide.cues.first), findsOneWidget);
    await t.pump(const Duration(seconds: 1));
    expect(find.text(guide.cues[1]), findsOneWidget);
    await t.pump(const Duration(seconds: 158));
    await t.pumpAndSettle();
    expect(find.text('静坐 3 分钟'), findsOneWidget);
  });

  testWidgets('新练习主动播放时提供锁屏信息，切换练习不改写暂停中的音轨和进度', (t) async {
    await launch(t);
    await tap(t, find.text('全部练习'));
    await tap(t, find.text('工作'));
    const guide = MeditationGuide.speaking;
    await tap(t, find.text(guide.title));
    await tap(t, find.bySemanticsLabel('播放小岛声景'));
    expect(audio.activeContentId.value, guide.soundId);
    expect(audio.nowPlayingTitle.value, guide.scene.title);
    expect(audio.nowPlayingSubtitle.value, '冥想 · ${guide.title}');
    expect(audio.nowPlayingCover.value, guide.scene.backgroundAsset);
    final version = audio.sourceVersion;
    await player.seek(const Duration(seconds: 19));
    await tap(t, find.bySemanticsLabel('暂停小岛声景'));
    await tap(t, find.text('全部练习'));
    expect(find.text(MeditationGuide.reading.title), findsOneWidget);
    await tap(t, find.text(MeditationGuide.reading.title));
    expect(player.isPlaying, isFalse);
    await tap(t, find.bySemanticsLabel('播放小岛声景'));
    expect(audio.sourceVersion, version);
    expect(player.isPlaying, isTrue);
    expect(await player.position, const Duration(seconds: 19));
    expect(audio.nowPlayingTitle.value, guide.scene.title);
    expect(audio.nowPlayingCover.value, guide.scene.backgroundAsset);
  });

  testWidgets('小屏大字可以关闭练习列表、切换至最后一项，横滑循环回到第一项', (t) async {
    await launch(t, compact: true);
    await tap(t, find.text('全部练习'));
    await tap(t, find.byTooltip('关闭练习列表'));
    expect(find.text(MeditationGuide.dawn.title), findsOneWidget);
    await tap(t, find.text('全部练习'));
    await tap(t, find.text('夜晚'));
    await tap(t, find.text(MeditationGuide.warmth.title));
    expect(
      find.text(MeditationGuide.warmth.label).hitTestable(),
      findsOneWidget,
    );
    await t.ensureVisible(find.text(MeditationGuide.warmth.title));
    await t.pumpAndSettle();
    await t.fling(
      find.text(MeditationGuide.warmth.title),
      const Offset(-200, 0),
      600,
    );
    await t.pumpAndSettle();
    expect(find.text(MeditationGuide.dawn.title), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('文字引导预览跟随时长更新，可直接开始练习', (t) async {
    await launch(t);
    await tap(t, find.text('预览引导'));
    expect(find.text('5 分钟  ·  5 段文字引导'), findsOneWidget);
    expect(find.text('00:36'), findsOneWidget);
    await access(t);
    await tap(t, find.text('再看看'));
    await tap(t, find.text('3'));
    await tap(t, find.text('聆听'));
    await tap(t, find.text('预览引导'));
    expect(find.text('00:22'), findsOneWidget);
    for (final cue in MeditationGuide.listen.cues) {
      expect(find.text(cue), findsOneWidget);
    }
    await tap(t, find.text('开始这次练习'));
    expect(find.text('03:00'), findsOneWidget);
    expect(t.binding.hasScheduledFrame, isFalse);
    await t.pump(const Duration(seconds: 22));
    expect(find.text(MeditationGuide.listen.cues[1]), findsOneWidget);
    await t.pump(const Duration(seconds: 158));
    await t.pumpAndSettle();
    expect(find.text('静坐 3 分钟'), findsOneWidget);
  });

  testWidgets('冥想选择、练习、结束确认、实际时长与回岛，遵循无障碍指南', (t) async {
    await launch(t);
    await access(t);
    expect(find.text('晨光入湖'), findsOneWidget);
    await t.flingFrom(const Offset(270, 300), const Offset(-200, 5), 600);
    await t.pumpAndSettle();
    expect(find.text('林间听音'), findsOneWidget);
    await tap(t, find.text('放松'));
    expect(find.text('身体扫描'), findsOneWidget);
    await tap(t, find.text('10'));
    await tap(t, find.text('开始冥想'));
    expect(find.text('10:00'), findsOneWidget);
    expect(find.text(MeditationGuide.body.cues.first), findsOneWidget);
    await access(t);
    await t.pump(const Duration(seconds: 73));
    expect(find.text(MeditationGuide.body.cues[1]), findsOneWidget);
    await tap(t, find.bySemanticsLabel('暂停练习'));
    expect(find.text('已暂停'), findsOneWidget);
    await t.pump(const Duration(minutes: 3));
    expect(find.text('08:47'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('本次已练习 1 分 13 秒'), findsOneWidget);
    await access(t);
    await tap(t, find.text('返回练习'));
    expect(find.text('已暂停'), findsOneWidget);
    await tap(t, find.text('结束练习'));
    await tap(t, find.text('确认结束'));
    expect(find.text('练习已结束'), findsOneWidget);
    expect(find.text('静坐 1 分 13 秒'), findsOneWidget);
    expect(find.text('练习完成'), findsNothing);
    await tap(t, find.text('仍有杂念'));
    expect(find.text('注意到自己在走神，也是练习的一部分。'), findsOneWidget);
    await access(t);
    await tap(t, find.text('回到小岛'));
    expect(find.text('小岛'), findsOneWidget);
  });

  testWidgets('传入时长、五段指引、自然结束与自主播放，不干预正在播的音源', (t) async {
    await audio.playHomeScene(
      'forest_stream',
      MeditationGuide.body.scene.soundAsset,
    );
    final version = audio.sourceVersion;
    await player.seek(const Duration(seconds: 12));
    await launch(t, minutes: 1);
    await tap(t, find.text('聆听'));
    await tap(t, find.text('开始冥想'));
    expect(find.text('01:00'), findsOneWidget);
    expect(player.isPlaying, isTrue);
    expect(audio.activeContentId.value, 'forest_stream');
    await tap(t, find.bySemanticsLabel('暂停小岛声景'));
    expect(player.isPlaying, isFalse);
    await tap(t, find.bySemanticsLabel('播放小岛声景'));
    expect(player.isPlaying, isTrue);
    expect(await player.position, const Duration(seconds: 12));
    for (final (i, seconds) in [0, 8, 13, 16, 17].indexed) {
      await t.pump(Duration(seconds: seconds));
      expect(find.text(MeditationGuide.listen.cues[i]), findsOneWidget);
    }
    await t.pump(const Duration(seconds: 6));
    await t.pumpAndSettle();
    expect(find.text('练习完成'), findsOneWidget);
    expect(find.text('静坐 1 分钟'), findsOneWidget);
    expect(audio.sourceVersion, version);
    expect(player.isPlaying, isTrue);
    await tap(t, find.text('回到小岛'));
    expect(find.text('小岛'), findsOneWidget);
  });

  testWidgets('小屏大字可自定义 1–90 分钟，进入后台自动暂停，取消结束后接续', (t) async {
    await launch(t, compact: true);
    await tap(t, find.text('自定'));
    await tap(t, find.byTooltip('减少一分钟'));
    expect(find.text('4 分钟'), findsOneWidget);
    await tap(t, find.text('确定'));
    await tap(t, find.text('开始冥想'));
    expect(find.text('04:00'), findsOneWidget);
    await t.pump(const Duration(seconds: 13));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump(const Duration(minutes: 11));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.text('已暂停'), findsOneWidget);
    expect(find.text('03:47'), findsOneWidget);
    await tap(t, find.bySemanticsLabel('继续练习'));
    await tap(t, find.text('结束练习'));
    await t.pump(const Duration(minutes: 5));
    await tap(t, find.text('继续练习'));
    await t.pump(const Duration(seconds: 2));
    expect(find.text('03:45'), findsOneWidget);
    await t.pump(const Duration(minutes: 4));
    await t.pumpAndSettle();
    expect(find.text('静坐 4 分钟'), findsOneWidget);
    expect(t.takeException(), isNull);
    await tap(t, find.text('回到小岛'));
  });

  testWidgets('允许动画时光晕会随暂停停止，主动点播放才启动当前主题声音', (t) async {
    await launch(t, reduce: false);
    await tap(t, find.text('专注'));
    expect(find.text('潮汐专注'), findsOneWidget);
    expect(player.isPlaying, isFalse);
    await tap(t, find.bySemanticsLabel('播放小岛声景'));
    expect(audio.activeContentId.value, MeditationGuide.focus.soundId);
    await t.tap(find.text('开始冥想'));
    await t.pump();
    await t.pump(const Duration(seconds: 7));
    expect(t.binding.hasScheduledFrame, isTrue);
    await t.tap(find.bySemanticsLabel('暂停练习'));
    await t.pumpAndSettle();
    expect(t.binding.hasScheduledFrame, isFalse);
    expect(find.text('04:53'), findsOneWidget);
    await tap(t, find.text('结束练习'));
    await tap(t, find.text('确认结束'));
    expect(find.text('静坐 7 秒'), findsOneWidget);
    await tap(t, find.text('回到小岛'));
  });
}
