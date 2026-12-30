import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/core/storage/key_value_store.dart';
import 'package:healing_tabs/domain/models/sound_asset.dart';
import 'package:healing_tabs/features/breath/island_breath.dart';
import 'package:healing_tabs/features/focus/widgets/focus_start_sheet.dart';
import 'package:healing_tabs/features/island/amu_growth.dart';
import 'package:healing_tabs/features/island/island_time.dart';

import 'fake_sound_audio_player.dart';

class _Player extends FakeSoundAudioPlayer {
  bool failPause = false;
  bool failPrepare = false;
  Completer<void>? waitForPause;

  @override
  Future<void> pause() async {
    await waitForPause?.future;
    if (failPause) throw StateError('pause');
    await super.pause();
  }

  @override
  Future<void> prepare(SoundAsset asset) async {
    if (failPrepare) throw StateError('prepare');
    await super.prepare(asset);
  }
}

void main() {
  late _Player player;
  late AppAudioCoordinator audio;
  late BuildContext island;
  final receipts = <({int seconds, bool completed})>[];
  final muteStates = <bool>[];

  setUp(() {
    Get.testMode = true;
    player = _Player();
    audio = Get.put(AppAudioCoordinator(player));
    receipts.clear();
    muteStates.clear();
  });
  tearDown(() {
    Get.reset();
    player.disposeForTest();
  });

  Future<void> launch(
    WidgetTester t, {
    Future<void> Function()? detour,
    bool sheet = false,
    bool compact = false,
  }) async {
    t.view.physicalSize = compact ? const Size(320, 568) : const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: true,
            padding: const EdgeInsets.only(top: 47, bottom: 34),
            textScaler: TextScaler.linear(compact ? 1.6 : 1),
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

    Future<void> onEnd({
      required String sessionId,
      required int seconds,
      required bool completed,
    }) async => receipts.add((seconds: seconds, completed: completed));

    Future<void> breathe(bool muted) async {
      muteStates.add(muted);
      await detour?.call();
    }

    if (sheet) {
      unawaited(
        showFocusStartSheet(
          island,
          initialMinutes: 25,
          soundId: 'mountain_cloud_sea',
          onFocusEnd: onEnd,
          onBreathe: breathe,
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.text('开始专注'));
    } else {
      unawaited(
        openIslandFocus(
          island,
          target: const Duration(minutes: 25),
          soundId: 'mountain_cloud_sea',
          onFocusEnd: onEnd,
          onBreathe: breathe,
          stopwatch: t.binding.clock.stopwatch(),
        ),
      );
    }
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder finder) async {
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  testWidgets('专注计时器实际进入呼吸页面，结算后返回，露珠与时间分别记录', (t) async {
    final growth = AmuGrowth(FakeKeyValueStore());
    addTearDown(growth.dispose);
    await launch(
      t,
      detour: () => showIslandBreath(
        island,
        period: IslandPeriod.morning,
        growth: growth,
        fromFocus: true,
      ),
    );
    await t.pump(const Duration(minutes: 5));
    await tap(t, find.text('呼吸片刻'));
    expect(find.text('与阿沐一起呼吸'), findsOneWidget);
    await t.tap(find.text('开始呼吸'));
    await t.pump();
    await t.pump(const Duration(seconds: 4));
    expect(audio.isHomeScenePlaying('forest_stream'), isTrue);
    expect(find.text('屏息'), findsOneWidget);
    await t.pump(const Duration(seconds: 53));
    await t.pump();
    expect(find.text('呼吸完成'), findsOneWidget);
    expect(growth.breathRounds, 3);
    expect(growth.dew, 2);
    await tap(t, find.text('回到专注'));
    expect(find.text('20:00'), findsOneWidget);
    expect(audio.isPlayerSoundPlaying('mountain_cloud_sea'), isTrue);
    await t.pump(const Duration(minutes: 20));
    await t.pumpAndSettle();
    expect(receipts.single, (seconds: 1500, completed: true));
    expect(growth.recent.single.seconds, 57);
  });

  testWidgets('五分钟后插入三轮呼吸，原声景与余下二十分钟恢复，呼吸不计入专注', (t) async {
    final child = Completer<void>();
    await launch(t, detour: () => child.future);
    await t.pump(const Duration(minutes: 5));
    await tap(t, find.text('呼吸片刻'));
    expect(player.isPlaying, isFalse);
    expect(muteStates, [false]);
    await audio.playHomeScene('forest_stream', 'stream');
    await t.pump(const Duration(seconds: 57));
    expect(find.text('20:00'), findsOneWidget);
    expect(receipts, isEmpty);
    await audio.releaseOwner(AppAudioOwner.homeScene);
    child.complete();
    await t.pumpAndSettle();
    expect(audio.isPlayerSoundPlaying('mountain_cloud_sea'), isTrue);
    expect(find.text('20:00'), findsOneWidget);
    await t.pump(const Duration(minutes: 20));
    await t.pumpAndSettle();
    expect(receipts.single, (seconds: 1500, completed: true));
    expect(player.isPlaying, isFalse);
    expect(find.text('小岛'), findsOneWidget);
  });

  testWidgets('暂停时呼吸回来不自动响起，继续时取回原声景', (t) async {
    await launch(
      t,
      compact: true,
      detour: () async {
        await audio.playHomeScene('forest_stream', 'stream');
        await audio.releaseOwner(AppAudioOwner.homeScene);
      },
    );
    await t.pump(const Duration(seconds: 12));
    await tap(t, find.byTooltip('暂停专注'));
    await tap(t, find.text('呼吸片刻'));
    await t.pump(const Duration(minutes: 1));
    expect(find.text('已暂停'), findsOneWidget);
    expect(find.text('24:48'), findsOneWidget);
    expect(player.isPlaying, isFalse);
    await tap(t, find.byTooltip('继续专注'));
    expect(audio.isPlayerSoundPlaying('mountain_cloud_sea'), isTrue);
    await tap(t, find.text('结束专注'));
    expect(receipts.single, (seconds: 12, completed: false));
  });

  testWidgets('原专注静音，呼吸中开声后退到后台，不补时也不恢复出声', (t) async {
    final child = Completer<void>();
    await launch(t, detour: () => child.future);
    // Drain the command without counting the Material ink animation as focus.
    await t.tap(find.byTooltip('静音'));
    await t.pump();
    await t.pump();
    expect(find.byTooltip('打开声音'), findsOneWidget);
    await tap(t, find.text('呼吸片刻'));
    expect(muteStates, [true]);
    await audio.playHomeScene('forest_stream', 'stream');
    await t.pump(const Duration(seconds: 8));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await audio.releaseOwner(AppAudioOwner.homeScene);
    child.complete();
    await t.pump(const Duration(minutes: 2));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.text('25:00'), findsOneWidget);
    expect(find.text('专注中'), findsOneWidget);
    expect(player.isPlaying, isFalse);
    expect(find.byTooltip('打开声音'), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    await tap(t, find.text('结束专注'));
    expect(receipts.single, (seconds: 3, completed: false));
  });

  testWidgets('暂停尚未完成时重复进入和返回都不重入，未换曲时接着原位置播放', (t) async {
    await launch(t);
    await player.seek(const Duration(seconds: 18));
    player.waitForPause = Completer<void>();
    await t.tap(find.text('呼吸片刻'));
    await t.tap(find.text('呼吸片刻'));
    await t.binding.handlePopRoute();
    await t.pump(const Duration(seconds: 10));
    expect(muteStates, isEmpty);
    expect(find.text('25:00'), findsOneWidget);
    player.waitForPause!.complete();
    await t.pumpAndSettle();
    expect(muteStates, [false]);
    expect(player.isPlaying, isTrue);
    expect(await player.position, const Duration(seconds: 18));
    expect(receipts, isEmpty);
    await tap(t, find.text('结束专注'));
  });

  testWidgets('暂停失败不进入呼吸，重新开播失败可静音继续', (t) async {
    await launch(
      t,
      detour: () async {
        await audio.playHomeScene('forest_stream', 'stream');
        await audio.releaseOwner(AppAudioOwner.homeScene);
        player.failPrepare = true;
      },
    );
    player.failPause = true;
    await tap(t, find.text('呼吸片刻'));
    expect(muteStates, isEmpty);
    expect(find.text('声音暂时无法播放'), findsOneWidget);
    expect(player.isPlaying, isFalse);
    player.failPause = false;
    await tap(t, find.byTooltip('重试播放'));
    await tap(t, find.text('呼吸片刻'));
    expect(muteStates, [false]);
    expect(find.text('声音暂时无法播放'), findsOneWidget);
    await t.pump(const Duration(minutes: 3));
    expect(find.text('25:00'), findsOneWidget);
    await tap(t, find.text('静音继续'));
    expect(find.text('专注中'), findsOneWidget);
    await tap(t, find.text('结束专注'));
  });

  testWidgets('从设置进入，呼吸入口标签、触区和对比度合规，打开失败时恢复专注', (t) async {
    final semantics = t.ensureSemantics();
    try {
      await launch(
        t,
        sheet: true,
        detour: () async => throw StateError('route'),
      );
      await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(t, meetsGuideline(textContrastGuideline));
      await tap(t, find.text('呼吸片刻'));
      expect(muteStates, [false]);
      expect(find.text('呼吸练习暂时无法打开'), findsOneWidget);
      expect(find.text('专注中'), findsOneWidget);
      expect(audio.isPlayerSoundPlaying('mountain_cloud_sea'), isTrue);
      await tap(t, find.text('结束专注'));
      expect(receipts, hasLength(1));
    } finally {
      semantics.dispose();
    }
  });
}
