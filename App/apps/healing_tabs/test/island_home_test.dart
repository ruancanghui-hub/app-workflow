import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/core/compliance/local_data_wiper.dart';
import 'package:healing_tabs/core/storage/key_value_store.dart';
import 'package:healing_tabs/data/sleep_repository_impl.dart';
import 'package:healing_tabs/domain/repositories/sleep_repository.dart';
import 'package:healing_tabs/features/island/island_dock.dart';
import 'package:healing_tabs/features/island/island_shell.dart';
import 'package:healing_tabs/features/island/island_time.dart';
import 'package:healing_tabs/features/root_shell/pages/root_shell_page.dart';
import 'package:healing_tabs/features/root_shell/root_shell_controller.dart';

import 'fake_sound_audio_player.dart';

class _Audio extends FakeSoundAudioPlayer {
  String? asset;
  bool unavailable = false;
  @override
  Future<void> prepareAsset(String assetPath) async {
    if (unavailable) throw StateError('unavailable');
    asset = assetPath;
    await super.prepareAsset(assetPath);
  }
}

void main() {
  late _Audio player;
  late FakeKeyValueStore store;
  setUp(() {
    Get.testMode = true;
    store = FakeKeyValueStore();
    player = _Audio();
    Get.put<KeyValueStore>(store);
    Get.put<SleepRepository>(SleepRepositoryImpl(store));
    Get.put(AppAudioCoordinator(player));
    Get.put(RootShellController());
  });
  tearDown(() {
    Get.reset();
    player.disposeForTest();
  });

  Future<void> start(
    WidgetTester t, {
    Size size = const Size(390, 844),
    double scale = 1,
    bool reduce = true,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale),
            disableAnimations: reduce,
            padding: const EdgeInsets.only(top: 47, bottom: 34),
            viewPadding: const EdgeInsets.only(top: 47, bottom: 34),
          ),
          child: child!,
        ),
        home: const IslandShell(),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 700));
  }

  Future<void> hit(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.pump();
    await t.pump(const Duration(milliseconds: 650));
    await t.pump();
  }

  Finder dock(String title) =>
      find.descendant(of: find.byType(IslandDock), matching: find.text(title));
  Finder preset(int index) => find.byKey(ValueKey('light-$index'));

  testWidgets(
    'iOS 正式入口默认进入小岛，首屏提供声音和足迹',
    (t) async {
      await t.pumpWidget(const MaterialApp(home: RootShellPage()));
      await t.pump();
      expect(find.byType(IslandShell), findsOneWidget);
      expect(dock('声音'), findsOneWidget);
      expect(dock('足迹'), findsOneWidget);
      await t.pumpWidget(const SizedBox.shrink());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  test('问候与昼夜边界精确到本地分钟', () {
    for (final (time, p) in [
      (299, 3),
      (300, 0),
      (599, 0),
      (600, 1),
      (1019, 1),
      (1020, 2),
      (1259, 2),
      (1260, 3),
      (1439, 3),
    ]) {
      expect(IslandPeriod.at(time).index, p);
    }
  });

  testWidgets('默认晨间松岛预览并撤销，确认夜晚后重开，清除时移除偏好', (t) async {
    await start(t);
    expect(find.text('早上好'), findsOneWidget);
    expect(find.text('相伴第 1 天'), findsOneWidget);
    expect(find.text('山间云海'), findsOneWidget);
    expect(t.getRect(find.byType(IslandDock)).bottom, closeTo(810, .1));
    await hit(t, find.text('早上好'));
    await hit(t, preset(2));
    expect(find.text('18:12'), findsOneWidget);
    await hit(t, find.byTooltip('取消换光'));
    expect(find.text('早上好'), findsOneWidget);
    expect(await store.getString('island_clock_v1'), isNull);
    await hit(t, find.text('早上好'));
    await hit(t, preset(3));
    await hit(t, find.text('留在此刻'));
    expect(find.text('晚上好'), findsOneWidget);
    expect(find.text('湖畔月夜'), findsOneWidget);
    expect(player.isPlaying, isFalse);
    expect(await store.getString('island_clock_v1'), '1365');
    await t.pumpWidget(const SizedBox());
    await start(t);
    expect(find.text('晚上好'), findsOneWidget);
    await LocalDataWiper.wipeAll(store);
    expect(await store.getString('island_clock_v1'), isNull);
    expect(await store.getString('island_first_day_v1'), isNull);
  });

  testWidgets('滑动预览手动时间与跟随系统时间分开保存', (t) async {
    await start(t);
    await hit(t, find.text('早上好'));
    await t.drag(find.byType(Slider), const Offset(84, 0));
    await t.pump();
    expect(find.text('07:16'), findsNothing);
    await hit(t, find.text('跟随本地时间'));
    await hit(t, find.text('留在此刻'));
    expect(await store.getString('island_clock_v1'), 'auto');
    expect(find.text(IslandPeriod.at(localMinutes()).greeting), findsOneWidget);
  });

  testWidgets('玻璃镜片拖出撤销，松手才换栏，支持点按返回', (t) async {
    await start(t, reduce: false);
    final origin = t.getCenter(dock('小岛'));
    final drag = await t.startGesture(origin);
    await drag.moveBy(const Offset(190, 0));
    await t.pump(const Duration(milliseconds: 60));
    expect(find.text('早上好'), findsOneWidget);
    await drag.moveBy(const Offset(0, -105));
    await drag.up();
    await t.pump();
    expect(find.text('早上好'), findsOneWidget);
    await t.dragFrom(origin, const Offset(220, 0));
    await t.pump();
    expect(find.text('休息与健康'), findsOneWidget);
    await hit(t, dock('声音'));
    expect(find.text('自然'), findsOneWidget);
    await hit(t, dock('小岛'));
    expect(find.text('早上好'), findsOneWidget);
  });

  testWidgets('切换时光与导航不打断原音，用户可暂停继续', (t) async {
    await start(t);
    await hit(t, find.bySemanticsLabel('播放声景'));
    expect(player.asset, 'assets/sounds/山间云海.wav');
    expect(player.isPlaying, isTrue);
    await hit(t, find.text('早上好'));
    await hit(t, preset(3));
    await hit(t, find.text('留在此刻'));
    expect(player.isPlaying, isTrue);
    expect(find.text('山间云海'), findsOneWidget);
    await hit(t, dock('声音'));
    await hit(t, find.text('森林溪流'));
    expect(player.asset, 'assets/sounds/森林溪流.mp3');
    await hit(t, dock('小岛'));
    await hit(t, find.bySemanticsLabel('暂停声景'));
    expect(player.isPlaying, isFalse);
    await hit(t, find.bySemanticsLabel('播放声景'));
    expect(player.isPlaying, isTrue);
  });

  testWidgets('声源失败保留重试入口', (t) async {
    await start(t);
    player.unavailable = true;
    await hit(t, find.bySemanticsLabel('播放声景'));
    expect(find.textContaining('轻点重试'), findsOneWidget);
    player.unavailable = false;
    await hit(t, find.bySemanticsLabel('播放声景'));
    expect(player.isPlaying, isTrue);
  });

  testWidgets('全景可退出，夜间阿沐保持睡姿', (t) async {
    await store.setString('island_clock_v1', '1365');
    await start(t);
    await hit(t, find.bySemanticsLabel('进入全景'));
    expect(find.bySemanticsLabel('退出全景'), findsOneWidget);
    await hit(t, find.bySemanticsLabel('退出全景'));
    await hit(t, find.bySemanticsLabel('我的伙伴阿沐'));
    expect(find.text('轻轻陪它'), findsOneWidget);
    await hit(t, find.text('轻轻陪它'));
    expect(find.textContaining('尾尖'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('紧凑布局和大字不溢出，四工具可达', (t) async {
    await start(t, size: const Size(320, 568), scale: 1.6);
    for (final label in ['专注', '呼吸', '冥想', '伴睡']) {
      expect(find.text(label).hitTestable(), findsOneWidget);
    }
    expect(t.takeException(), isNull);
    await hit(t, dock('声音'));
    expect(t.takeException(), isNull);
  });

  testWidgets('首页 iOS 触区、语义与对比度', (t) async {
    final semantics = t.ensureSemantics();
    try {
      await start(t);
      await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(t, meetsGuideline(textContrastGuideline));
      await hit(t, find.text('早上好'));
      await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(t, meetsGuideline(textContrastGuideline));
    } finally {
      semantics.dispose();
    }
  });
}
