import 'dart:ui' show SemanticsAction;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/core/http/http_client.dart';
import 'package:healing_tabs/core/storage/key_value_store.dart';
import 'package:healing_tabs/core/widgets/island_press.dart';
import 'package:healing_tabs/data/remote_sound_api.dart';
import 'package:healing_tabs/data/sleep_repository_impl.dart';
import 'package:healing_tabs/data/sound_repository_impl.dart';
import 'package:healing_tabs/domain/models/sleep_session.dart';
import 'package:healing_tabs/features/island/island_home.dart';
import 'package:healing_tabs/features/island/island_time.dart';
import 'package:healing_tabs/features/player/pages/player_page.dart';
import 'package:healing_tabs/features/player/player_controller.dart';
import 'package:healing_tabs/features/sleep_session/pages/sleep_session_page.dart';
import 'package:healing_tabs/features/sleep_session/sleep_session_controller.dart';
import 'package:healing_tabs/features/sleep_session/widgets/sleep_start_sheet.dart';

import 'fake_sound_audio_player.dart';

void main() {
  Widget press({VoidCallback? tap, VoidCallback? hold, bool reduce = false}) =>
      MaterialApp(
        home: Scaffold(
          body: MediaQuery(
            data: MediaQueryData(disableAnimations: reduce),
            child: Center(
              child: IslandPress(
                label: '聆听溪流',
                selected: true,
                onTap: tap,
                onLongPress: hold,
                child: const SizedBox.square(dimension: 56, child: Text('溪流')),
              ),
            ),
          ),
        ),
      );

  double scale(WidgetTester tester) => tester
      .widget<AnimatedScale>(
        find.descendant(
          of: find.byType(IslandPress),
          matching: find.byType(AnimatedScale),
        ),
      )
      .scale;

  testWidgets('按住缩放不缩小触区，拖离边缘或指针取消时不触发', (tester) async {
    var taps = 0;
    await tester.pumpWidget(press(tap: () => taps++));
    final rect = tester.getRect(find.byType(IslandPress));
    final first = await tester.startGesture(
      rect.centerRight - const Offset(2, 0),
    );
    await tester.pump();
    expect(scale(tester), lessThan(1));
    expect(tester.getRect(find.byType(IslandPress)), rect);
    await first.moveBy(const Offset(4, 0));
    await first.up();
    await tester.pumpAndSettle();
    expect(taps, 0);
    expect(scale(tester), 1);
    final second = await tester.startGesture(rect.center);
    await tester.pump();
    await second.cancel();
    await tester.pumpAndSettle();
    expect(taps, 0);
    expect(scale(tester), 1);
    await tester.tapAt(rect.center);
    expect(taps, 1);
  });

  testWidgets('长按与轻点互斥，语义保留两个动作且不重复子标题', (tester) async {
    var taps = 0, holds = 0;
    await tester.pumpWidget(press(tap: () => taps++, hold: () => holds++));
    final target = find.bySemanticsLabel('聆听溪流');
    expect(target, findsOneWidget);
    expect(find.bySemanticsLabel('溪流'), findsNothing);
    final data = tester.getSemantics(target).getSemanticsData();
    expect(data.hasAction(SemanticsAction.tap), isTrue);
    expect(data.hasAction(SemanticsAction.longPress), isTrue);
    await tester.longPress(target);
    await tester.pumpAndSettle();
    expect((holds, taps), (1, 0));
    await tester.tap(target);
    expect((holds, taps), (1, 1));
    await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });

  testWidgets('键盘支持回车、空格和 Shift 回车，禁用后不可重复触发', (tester) async {
    var taps = 0, holds = 0;
    await tester.pumpWidget(press(tap: () => taps++, hold: () => holds++));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect((taps, holds), (2, 1));
    await tester.pumpWidget(press());
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.tap(find.byType(IslandPress));
    await tester.longPress(find.byType(IslandPress));
    expect((taps, holds), (2, 1));
  });

  testWidgets('减少动态下按压不缩放，手势仍然生效', (tester) async {
    var taps = 0;
    await tester.pumpWidget(press(tap: () => taps++, reduce: true));
    final down = await tester.startGesture(
      tester.getCenter(find.byType(IslandPress)),
    );
    await tester.pump();
    expect(scale(tester), 1);
    await down.up();
    expect(taps, 1);
  });

  testWidgets('长按风景预览昼夜，轻点湖水切到全景，涟漪收束后不占用帧', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var previews = 0, taps = 0;
    var calm = false;
    Widget home({bool reduce = false}) => MaterialApp(
      home: Scaffold(
        body: MediaQuery(
          data: MediaQueryData(
            size: const Size(390, 844),
            disableAnimations: reduce,
          ),
          child: StatefulBuilder(
            builder: (context, setState) => IslandHome(
              period: IslandPeriod.morning,
              days: 2,
              track: '云海',
              playing: false,
              busy: false,
              dockInset: 100,
              calm: calm,
              preview: false,
              forest: false,
              onTime: () => previews++,
              onCalm: () => setState(() {
                calm = !calm;
                taps++;
              }),
              onPartner: () {},
              onSound: () {},
              onPlay: () {},
              onTool: (_) {},
            ),
          ),
        ),
      ),
    );
    const lake = Offset(195, 490);
    await tester.pumpWidget(home());
    await tester.longPressAt(lake);
    expect((previews, taps), (1, 0));
    await tester.tapAt(lake);
    await tester.pump();
    expect((previews, taps), (1, 1));
    expect(find.bySemanticsLabel('退出全景'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.binding.hasScheduledFrame, isTrue);
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
    await tester.pumpWidget(home(reduce: true));
    await tester.tapAt(lake);
    await tester.pump();
    await tester.pump();
    expect((previews, taps), (1, 2));
    expect(find.bySemanticsLabel('进入全景'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  group('声景和伴睡的按压控件', () {
    setUp(() => Get.testMode = true);
    tearDown(Get.reset);
    void compact(WidgetTester tester) {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    testWidgets('播放器的播放、暂停和收藏控件可点，操作后语义同步', (tester) async {
      compact(tester);
      final store = FakeKeyValueStore();
      final player = FakeSoundAudioPlayer();
      addTearDown(player.disposeForTest);
      final audio = Get.put(AppAudioCoordinator(player));
      final controller = Get.put(
        PlayerController(
          soundRepository: SoundRepositoryImpl(
            store,
            RemoteSoundApi(FakeHttpClient()),
          ),
          sleepRepository: SleepRepositoryImpl(store),
          audioPlayer: player,
          audioCoordinator: audio,
        ),
      );
      await controller.load('valley_rain');
      await tester.pumpWidget(const MaterialApp(home: PlayerPage()));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('开始播放'));
      await tester.pumpAndSettle();
      expect(player.isPlaying, isTrue);
      await tester.tap(find.bySemanticsLabel('暂停播放'));
      await tester.pumpAndSettle();
      expect(player.isPlaying, isFalse);
      await tester.tap(find.bySemanticsLabel('收藏'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('取消收藏'), findsOneWidget);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      controller.onClose();
    });

    testWidgets('伴睡选择声景后展示当前选择，短按不结束会话', (tester) async {
      compact(tester);
      final controller = Get.put(
        SleepSessionController(
          sleepRepository: SleepRepositoryImpl(FakeKeyValueStore()),
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => Center(
              child: TextButton(
                onPressed: () => showSleepStartSheet(context),
                child: const Text('开始'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('开始'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('轻点更换声景'));
      await tester.pumpAndSettle();
      expect(find.text('选择白噪音'), findsOneWidget);
      await tester.tap(find.byType(ListTile).first);
      await tester.pumpAndSettle();
      expect(find.text('开始睡眠'), findsOneWidget);
      controller.session.value = SleepSession(
        id: 'a',
        startedAt: DateTime.now(),
        soundId: 'forest_stream',
      );
      await tester.pumpWidget(
        const MaterialApp(key: ValueKey('active'), home: SleepSessionPage()),
      );
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('长按结束今晚放松')),
      );
      await tester.pump(const Duration(milliseconds: 530));
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      await gesture.up();
      await tester.pumpAndSettle();
      expect(controller.isMonitoring, isTrue);
      expect(find.text('长按结束'), findsOneWidget);
      final drag = await tester.startGesture(
        tester.getCenter(find.bySemanticsLabel('长按结束今晚放松')),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await drag.moveBy(const Offset(100, 0));
      await tester.pump(const Duration(milliseconds: 1500));
      await drag.up();
      await tester.pumpAndSettle();
      expect(controller.isMonitoring, isTrue);
      expect(find.text('长按结束'), findsOneWidget);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
    });
  });
}
