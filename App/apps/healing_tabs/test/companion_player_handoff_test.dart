import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:healing_tabs/app/routes/app_routes.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/core/http/http_client.dart';
import 'package:healing_tabs/core/storage/key_value_store.dart';
import 'package:healing_tabs/core/widgets/cached_cover_image.dart';
import 'package:healing_tabs/data/remote_sound_api.dart';
import 'package:healing_tabs/data/sleep_repository_impl.dart';
import 'package:healing_tabs/data/sound_repository_impl.dart';
import 'package:healing_tabs/domain/repositories/sleep_repository.dart';
import 'package:healing_tabs/domain/repositories/sound_repository.dart';
import 'package:healing_tabs/domain/services/sound_audio_player.dart';
import 'package:healing_tabs/features/navigation/app_navigation.dart';
import 'package:healing_tabs/features/player/pages/player_page.dart';
import 'package:healing_tabs/features/player/player_binding.dart';
import 'package:healing_tabs/features/player/player_controller.dart';
import 'package:healing_tabs/features/sleep_session/pages/sleep_session_page.dart';
import 'package:healing_tabs/features/sleep_session/sleep_session_controller.dart';
import 'package:healing_tabs/features/tabs/home/home_scene_catalog.dart';

import 'fake_sound_audio_player.dart';

void main() {
  late FakeSoundAudioPlayer engine;
  late AppAudioCoordinator audio;
  late SleepSessionController sleep;
  final lake = HomeSceneCatalog.scenes.firstWhere(
    (s) => s.id == 'lakeside_moon',
  );
  final forest = HomeSceneCatalog.scenes.firstWhere(
    (s) => s.id == 'forest_stream',
  );

  setUp(() {
    Get.testMode = true;
    final store = FakeKeyValueStore();
    final repo = Get.put<SleepRepository>(
      SleepRepositoryImpl(store),
      permanent: true,
    );
    Get.put<SoundRepository>(
      SoundRepositoryImpl(store, RemoteSoundApi(FakeHttpClient())),
      permanent: true,
    );
    engine = FakeSoundAudioPlayer();
    Get.put<SoundAudioPlayer>(engine, permanent: true);
    audio = Get.put(AppAudioCoordinator(engine), permanent: true);
    sleep = Get.put(
      SleepSessionController(sleepRepository: repo),
      permanent: true,
    );
  });

  tearDown(() {
    Get.reset();
    engine.disposeForTest();
  });

  Future<void> start(
    WidgetTester tester,
    HomeScene scene, {
    int? minutes = 30,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    sleep.setTimerMinutes(minutes);
    await sleep.start(soundId: scene.id);
    await tester.pumpWidget(
      GetMaterialApp(
        initialRoute: AppRoutes.sleepSession,
        getPages: [
          GetPage(name: AppRoutes.sleepSession, page: SleepSessionPage.new),
          GetPage(
            name: '${AppRoutes.player}/:soundId',
            page: PlayerPage.new,
            binding: PlayerBinding(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(audio.isPlayerSoundPlaying(scene.id), isTrue);
    expect(find.text(scene.title), findsOneWidget);
    expect(find.text(sleep.companionCountdownLabel), findsOneWidget);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> openCompanion(WidgetTester tester, HomeScene scene) async {
    await tap(tester, find.text(scene.title));
    expect(find.byType(PlayerPage), findsOneWidget);
    expect(Get.parameters['scenario'], 'companion');
    expect(Get.parameters['soundId'], scene.id);
    expect(find.text(scene.title), findsOneWidget);
    expect(
      Get.find<PlayerController>().coverImageAsset.value,
      scene.backgroundAsset,
    );
    expect(
      find.descendant(
        of: find.byType(PlayerPage),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is CachedCoverImage &&
              widget.asset == scene.backgroundAsset,
        ),
      ),
      findsOneWidget,
    );
    expect(find.text('伴睡定时'), findsOneWidget);
    expect(find.text(sleep.companionCountdownLabel), findsOneWidget);
    expect(find.textContaining('25 分钟会话'), findsNothing);
  }

  void closeControllers() {
    if (Get.isRegistered<PlayerController>()) {
      Get.find<PlayerController>().onClose();
    }
    sleep.onClose();
  }

  testWidgets('伴睡播放器沿用湖畔月夜的封面、曲名和播放位置，修改为 5 分钟后回到同一个伴睡会话', (tester) async {
    try {
      await start(tester, lake);
      final version = audio.sourceVersion;
      final started = sleep.timerWindowStart.value;
      final session = sleep.session.value!.id;
      const position = Duration(seconds: 24);
      await engine.seek(position);
      await openCompanion(tester, lake);
      expect(sleep.timerWindowStart.value, started);
      expect(sleep.timerMinutes.value, 30);
      sleep.companionRemainingSeconds.value = 743;
      await tester.pump();
      await tester.pump();
      expect(find.text('还剩 12:23'), findsOneWidget);

      await tap(tester, find.byTooltip('播放设置'));
      expect(find.text('定时器'), findsOneWidget);
      expect(find.text('智能停止'), findsOneWidget);
      await tap(tester, find.text('5 分钟'));
      expect(sleep.timerMinutes.value, 5);
      expect(sleep.companionRemainingSeconds.value, inInclusiveRange(290, 300));
      expect(find.text(sleep.companionCountdownLabel), findsOneWidget);
      await tap(tester, find.byTooltip('关闭播放器'));
      expect(find.byType(SleepSessionPage), findsOneWidget);
      expect(find.text(lake.title), findsOneWidget);
      expect(find.text(sleep.companionCountdownLabel), findsOneWidget);
      expect(sleep.session.value!.id, session);
      expect(audio.sourceVersion, version);
      expect(audio.isPlayerSoundPlaying(lake.id), isTrue);
      expect(await engine.position, position);
    } finally {
      closeControllers();
    }
  });

  testWidgets('已暂停的森林溪流保留智能停止与暂停状态，进入播放器不会意外唤醒', (tester) async {
    try {
      await start(tester, forest, minutes: null);
      await audio.pause();
      await tester.pumpAndSettle();
      final version = audio.sourceVersion;
      await openCompanion(tester, forest);
      expect(find.text('智能停止'), findsOneWidget);
      expect(audio.sourceVersion, version);
      expect(engine.isPlaying, isFalse);
      expect(sleep.timerMinutes.value, isNull);
    } finally {
      closeControllers();
    }
  });

  testWidgets('伴睡会话进行中，常规播放器仍使用独立的 25 分钟设置', (tester) async {
    try {
      await start(tester, lake, minutes: 45);
      openPlayer(
        forest.id,
        coverImageAsset: forest.backgroundAsset,
        displayTitle: forest.title,
      );
      await tester.pumpAndSettle();
      expect(find.byType(PlayerPage), findsOneWidget);
      expect(find.text('伴睡定时'), findsNothing);
      expect(find.textContaining('25 分钟会话'), findsOneWidget);
      await tap(tester, find.byTooltip('播放设置'));
      expect(find.text('定时时长（循环白噪音会话）'), findsOneWidget);
      await tap(tester, find.text('15 分钟'));
      expect(Get.find<PlayerController>().countdownMinutes.value, 15);
      expect(sleep.timerMinutes.value, 45);
      expect(audio.isPlayerSoundPlaying(lake.id), isTrue);
    } finally {
      closeControllers();
    }
  });
}
