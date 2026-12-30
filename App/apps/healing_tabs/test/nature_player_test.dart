import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/core/compliance/local_data_wiper.dart';
import 'package:healing_tabs/core/storage/key_value_store.dart';
import 'package:healing_tabs/data/sleep_repository_impl.dart';
import 'package:healing_tabs/domain/repositories/sleep_repository.dart';
import 'package:healing_tabs/domain/services/sound_audio_player.dart';
import 'package:healing_tabs/features/island/island_dock.dart';
import 'package:healing_tabs/features/island/island_landscape.dart';
import 'package:healing_tabs/features/island/island_shell.dart';
import 'package:healing_tabs/features/island/island_time.dart';
import 'package:healing_tabs/features/island/nature_player.dart';
import 'package:healing_tabs/features/island/nature_score.dart';
import 'package:healing_tabs/features/island/nature_weather.dart';
import 'package:healing_tabs/features/root_shell/root_shell_controller.dart';

import 'fake_sound_audio_player.dart';

class _Audio extends FakeSoundAudioPlayer implements NatureMixer {
  NatureLevels? levels;
  int starts = 0;
  @override
  Future<void> setNatureLevels({
    required double wind,
    required double rain,
    required double stream,
  }) async {
    levels = (wind: wind, rain: rain, stream: stream);
  }

