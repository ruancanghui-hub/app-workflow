import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/domain/models/sound_asset.dart';
import 'package:healing_tabs/features/focus/widgets/focus_start_sheet.dart';

import 'fake_sound_audio_player.dart';

class _Player extends FakeSoundAudioPlayer {
  bool unavailable = false;
  Completer<void>? preparing;

  @override
  Future<void> prepare(SoundAsset asset) async {
    await preparing?.future;
    if (unavailable) throw StateError('unavailable');
    await super.prepare(asset);
  }
}

void main() {
  late _Player player;
  late AppAudioCoordinator audio;
  late BuildContext island;
  final results = <({String id, int seconds, bool completed, bool visible})>[];

  setUp(() {
    Get.testMode = true;
    player = _Player();
    audio = Get.put(AppAudioCoordinator(player));
    results.clear();
  });

  tearDown(() {
    Get.reset();
    player.disposeForTest();
  });

  Future<void> onEnd({
    required String sessionId,
    required int seconds,
    required bool completed,
  }) async {
    results.add((
      id: sessionId,
      seconds: seconds,
      completed: completed,
      visible: ModalRoute.of(island)?.isCurrent == true,
    ));
  }

  Future<void> launch(
    WidgetTester tester, {
    int seconds = 10,
    bool sheet = false,
    bool compact = false,
  }) async {
    tester.view.physicalSize = compact
        ? const Size(320, 568)
        : const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(compact ? 1.6 : 1),
            disableAnimations: true,
            padding: const EdgeInsets.only(top: 47, bottom: 34),
          ),
          child: child!,
        ),
        home: Builder(
          builder: (context) {
            island = context;
            return const Scaffold(body: Text('小岛'));
          },
        ),
      ),
    );
    if (sheet) {
      unawaited(
        showFocusStartSheet(
          island,
          soundId: 'mountain_cloud_sea',
          initialMinutes: 25,
          onFocusEnd: onEnd,
        ),
      );
    } else {
      unawaited(
        openIslandFocus(
          island,
          soundId: 'mountain_cloud_sea',
          target: Duration(seconds: seconds),
          onFocusEnd: onEnd,
          stopwatch: tester.binding.clock.stopwatch(),
        ),
      );
    }
    await tester.pumpAndSettle();
  }

  testWidgets('从小岛设置页按原声景启动，提前结束不触发自然迎接', (tester) async {
    await launch(tester, sheet: true);
    expect(find.text('专注时长：25 分钟'), findsOneWidget);
    await tester.tap(find.text('开始专注'));
    await tester.pumpAndSettle();
    expect(find.text('25:00'), findsOneWidget);
    expect(player.lastPrepared?.id, 'mountain_cloud_sea');
    expect(audio.nowPlayingSubtitle.value, '心流专注');
    await tester.tap(find.text('结束专注'));
    await tester.pumpAndSettle();
    expect(player.isPlaying, isFalse);
    expect(results.single.completed, isFalse);
    expect(results.single.visible, isTrue);
  });

  testWidgets('设置时长的四项预设可达，关闭设置不产生会话', (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await launch(tester, sheet: true);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      for (final minutes in [15, 25, 45, 60]) {
        await tester.tap(find.text('$minutes 分'));
        await tester.pumpAndSettle();
        expect(find.text('专注时长：$minutes 分钟'), findsOneWidget);
      }
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(results, isEmpty);
      expect(player.lastPrepared, isNull);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('准备期间结束会话，迟到的开播不会漏出音频或产生完成奖励', (tester) async {
    player.preparing = Completer<void>();
    await launch(tester);
    await tester.tap(find.text('结束专注'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    player.preparing!.complete();
    await tester.pumpAndSettle();
    expect(find.text('小岛'), findsOneWidget);
    expect(results.single.completed, isFalse);
    expect(results.single.seconds, 0);
    expect(player.isPlaying, isFalse);
  });

  testWidgets('停止计入暂停的时间，路由退场后只回传一次真实完成', (tester) async {
    await launch(tester);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('00:07'), findsOneWidget);
    await tester.tap(find.byTooltip('暂停专注'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 5));
    expect(find.text('00:07'), findsOneWidget);
    expect(results, isEmpty);
    await tester.tap(find.byTooltip('继续专注'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(find.text('小岛'), findsOneWidget);
    expect(results.single.seconds, 10);
    expect(results.single.completed, isTrue);
    expect(results.single.visible, isTrue);
    expect(results.single.id, isNotEmpty);
    await tester.pump(const Duration(seconds: 15));
    expect(results, hasLength(1));
    expect(player.isPlaying, isFalse);
  });

  testWidgets('提前结束保留整秒，外部暂停和切走音轨时不误计或停掉新声景', (tester) async {
    await launch(tester, seconds: 1500);
    await tester.pump(const Duration(minutes: 5, seconds: 2));
    await audio.pause();
    await tester.pumpAndSettle();
    expect(find.text('已暂停'), findsOneWidget);
    await tester.pump(const Duration(seconds: 15));
    await audio.playHomeScene('forest_stream', 'stream');
    await tester.pumpAndSettle();
    await tester.pump(const Duration(minutes: 25));
    expect(results, isEmpty);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(results.single.seconds, 302);
    expect(results.single.completed, isFalse);
    expect(audio.isHomeScenePlaying('forest_stream'), isTrue);
    expect(player.isPlaying, isTrue);
  });

  testWidgets('未准备好不计时，失败可重试或改为静音，回到前台再继续', (tester) async {
    player.preparing = Completer<void>();
    player.unavailable = true;
    await launch(tester, compact: true);
    expect(find.text('请稍候'), findsOneWidget);
    await tester.pump(const Duration(minutes: 5));
    player.preparing!.complete();
    await tester.pumpAndSettle();
    expect(find.text('声音暂时无法播放'), findsOneWidget);
    expect(find.text('00:10'), findsOneWidget);
    await tester.tap(find.text('静音继续'));
    await tester.pumpAndSettle();
    expect(find.text('专注中'), findsOneWidget);
    expect(player.isPlaying, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(minutes: 3));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('已暂停'), findsOneWidget);
    expect(results, isEmpty);
    await tester.tap(find.byTooltip('继续专注'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(results.single.completed, isTrue);
  });

  testWidgets('声音失败重试后可在后台完成，回到前台只触发一次', (tester) async {
    player.unavailable = true;
    await launch(tester);
    player.unavailable = false;
    await tester.tap(find.byTooltip('重试播放'));
    await tester.pumpAndSettle();
    expect(player.isPlaying, isTrue);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 25));
    expect(player.isPlaying, isFalse);
    expect(results, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(results.single.completed, isTrue);
    expect(results.single.seconds, 10);
  });

  testWidgets('专注页触区、标签与对比度', (tester) async {
    final semantics = tester.ensureSemantics();
    try {
      await launch(tester);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await tester.tap(find.text('结束专注'));
      await tester.pumpAndSettle();
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('到时不顶掉前景弹层，弹层关闭后才返回岛上', (tester) async {
    await launch(tester);
    unawaited(
      showDialog<void>(
        context: tester.element(find.text('专注中')),
        builder: (context) => AlertDialog(
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('关闭提示'),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 15));
    await tester.pumpAndSettle();
    expect(results, isEmpty);
    expect(find.text('关闭提示'), findsOneWidget);
    await tester.tap(find.text('关闭提示'));
    await tester.pumpAndSettle();
    expect(results.single.completed, isTrue);
    expect(results.single.seconds, 10);
  });
}
