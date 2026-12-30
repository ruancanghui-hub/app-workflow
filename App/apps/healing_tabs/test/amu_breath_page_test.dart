import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healing_tabs/core/storage/key_value_store.dart';
import 'package:healing_tabs/features/breath/amu_breath_audio.dart';
import 'package:healing_tabs/features/breath/breath_landscape.dart';
import 'package:healing_tabs/features/breath/island_breath.dart';
import 'package:healing_tabs/features/island/amu_growth.dart';
import 'package:healing_tabs/features/island/amu_motion.dart';
import 'package:healing_tabs/features/island/island_companion.dart';
import 'package:healing_tabs/features/island/island_time.dart';

class _Audio extends AmuBreathAudio {
  _Audio() : super(night: false);
  bool playing = false, muted = false, closed = false;
  double last = 0;
  @override
  final ValueNotifier<bool> failed = ValueNotifier(false);
  @override
  void sync({
    required bool playing,
    required bool muted,
    required double expansion,
    required double fade,
    bool ended = false,
  }) {
    this.playing = playing;
    this.muted = muted;
    if (!muted && playing) failed.value = false;
    last = expansion;
  }

  @override
  Future<void> close() async {
    closed = true;
    playing = false;
  }
}

class _Store extends FakeKeyValueStore {
  bool full = false;
  @override
  Future<void> setString(String key, String value) async {
    if (full) throw StateError('No space');
    return super.setString(key, value);
  }
}