  String? asset;
  bool unavailable = false;
  @override
  Future<void> prepareAsset(String assetPath) async {
    if (unavailable) throw StateError('unavailable');
    starts++;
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

  Future<void> enter(WidgetTester t) async {
    await hit(t, dock('声音'));
    await hit(t, find.text('自然声景'));
    expect(find.byType(NaturePlayer), findsOneWidget);
  }

  test('昼夜增益跨分钟、午夜连续，声部关闭后不被新时段打开', () {
    const mix = NatureScore(87, 0, 100);
    for (var i = 0; i < 1440; i++) {
      final a = mix.at(i);
      final b = mix.at((i + 1) % 1440);
      expect(a.wind, closeTo(b.wind, .002));
      expect(a.stream, closeTo(b.stream, .002));
      expect(a.rain, 0);
    }
    expect(mix.at(1365).wind, lessThan(mix.at(436).wind));
    expect(mix.encode(), '87,0,100');
  });
  test('损坏的混音设置安全回落到松间听雨', () {
    for (final record in [
      null,
      'x',
      '0,0,0',
      '1,2,3,4',
      '-4,1,3',
      '0,101,5',
      '1,2,x',
    ]) {
      expect(NatureScore.decode(record).encode(), '34,76,18');
    }
  });

  testWidgets('进入声景、切声部、调节和收起不重启音轨，回首页可控，普通声景接管', (t) async {
    await start(t);
    await enter(t);
    expect(player.asset, NatureMixer.asset);
    expect(player.isPlaying, isTrue);
    expect(player.levels, NatureScore.presets[1].at(436));
    await hit(t, find.byTooltip('下一组自然声景'));
    expect(player.levels, NatureScore.presets[2].at(436));
    expect(find.text('溪水入湖'), findsOneWidget);
    await hit(t, find.byTooltip('上一组自然声景'));
    await hit(t, find.byTooltip('上一组自然声景'));
    expect(find.text('风过松梢'), findsOneWidget);
    await hit(t, find.bySemanticsLabel('开启细雨'));
    expect(player.levels!.rain, .60);
    await hit(t, find.bySemanticsLabel('静音细雨'));
    expect(player.levels!.rain, 0);
    await t.drag(find.byType(Slider).first, const Offset(-64, 0));
    await t.pumpAndSettle();
    expect(player.levels!.wind, lessThan(.72));
    final saved = await store.getString(NatureScore.key);
    expect(saved, NatureScore.decode(saved).encode());
    expect(saved, isNot('72,0,24'));
    await hit(t, find.byTooltip('收起自然声景'));
    expect(player.isPlaying, isTrue);
    await hit(t, find.bySemanticsLabel('暂停声景'));
    expect(player.isPlaying, isFalse);
    expect(t.widget<NatureWeather>(find.byType(NatureWeather)).mix, isNull);
    await hit(t, find.bySemanticsLabel('播放声景'));
    expect(player.starts, 1);
    expect(player.isPlaying, isTrue);
    await hit(t, dock('声音'));
    await hit(t, find.text('森林溪流'));
    expect(player.asset, 'assets/sounds/森林溪流.mp3');
    await hit(t, dock('小岛'));
    expect(t.widget<NatureWeather>(find.byType(NatureWeather)).mix, isNull);
    await t.pumpWidget(const SizedBox());
    await start(t);
    await enter(t);
    expect(
      t.widget<NaturePlayer>(find.byType(NaturePlayer)).score.encode(),
      saved,
    );
    await LocalDataWiper.wipeAll(store);
    expect(await store.getString(NatureScore.key), isNull);
  });

  testWidgets('预览夜色时音量与天气同步变化，取消恢复，确认后保留且不换源', (t) async {
    await start(t);
    await enter(t);
    final first = player.levels;
    await hit(t, find.textContaining('07:16'));
    await hit(t, preset(3));
    expect(player.levels, NatureScore.presets[1].at(IslandPeriod.night.anchor));
    expect(
      t.widget<NatureWeather>(find.byType(NatureWeather)).mix,
      player.levels,
    );
    await t.tapAt(const Offset(20, 210));
    await t.pumpAndSettle();
    expect(player.levels, first);
    await hit(t, find.textContaining('07:16'));
    await hit(t, preset(2));
    await hit(t, find.text('留在此刻'));
    expect(find.textContaining('18:12'), findsOneWidget);
    expect(player.levels, NatureScore.presets[1].at(1092));
    expect(player.starts, 1);
    await hit(t, find.byTooltip('仅看自然声景'));
    expect(find.byType(Slider).hitTestable(), findsNothing);
    await hit(t, find.byTooltip('显示声景控制'));
    expect(find.byType(Slider).hitTestable(), findsNWidgets(3));
    await hit(t, find.bySemanticsLabel('暂停自然声景'));
    expect(player.isPlaying, isFalse);
  });

  testWidgets('最后一轨静音后自动暂停，播放恢复之前的声音', (t) async {
    await start(t);
    await enter(t);
    for (final voice in NatureVoice.values) {
      await hit(t, find.bySemanticsLabel('静音${voice.label}'));
    }
    expect(player.isPlaying, isFalse);
    expect(find.text('一池静水'), findsOneWidget);
    await hit(t, find.bySemanticsLabel('播放自然声景'));
    expect(player.isPlaying, isTrue);
    expect(player.levels!.stream, .18);
    expect(player.starts, 1);
  });

  testWidgets('加载失败可重试，不会误报播放', (t) async {
    await start(t);
    player.unavailable = true;
    await enter(t);
    expect(find.textContaining('轻点重试'), findsOneWidget);
    expect(player.isPlaying, isFalse);
    player.unavailable = false;
    await hit(t, find.bySemanticsLabel('播放自然声景'));
    expect(player.isPlaying, isTrue);
  });

  testWidgets('声景触区、语义、对比度、安全区、减少动态', (t) async {
    final semantics = t.ensureSemantics();
    try {
      await start(t);
      await enter(t);
      await t.pumpAndSettle();
      expect(t.binding.transientCallbackCount, 0);
      expect(
        t.getTopLeft(find.byTooltip('收起自然声景')).dy,
        greaterThanOrEqualTo(47),
      );
      expect(
        t.getBottomLeft(find.bySemanticsLabel('暂停自然声景')).dy,
        lessThanOrEqualTo(810),
      );
      await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(t, meetsGuideline(textContrastGuideline));
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('紧凑屏幕和大字模式控制仍可用', (t) async {
    await start(t, size: const Size(320, 568), scale: 1.6);
    await enter(t);
    expect(t.takeException(), isNull);
    expect(find.byType(Slider).hitTestable(), findsNWidgets(3));
    expect(find.bySemanticsLabel('暂停自然声景').hitTestable(), findsOneWidget);
    await hit(t, find.byTooltip('下一组自然声景'));
    expect(t.takeException(), isNull);
    expect(player.levels, NatureScore.presets[2].at(436));
  });
  testWidgets('全屏天气暂停后停止，系统关闭动画时没有常驻回调', (t) async {
    Future<void> scene(
      bool visible,
      bool playing, {
      bool reduce = false,
    }) async {
      await t.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: NatureWeather(
            visible: visible,
            minute: 436,
            mix: playing ? NatureScore.presets[1].at(436) : null,
          ),
        ),
      );
      await t.pump(const Duration(milliseconds: 100));
    }

    await scene(true, true);
    expect(t.binding.transientCallbackCount, 1);
    await scene(false, true);
    expect(t.binding.transientCallbackCount, 0);
    await scene(true, true, reduce: true);
    expect(t.binding.transientCallbackCount, 0);
    await scene(true, true);
    await scene(true, false);
    await t.pumpAndSettle();
    expect(t.binding.transientCallbackCount, 0);
  });

  testWidgets('昼夜过渡按帧重绘，不逐帧重新装配两张全屏照片', (t) async {
    Future<void> scene(int time) => t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: IslandLandscape(
            minutes: time,
            scrubbing: false,
            forest: false,
            visible: true,
          ),
        ),
      ),
    );
    await scene(436);
    final context = t.element(find.byType(IslandLandscape));
    await t.runAsync(() async {
      for (final name in ['day', 'night']) {
        await precacheImage(
          AssetImage('assets/images/island/$name.png'),
          context,
        );
      }
    });
    await scene(1365);
    await t.pump();
    await t.pump(const Duration(milliseconds: 150));
    final images = t.widgetList<Image>(find.byType(Image)).toList();
    expect(images, hasLength(2));
    final initial = images[1].opacity!.value;
    await t.pump(const Duration(milliseconds: 700));
    expect(t.widget<Image>(find.byType(Image).first), same(images.first));
    expect(t.widget<Image>(find.byType(Image).last), same(images.last));
    expect(images[1].opacity!.value, greaterThan(initial));
    await t.pump(const Duration(milliseconds: 350));
    expect(find.byType(Image), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('声音页自然声景入口满足系统触区、对比度和语义规范', (t) async {
    final semantics = t.ensureSemantics();
    try {
      await start(t);
      await hit(t, dock('声音'));
      await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(t, meetsGuideline(androidTapTargetGuideline));
      await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(t, meetsGuideline(textContrastGuideline));
    } finally {
      semantics.dispose();
    }
  });
}
