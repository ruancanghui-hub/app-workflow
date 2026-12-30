import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/core/audio/healing_audio_handler.dart';
import 'package:healing_tabs/core/compliance/local_data_wiper.dart';
import 'package:healing_tabs/core/storage/key_value_store.dart';
import 'package:healing_tabs/data/sleep_repository_impl.dart';
import 'package:healing_tabs/data/sound_shelf.dart';
import 'package:healing_tabs/domain/repositories/sleep_repository.dart';
import 'package:healing_tabs/domain/services/sound_audio_player.dart';
import 'package:healing_tabs/features/island/island_catalog.dart';
import 'package:healing_tabs/features/island/island_dock.dart';
import 'package:healing_tabs/features/island/island_library.dart';
import 'package:healing_tabs/features/island/island_shell.dart';
import 'package:healing_tabs/features/island/island_sounds.dart';
import 'package:healing_tabs/features/island/nature_player.dart';
import 'package:healing_tabs/features/island/nature_score.dart';
import 'package:healing_tabs/features/root_shell/root_shell_controller.dart';

import 'fake_sound_audio_player.dart';

class _Store extends FakeKeyValueStore {
  bool fail = false;
  @override
  Future<void> setString(String key, String value) async {
    if (fail && key == 'sound_favorites_v1') throw StateError('write failed');
    await super.setString(key, value);
  }
}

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
  late _Store store;
  setUp(() {
    Get.testMode = true;
    store = _Store();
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

  Future<void> enter(WidgetTester t) async {
    await hit(t, dock('声音'));
    await hit(t, find.text('自然声景'));
    expect(find.byType(NaturePlayer), findsOneWidget);
  }

  Finder sem(String title) => find.bySemanticsLabel(title);
  Finder entry(String id) => find.byKey(ValueKey('row-$id'));

  Future<void> check(WidgetTester t) async {
    await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(t, meetsGuideline(textContrastGuideline));
    expect(t.takeException(), isNull);
  }

  test('离线声音库包含全部免费随包原声及专辑，不暴露付费或远程资源', () {
    final library = IslandCatalog.byId;
    expect(library.length, 139);
    expect(
      library.keys,
      containsAll([
        'pine_forest',
        'valley_rain',
        'yunyao_dawn',
        'moodist_nature_river',
      ]),
    );
    expect(library.containsKey('white_noise'), isFalse);
    expect(library.containsKey('ocean_waves'), isFalse);
    for (final entry in library.values) {
      expect(entry.soundAsset, startsWith('assets/sounds/'));
      expect(IslandCatalog.assets[entry.id]!.isFree, isTrue);
    }
  });

  test('并发收藏不丢失旧版 ID，最近最多二十条且去重，清除本机数据同步删除', () async {
    await store.setString(
      'sound_favorites_v1',
      '["remote-legacy","pine_forest"]',
    );
    final db = SoundShelf(store);
    final shelf = IslandShelf(db);
    await shelf.load();
    expect(shelf.favorites.single.id, 'pine_forest');
    await Future.wait([
      shelf.collect(IslandCatalog.albums.first),
      shelf.toggle(IslandCatalog.byId['forest_stream']!),
    ]);
    expect(await db.favorites(), hasLength(7));
    expect(await db.favorites(), contains('remote-legacy'));
    await Future.wait(IslandCatalog.byId.keys.take(24).map(db.remember));
    await db.remember('yunyao_dawn');
    final log = await db.recent();
    expect(log, hasLength(20));
    expect(log.first, 'yunyao_dawn');
    await LocalDataWiper.wipeAll(store);
    expect(await db.recent(), isEmpty);
    expect(await db.favorites(), isEmpty);
    shelf.dispose();
  });

  testWidgets('声音页首次打开才加载，切出后停帧复用，收到内存警告仍能还原所选声辑', (t) async {
    await start(t);
    final page = find.byType(IslandSounds, skipOffstage: false);
    expect(page, findsNothing);
    await hit(t, dock('声音'));
    await hit(t, sem('下一辑'));
    final first = t.state(page);
    await hit(t, dock('小岛'));
    expect(find.byType(IslandSounds), findsNothing);
    expect(TickerMode.valuesOf(t.element(page)).enabled, isFalse);
    await hit(t, dock('声音'));
    expect(t.state(page), same(first));
    expect(find.text('独处'), findsOneWidget);
    t.binding.handleMemoryPressure();
    await t.pump();
    expect(t.state(page), same(first));
    await hit(t, dock('小岛'));
    t.binding.handleMemoryPressure();
    await t.pump();
    expect(page, findsNothing);
    await hit(t, dock('声音'));
    expect(find.text('独处'), findsOneWidget);
    expect(player.starts, 0);
  });

  testWidgets('声音封面可滑动或点分类切换，不抢播，返回后继续听同一首', (t) async {
    await start(t, reduce: false);
    await hit(t, dock('声音'));
    await t.fling(find.byType(PageView), const Offset(-255, 0), 680);
    await t.pumpAndSettle();
    expect(find.text('独处'), findsOneWidget);
    expect(player.isPlaying, isFalse);
    await hit(t, find.text('雨窗书页'));
    expect(player.asset, 'assets/sounds/yunyao_pages.m4a');
    expect(Get.find<AppAudioCoordinator>().nowPlayingTitle.value, '雨窗书页');
    await hit(t, find.text('助眠'));
    expect(find.text('帐篷夜雨'), findsOneWidget);
    expect(player.starts, 1);
    await hit(t, dock('小岛'));
    expect(find.text('雨窗书页'), findsOneWidget);
    await hit(t, dock('声音'));
    expect(find.text('帐篷夜雨'), findsOneWidget);
    await hit(t, sem('上一辑'));
    await t.pumpAndSettle();
    expect(find.text('留白'), findsOneWidget);
    await hit(t, sem('下一辑'));
    await t.pumpAndSettle();
    expect(find.text('晚安'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('整辑收藏后独立取消，跨足迹和重启可检索，最近只记成功播放', (t) async {
    await start(t);
    await hit(t, dock('声音'));
    await hit(t, find.text('寻野'));
    await hit(t, sem('收藏整辑'));
    expect(find.text('已收藏整辑'), findsOneWidget);
    await hit(t, sem('取消收藏林间初醒').hitTestable());
    expect(await SoundShelf(store).favorites(), hasLength(3));
    await hit(t, entry('yunyao_moss'));
    expect(player.asset, 'assets/sounds/yunyao_moss.m4a');
    await hit(t, entry('yunyao_moss'));
    expect(player.isPlaying, isFalse);
    await hit(t, entry('yunyao_moss'));
    expect(player.starts, 1);
    await hit(t, sem('关闭声音库'));
    await t.pumpWidget(const SizedBox());
    await start(t);
    await hit(t, dock('足迹'));
    expect(find.text('最近听过 · 苔径听泉'), findsOneWidget);
    await hit(t, find.text('声音库与收藏'));
    await hit(t, find.text('收藏'));
    expect(entry('yunyao_dawn'), findsNothing);
    expect(entry('yunyao_moss'), findsOneWidget);
    await hit(t, find.text('最近'));
    expect(entry('yunyao_cape'), findsNothing);
    expect(entry('yunyao_moss'), findsOneWidget);
    await hit(t, find.text('全部'));
    await t.enterText(find.byType(TextField), '晚安');
    await t.pumpAndSettle();
    expect(entry('yunyao_tent'), findsOneWidget);
    expect(entry('yunyao_moss'), findsNothing);
    await t.enterText(find.byType(TextField), '雨打树叶');
    await t.pumpAndSettle();
    await hit(t, entry('moodist_rain_rain-on-leaves'));
    expect(player.asset, 'assets/sounds/moodist_rain_rain-on-leaves.mp3');
    await hit(t, sem('关闭声音库'));
    await hit(t, dock('小岛'));
    expect(find.text('雨打树叶'), findsOneWidget);
    await hit(t, find.text('专注'));
    expect(find.text('雨打树叶').hitTestable(), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('失败切歌和写入有提示，失败不进最近，原声可重新加载', (t) async {
    await start(t);
    await hit(t, dock('声音'));
    await hit(t, find.text('寻野'));
    await hit(t, entry('yunyao_dawn'));
    player.unavailable = true;
    await hit(t, entry('yunyao_moss'));
    expect(player.isPlaying, isFalse);
    expect(find.textContaining('轻点重试').hitTestable(), findsOneWidget);
    expect(await SoundShelf(store).recent(), ['yunyao_dawn']);
    player.unavailable = false;
    await hit(t, entry('yunyao_dawn'));
    expect(player.starts, 2);
    store.fail = true;
    await hit(t, sem('收藏整辑'));
    await t.pump(const Duration(seconds: 5));
    await t.pumpAndSettle();
    expect(find.textContaining('收藏未能保存').hitTestable(), findsOneWidget);
    expect(await SoundShelf(store).favorites(), isEmpty);
    store.fail = false;
    await hit(t, sem('收藏林间初醒').hitTestable());
    expect(await SoundShelf(store).favorites(), ['yunyao_dawn']);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('长按收藏不会开始播放，滑出取消，点按爱心可撤回', (t) async {
    await start(t);
    await hit(t, dock('声音'));
    final target = find.text('林间初醒');
    final drag = await t.startGesture(t.getCenter(target));
    await drag.moveBy(const Offset(160, 0));
    await drag.up();
    await t.pumpAndSettle();
    expect(await SoundShelf(store).favorites(), isEmpty);
    await t.longPress(target);
    await t.pumpAndSettle();
    expect(player.starts, 0);
    expect(await SoundShelf(store).favorites(), ['yunyao_dawn']);
    await hit(t, sem('取消收藏林间初醒'));
    expect(await SoundShelf(store).favorites(), isEmpty);
  });

  testWidgets('自然混音横滑松手切组，轻扫和取消保持原有音色，不重新加载', (t) async {
    await start(t);
    await enter(t);
    final title = find.text('松间听雨');
    await t.drag(title, const Offset(-24, 0));
    await t.pumpAndSettle();
    final drag = await t.startGesture(t.getCenter(title));
    await drag.moveBy(const Offset(-85, 0));
    await drag.cancel();
    await t.pumpAndSettle();
    expect(title, findsOneWidget);
    await t.drag(title, const Offset(-110, 0));
    await t.pumpAndSettle();
    expect(find.text('溪水入湖'), findsOneWidget);
    expect(
      await store.getString(NatureScore.key),
      NatureScore.presets.last.encode(),
    );
    expect(player.starts, 1);
  });

  testWidgets('专辑、收藏与足迹支持读屏、触区和对比度检查', (t) async {
    final semantics = t.ensureSemantics();
    try {
      await start(t);
      await hit(t, dock('声音'));
      await hit(t, find.text('寻野'));
      await check(t);
      await hit(t, sem('关闭声音库'));
      await hit(t, sem('声音库与收藏'));
      await check(t);
      await hit(t, sem('关闭声音库'));
      await hit(t, dock('足迹'));
      await check(t);
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('小屏大字和缩减动画下可切换声辑、搜索、清空和关闭', (t) async {
    await start(t, size: const Size(320, 568), scale: 1.6);
    await hit(t, dock('声音'));
    await hit(t, sem('下一辑'));
    expect(find.text('独处'), findsOneWidget);
    await hit(t, sem('声音库与收藏'));
    await t.enterText(find.byType(TextField), '不存在的关键词');
    await t.pumpAndSettle();
    expect(find.textContaining('没有找到'), findsOneWidget);
    await hit(t, find.byTooltip('清空搜索'));
    expect(find.byType(LikeButton), findsWidgets);
    await hit(t, sem('关闭声音库'));
    await hit(t, dock('足迹'));
    await t.pumpAndSettle();
    expect(t.binding.transientCallbackCount, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('搜索时软键盘弹出与收起不丢失焦点和检索结果', (t) async {
    await start(t, size: const Size(320, 568), scale: 1.3);
    await hit(t, dock('声音'));
    await hit(t, sem('声音库与收藏'));
    final field = find.byType(TextField);
    await t.showKeyboard(field);
    t.view.viewInsets = const FakeViewPadding(bottom: 262);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    expect(t.testTextInput.isVisible, isTrue);
    await t.enterText(field, '雾海鲸歌');
    await t.pumpAndSettle();
    expect(entry('yunyao_whale').hitTestable(), findsOneWidget);
    expect(t.takeException(), isNull);
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    await hit(t, entry('yunyao_whale'));
    expect(player.asset, 'assets/sounds/yunyao_whale.m4a');
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('全部声辑展示十辑，选中主题可播放并通过场景词检索，支持读屏', (t) async {
    final semantics = t.ensureSemantics();
    try {
      await start(t);
      await hit(t, dock('声音'));
      await hit(t, sem('全部声辑'));
      expect(find.text('10 辑  ·  40 首离线混音'), findsOneWidget);
      await check(t);
      await hit(t, find.text('听雨').hitTestable());
      expect(player.starts, 0);
      expect(find.text('伞下慢行'), findsOneWidget);
      await hit(t, find.text('伞下慢行'));
      expect(player.asset, 'assets/sounds/yunyao_v2_umbrella.m4a');
      final audio = Get.find<AppAudioCoordinator>();
      expect(audio.nowPlayingSubtitle.value, '听雨');
      expect(audio.nowPlayingTitle.value, '伞下慢行');
      await hit(t, sem('声音库与收藏'));
      await t.enterText(find.byType(TextField), '午休');
      await t.pumpAndSettle();
      expect(entry('yunyao_v2_kettle'), findsOneWidget);
      await hit(t, entry('yunyao_v2_kettle'));
      expect(audio.nowPlayingTitle.value, '松风煮水');
      expect(player.starts, 2);
      await t.pumpWidget(const SizedBox());
    } finally {
      semantics.dispose();
    }
  });

  testWidgets('小屏大字仍能在封面、目录和分组间切换，无自动播放', (t) async {
    await start(t, size: const Size(320, 568), scale: 1.6);
    await hit(t, dock('声音'));
    await hit(t, sem('全部声辑'));
    await hit(t, find.text('田野').hitTestable());
    expect(find.text('田野'), findsOneWidget);
    await hit(t, sem('上一辑'));
    expect(find.text('晚安'), findsOneWidget);
    expect(player.starts, 0);
    expect(t.takeException(), isNull);
  });

  testWidgets('混音在后台保留播放，系统暂停和恢复会还原最后可听的声部，停止后能重开', (t) async {
    await start(t);
    final audio = Get.find<AppAudioCoordinator>();
    final handler = HealingAudioHandler()..attach(audio);
    await enter(t);
    await t.pumpAndSettle();
    expect(handler.mediaItem.value!.title, '松间听雨');
    expect(audio.nowPlayingCover.value, endsWith('day.png'));
    for (final voice in NatureVoice.values) {
      await hit(t, sem('静音${voice.label}'));
    }
    expect(player.isPlaying, isFalse);
    expect(find.text('一池静水'), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump();
    await handler.play();
    await t.pump(const Duration(seconds: 4));
    expect(player.isPlaying, isTrue);
    expect(player.levels!.stream, .18);
    expect(handler.mediaItem.value!.title, '溪水入湖');
    expect(player.starts, 1);
    await handler.pause();
    await t.pump();
    expect(player.isPlaying, isFalse);
    await handler.play();
    await t.pump();
    expect(player.isPlaying, isTrue);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(find.text('溪水入湖'), findsOneWidget);
    expect(sem('暂停自然声景'), findsOneWidget);
    await handler.stop();
    await t.pumpAndSettle();
    expect(audio.hasSystemMediaSession, isFalse);
    await hit(t, sem('播放自然声景'));
    expect(player.starts, 2);
    await t.pumpWidget(const SizedBox());
    expect(audio.beforeHomeResume, isNull);
  });

  testWidgets('已在播放的混音不会因应用切后台而暂停，旧封面随确认的时光变化', (t) async {
    await start(t);
    await enter(t);
    final audio = Get.find<AppAudioCoordinator>();
    final version = audio.sourceVersion;
    await hit(t, find.textContaining('07:16'));
    await hit(t, find.byKey(const ValueKey('light-3')));
    expect(audio.nowPlayingCover.value, endsWith('day.png'));
    await hit(t, find.text('留在此刻'));
    expect(audio.nowPlayingCover.value, endsWith('night.png'));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump(const Duration(seconds: 3));
    expect(player.isPlaying, isTrue);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(audio.sourceVersion, version);
    expect(player.starts, 1);
  });
}
