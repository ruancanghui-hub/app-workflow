import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/domain/services/sound_audio_player.dart';
import 'package:healing_tabs/features/focus/widgets/focus_start_sheet.dart';
import 'package:healing_tabs/features/island/nature_score.dart';

import 'fake_sound_audio_player.dart';

class _Player extends FakeSoundAudioPlayer {
  final loads = <String>[];
  int plays = 0;

  @override
  Future<void> prepareAsset(String assetPath) async {
    loads.add(assetPath);
    await super.prepareAsset(assetPath);
  }

  @override
  Future<void> play() async {
    plays++;
    await super.play();
  }
}

void main() {
  late _Player player;
  late AppAudioCoordinator audio;
  late BuildContext island;
  final results = <int>[];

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

  Future<void> launch(
    WidgetTester t, {
    bool sheet = false,
    bool legacy = false,
    Future<void> Function(bool)? breathe,
  }) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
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
    Future<void> onEnd({
      required String sessionId,
      required int seconds,
      required bool completed,
    }) async => results.add(seconds);
    unawaited(
      sheet
          ? showFocusStartSheet(
              island,
              soundId: NatureScore.id,
              onFocusEnd: legacy ? null : onEnd,
            )
          : openIslandFocus(
              island,
              soundId: NatureScore.id,
              target: const Duration(minutes: 25),
              onFocusEnd: onEnd,
              onBreathe: breathe,
              stopwatch: t.binding.clock.stopwatch(),
            ),
    );
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> mix() => audio.playHomeScene(NatureScore.id, NatureMixer.asset);

  testWidgets('专注设置及计时沿用岛上混音，暂停和恢复保持播放位置，结束只释放一次', (t) async {
    await mix();
    await player.seek(const Duration(seconds: 23));
    final version = audio.sourceVersion;
    await launch(t, sheet: true);
    expect(find.text('自然声景'), findsOneWidget);
    final handle = t.ensureSemantics();
    try {
      await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(t, meetsGuideline(textContrastGuideline));
    } finally {
      handle.dispose();
    }
    await tap(t, find.text('开始专注'));
    expect(find.text('自然声景'), findsOneWidget);
    expect(find.text('专注中'), findsOneWidget);
    expect(player.plays, 1);
    await tap(t, find.byTooltip('暂停专注'));
    expect(player.isPlaying, isFalse);
    await tap(t, find.byTooltip('继续专注'));
    expect(player.isPlaying, isTrue);
    expect(audio.sourceVersion, version);
    expect(await audio.position, const Duration(seconds: 23));
    expect(player.loads, [NatureMixer.asset]);
    await tap(t, find.text('结束专注'));
    expect(audio.activeOwner.value, AppAudioOwner.none);
    expect(player.isPlaying, isFalse);
    expect(results, hasLength(1));
  });

  testWidgets('混音可在设置内换成原有声景', (t) async {
    await mix();
    await launch(t, sheet: true);
    await tap(t, find.text('自然声景'));
    await tap(t, find.text('森林溪流'));
    await tap(t, find.text('开始专注'));
    expect(audio.isPlayerSoundPlaying('forest_stream'), isTrue);
    expect(find.text('森林溪流'), findsOneWidget);
    await tap(t, find.text('结束专注'));
    expect(player.isPlaying, isFalse);
  });

  testWidgets('普通入口不展示岛内混音', (t) async {
    await launch(t, sheet: true, legacy: true);
    expect(find.text('森林溪流'), findsOneWidget);
    await tap(t, find.text('森林溪流'));
    expect(find.text('自然声景'), findsNothing);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(player.loads, isEmpty);
  });

  testWidgets('临时呼吸释放声源再续播混音，暂停期间不额外计时', (t) async {
    await mix();
    await launch(
      t,
      breathe: (muted) async {
        expect(muted, isFalse);
        expect(player.isPlaying, isFalse);
        await audio.playHomeScene('forest_stream', 'stream');
        await audio.releaseOwner(AppAudioOwner.homeScene);
      },
    );
    await t.pump(const Duration(minutes: 5));
    await tap(t, find.text('呼吸片刻'));
    expect(find.text('20:00'), findsOneWidget);
    expect(audio.isHomeScenePlaying(NatureScore.id), isTrue);
    expect(player.loads, [NatureMixer.asset, 'stream', NatureMixer.asset]);
    await t.pump(const Duration(minutes: 20));
    await t.pumpAndSettle();
    expect(results, [1500]);
    expect(audio.activeOwner.value, AppAudioOwner.none);
  });

  testWidgets('同 ID 的新混音不被旧专注结束打断', (t) async {
    await launch(t);
    await t.pump(const Duration(seconds: 10));
    await mix();
    await t.pumpAndSettle();
    expect(find.text('已暂停'), findsOneWidget);
    final version = audio.sourceVersion;
    await tap(t, find.text('结束专注'));
    expect(audio.isHomeScenePlaying(NatureScore.id), isTrue);
    expect(audio.sourceVersion, version);
    expect(results, [10]);
  });

  testWidgets('呼吸期间另选声景，返回不抢播，退出不停止新声景', (t) async {
    await mix();
    await launch(t, breathe: (_) => audio.playHomeScene('wind', 'wind'));
    await tap(t, find.text('呼吸片刻'));
    expect(find.text('已暂停'), findsOneWidget);
    expect(audio.isHomeScenePlaying('wind'), isTrue);
    await tap(t, find.text('结束专注'));
    expect(audio.isHomeScenePlaying('wind'), isTrue);
  });

  testWidgets('呼吸在后台返回，回到前台时也不会覆盖新声景', (t) async {
    await mix();
    await launch(
      t,
      breathe: (_) async {
        t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      },
    );
    await tap(t, find.text('呼吸片刻'));
    await audio.playHomeScene('rain', 'rain');
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.text('已暂停'), findsOneWidget);
    expect(audio.isHomeScenePlaying('rain'), isTrue);
    await tap(t, find.text('结束专注'));
    expect(audio.isHomeScenePlaying('rain'), isTrue);
  });
}