void main() {
  late AmuGrowth growth;
  late _Audio audio;
  late _Store store;
  setUp(() {
    store = _Store();
    growth = AmuGrowth(store);
    audio = _Audio();
  });
  tearDown(() {
    growth.dispose();
    audio.failed.dispose();
  });

  Future<void> pumpPage(
    WidgetTester t, {
    bool compact = false,
    bool reduce = false,
    bool night = false,
    bool focus = false,
  }) async {
    t.view.physicalSize = compact ? const Size(320, 568) : const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            disableAnimations: reduce,
            textScaler: TextScaler.linear(compact ? 1.65 : 1),
            padding: const EdgeInsets.only(top: 47, bottom: 34),
            viewPadding: const EdgeInsets.only(top: 47, bottom: 34),
          ),
          child: child!,
        ),
        home: IslandBreathPage(
          period: night ? IslandPeriod.night : IslandPeriod.morning,
          growth: growth,
          audio: audio,
          fromFocus: focus,
        ),
      ),
    );
    await t.pump();
  }

  Future<void> tap(WidgetTester t, Finder action) async {
    await t.ensureVisible(action);
    await t.pump();
    await t.tap(action);
    await t.pump();
  }

  Future<void> start(WidgetTester t) => tap(t, find.text('开始呼吸'));
  Future<void> finish(WidgetTester t) async {
    await tap(t, find.text('结束呼吸'));
    await t.pump(const Duration(milliseconds: 350));
    await tap(t, find.text('确认结束'));
    await t.pump(const Duration(milliseconds: 350));
    await t.pump();
  }

  Future<void> a11y(WidgetTester t) async {
    await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
    await expectLater(t, meetsGuideline(androidTapTargetGuideline));
    await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(t, meetsGuideline(textContrastGuideline));
  }

  testWidgets('伙伴页打开练习，退出后仍在原来的湖岸', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (ctx) => Scaffold(
            body: TextButton(
              onPressed: () => showIslandCompanion(
                ctx,
                period: IslandPeriod.morning,
                days: 1,
                growth: growth,
                onBreathe: () => showIslandBreath(
                  ctx,
                  period: IslandPeriod.morning,
                  growth: growth,
                ),
              ),
              child: const Text('岸边'),
            ),
          ),
        ),
      ),
    );
    await tap(t, find.text('岸边'));
    await t.pump(const Duration(milliseconds: 600));
    await tap(t, find.text('一起呼吸'));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.text('与阿沐一起呼吸'), findsOneWidget);
    await tap(t, find.byTooltip('返回'));
    await t.pump(const Duration(milliseconds: 600));
    await t.pump();
    expect(find.text('我的伙伴'), findsOneWidget);
    expect(growth.recent, isEmpty);
  });

  testWidgets('单时钟驱动真实光圈、湖面、阿沐和声音，三轮结束只记一次', (t) async {
    await pumpPage(t);
    expect(find.text('3 轮 · 57 秒'), findsOneWidget);
    expect(audio.playing, isFalse);
    await start(t);
    expect(find.text('吸气'), findsOneWidget);
    final pace = t.widget<AmuPortrait>(find.byType(AmuPortrait)).pace!;
    expect(
      t.widget<BreathLandscape>(find.byType(BreathLandscape)).frame,
      same(pace),
    );
    await t.pump(const Duration(seconds: 2));
    expect(pace.value.expansion, closeTo(.5, .001));
    expect(audio.last, pace.value.expansion);
    await t.pump(const Duration(seconds: 5));
    expect(find.text('屏息'), findsOneWidget);
    expect(find.text('4'), findsOneWidget);
    expect(audio.last, 1);
    await t.pump(const Duration(seconds: 8));
    expect(find.text('呼气'), findsOneWidget);
    expect(pace.value.clarity, closeTo(1 / 6, .0001));
    expect(pace.value.expansion, audio.last);
    await t.pump(const Duration(seconds: 42));
    await t.pump();
    expect(find.text('呼吸完成'), findsOneWidget);
    expect(audio.closed, isTrue);
    expect(growth.recent.single.rounds, 3);
    expect(growth.dew, 2);
    await t.pump(const Duration(seconds: 40));
    expect(growth.dew, 2);
    await tap(t, find.text('再来一次'));
    expect(find.text('开始呼吸'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('暂停和切后台都冻结当前阶段，返回不自动出声，静音状态保留', (t) async {
    await pumpPage(t, night: true);
    await start(t);
    await t.pump(const Duration(seconds: 7));
    await tap(t, find.byTooltip('暂停呼吸'));
    await t.pump(const Duration(seconds: 30));
    expect(audio.playing, isFalse);
    expect(find.text('4'), findsOneWidget);
    expect(find.text('屏息'), findsOneWidget);
    await tap(t, find.byTooltip('关闭环境声'));
    await tap(t, find.byTooltip('继续呼吸'));
    await t.pump(const Duration(seconds: 4));
    expect(audio.muted, isTrue);
    expect(find.text('呼气'), findsOneWidget);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await t.pump(const Duration(seconds: 30));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(find.text('已暂停'), findsOneWidget);
    expect(audio.playing, isFalse);
    await tap(t, find.byTooltip('继续呼吸'));
    await t.pump(const Duration(seconds: 8));
    expect(find.textContaining('第 2 轮'), findsOneWidget);
    await finish(t);
    expect(growth.recent.single.seconds, 19);
    expect(growth.breathRounds, 1);
    expect(growth.dew, 0);
  });

  for (final free in [59, 60]) {
    testWidgets('切换自由呼吸后 $free 秒主动结束，保留已完成的轮数', (t) async {
      await pumpPage(t, focus: true);
      await start(t);
      await t.pump(const Duration(seconds: 22));
      await tap(t, find.text('自由呼吸'));
      await t.pump(Duration(seconds: free));
      expect(find.text(free == 60 ? '01:00' : '00:59'), findsOneWidget);
      await finish(t);
      expect(growth.breathRounds, 1);
      expect(growth.recent.single.seconds, 22 + free);
      expect(growth.dew, free == 60 ? 2 : 0);
      expect(find.text('回到专注'), findsOneWidget);
    });
  }

  testWidgets('静音重试与存储失败分别处理，重试保存不重复发奖', (t) async {
    await pumpPage(t);
    await start(t);
    audio.failed.value = true;
    await t.pump();
    await tap(t, find.byTooltip('重试环境声'));
    expect(audio.failed.value, isFalse);
    store.full = true;
    await t.pump(const Duration(seconds: 57));
    await t.pump();
    expect(find.text('暂时无法保存'), findsOneWidget);
    expect(growth.dew, 0);
    store.full = false;
    await tap(t, find.text('重试保存'));
    await t.pump();
    expect(growth.dew, 2);
    expect(growth.recent.length, 1);
  });

  testWidgets('小屏大字和减少动态下可调整箱式、单轮并完成', (t) async {
    await pumpPage(t, compact: true, reduce: true);
    await tap(t, find.textContaining('吸气 4 秒'));
    await t.pumpAndSettle();
    await tap(t, find.text('箱式呼吸'));
    await tap(t, find.byTooltip('减少一轮'));
    await tap(t, find.byTooltip('减少一轮'));
    await tap(t, find.textContaining('确定'));
    await t.pumpAndSettle();
    await start(t);
    final lens = t
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((e) => e.painter)
        .whereType<BreathLens>()
        .single;
    expect(lens.still, isTrue);
    await t.pump(const Duration(seconds: 12));
    expect(find.text('停留'), findsOneWidget);
    await t.pump(const Duration(seconds: 4));
    await t.pump();
    expect(growth.recent.single.pattern, '箱式呼吸');
    expect(growth.recent.single.rounds, 1);
    expect(t.takeException(), isNull);
  });

  testWidgets('VoiceOver 只播报阶段，检查设置、运行、暂停和结算的热区及对比度', (t) async {
    final handle = t.ensureSemantics();
    try {
      await pumpPage(t, reduce: true);
      await a11y(t);
      await tap(t, find.textContaining('吸气 4 秒'));
      await t.pumpAndSettle();
      await a11y(t);
      await tap(t, find.byTooltip('取消调整'));
      await t.pumpAndSettle();
      await start(t);
      await t.pump(const Duration(seconds: 1));
      await a11y(t);
      expect(find.bySemanticsLabel('第 1 轮，吸气'), findsOneWidget);
      await t.pump(const Duration(seconds: 1));
      expect(find.bySemanticsLabel('第 1 轮，吸气'), findsOneWidget);
      await tap(t, find.byTooltip('暂停呼吸'));
      await t.pump(const Duration(milliseconds: 400));
      await a11y(t);
      await tap(t, find.byTooltip('继续呼吸'));
      await t.pump(const Duration(seconds: 55));
      await t.pump();
      expect(find.text('呼吸完成'), findsOneWidget);
      await a11y(t);
    } finally {
      handle.dispose();
    }
  });
}
