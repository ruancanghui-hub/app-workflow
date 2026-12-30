import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healing_tabs/core/storage/key_value_store.dart';
import 'package:healing_tabs/features/island/amu_growth.dart';
import 'package:healing_tabs/features/island/amu_journal.dart';
import 'package:healing_tabs/features/island/amu_motion.dart';
import 'package:healing_tabs/features/island/island_companion.dart';
import 'package:healing_tabs/features/island/island_time.dart';

class _FailStore extends FakeKeyValueStore {
  bool fail = true;
  @override
  Future<void> setString(String key, String value) async {
    if (fail) throw StateError('Full');
    await super.setString(key, value);
  }
}

void main() {
  late AmuGrowth growth;
  setUp(() {
    growth = AmuGrowth(FakeKeyValueStore());
  });
  tearDown(() => growth.dispose());

  Future<void> start(
    WidgetTester t, {
    bool night = false,
    AmuMemory? welcome,
    bool compact = false,
    void Function()? onBreathe,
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
            textScaler: TextScaler.linear(compact ? 1.6 : 1),
            padding: const EdgeInsets.only(top: 47, bottom: 34),
            viewPadding: const EdgeInsets.only(top: 47, bottom: 34),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showIslandCompanion(
                context,
                period: night ? IslandPeriod.night : IslandPeriod.morning,
                days: 1,
                growth: growth,
                welcome: welcome,
                onBreathe: onBreathe ?? () {},
              ),
              child: const Text('岸边'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('岸边'));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder finder) async {
    await t.tap(finder);
    await t.pumpAndSettle();
  }

  test('昼夜呼吸节奏、瞬间闭眼、尾尖滞后与安睡', () {
    expect(AmuMotion(0, night: false).breath, 0);
    expect(AmuMotion(4.1 * .41, night: false).breath, closeTo(1, .001));
    expect(AmuMotion(5.6 * .41, night: true).breath, closeTo(1, .001));
    expect(AmuMotion(1.83, night: false).blink, 1);
    expect(AmuMotion(1.83, night: true).blink, 0);
    expect(AmuMotion(2.1, night: false).blink, 0);
    final first = AmuMotion(0, night: false, responseAge: .2);
    expect(first.curls.first, greaterThan(first.curls.last));
    final last = AmuMotion(0, night: true, responseAge: .86);
    expect(last.curls.last, greaterThan(last.curls.first));
    expect(last.nod, 0);
    expect(last.blink, 0);
  });

  testWidgets('真实纹理连续绘制到眨眼、抬爪与尾尖回落，不产生绘制异常', (t) async {
    await t.pumpWidget(const MaterialApp(home: SizedBox()));
    final context = t.element(find.byType(ScaffoldMessenger));
    await t.runAsync(() async {
      for (final name in ['amu', 'amu-greet', 'amu-sleep']) {
        await precacheImage(
          AssetImage('assets/images/island/$name.png'),
          context,
        );
      }
    });
    for (final night in [false, true]) {
      Future<void> pose(bool responding) => t.pumpWidget(
        MaterialApp(
          home: AmuPortrait(
            key: ValueKey(night),
            night: night,
            response: responding ? 1 : 0,
            looking: !night && responding,
          ),
        ),
      );
      await pose(false);
      await t.pump();
      expect(find.byType(RawImage), findsOneWidget);
      for (int i = 0; i < 52; i++) {
        if (i == 22) await pose(true);
        await t.pump(const Duration(milliseconds: 83));
        expect(t.takeException(), isNull);
      }
    }
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('触摸取消不结算，触摸成功可重播、首奖仅一次，恢复待机', (t) async {
    await start(t);
    final subject = find.byKey(const ValueKey('amu-touch'));
    final gesture = await t.startGesture(t.getCenter(subject));
    await gesture.moveBy(const Offset(-180, 0));
    await gesture.up();
    await t.pumpAndSettle();
    expect(growth.dew, 0);
    await tap(t, subject);
    expect(growth.dew, 1);
    expect(find.text('今日初见 · 露珠 +1'), findsOneWidget);
    expect(t.widget<AmuPortrait>(find.byType(AmuPortrait)).looking, isTrue);
    expect(find.bySemanticsLabel('共同回忆，0 次专注'), findsOneWidget);
    expect(find.bySemanticsLabel('相伴第 1 天，初遇，查看成长'), findsOneWidget);
    await tap(t, find.text('摸摸它'));
    expect(growth.dew, 1);
    await t.pump(const Duration(seconds: 4));
    expect(t.widget<AmuPortrait>(find.byType(AmuPortrait)).looking, isFalse);
    expect(find.textContaining('露珠 +1'), findsNothing);
    await tap(t, find.text('共同回忆'));
    expect(find.textContaining('第一段回忆'), findsOneWidget);
    expect(growth.focusCount, 0);
  });

  testWidgets('伙伴名可修改并与记忆同步，输入法组合期间和空值不覆盖原名', (t) async {
    await start(t);
    await tap(t, find.bySemanticsLabel('给阿沐改名'));
    await t.enterText(find.byType(TextField), ' ');
    await tap(t, find.text('保存名字'));
    expect(growth.name, '阿沐');
    expect(find.text('给它取个名字吧'), findsOneWidget);
    final field = t.widget<TextField>(find.byType(TextField));
    field.controller!.value = const TextEditingValue(
      text: 'yun',
      composing: TextRange(start: 0, end: 3),
    );
    await t.pump();
    await tap(t, find.text('保存名字'));
    expect(growth.name, '阿沐');
    await t.enterText(find.byType(TextField), ' 云团 ');
    await tap(t, find.text('保存名字'));
    expect(growth.name, '云团');
    expect(find.bySemanticsLabel('给云团改名'), findsOneWidget);
    await tap(t, find.text('共同回忆'));
    expect(find.textContaining('和云团'), findsOneWidget);
  });

  testWidgets('专注结束直接迎接，展示真实收获与新风景，回看不发奖', (t) async {
    final result = await growth.recordFocus(
      sessionId: 'focus-a',
      seconds: 1500,
      completed: true,
    );
    await start(t, welcome: result);
    expect(find.text('欢迎回来'), findsOneWidget);
    expect(find.textContaining('专注 25 分钟'), findsOneWidget);
    expect(find.textContaining('林间白蝶'), findsOneWidget);
    expect(t.widget<AmuPortrait>(find.byType(AmuPortrait)).looking, isTrue);
    await tap(t, find.bySemanticsLabel('露珠与成长，5 滴'));
    await tap(t, find.textContaining('林间白蝶').last);
    await tap(t, find.byTooltip('返回成长记录'));
    await tap(t, find.byTooltip('关闭'));
    await tap(t, find.text('共同回忆'));
    expect(find.text('完成专注 · 25 分钟'), findsOneWidget);
    expect(growth.dew, 5);
    await tap(t, find.byTooltip('关闭'));
    await tap(t, find.text('回到小岛'));
    expect(find.text('岸边'), findsOneWidget);
  });

  testWidgets('夜晚专注迎接仍然熟睡，短时专注不会虚构奖励', (t) async {
    final result = await growth.recordFocus(
      sessionId: 'focus-night',
      seconds: 60,
      completed: true,
    );
    await start(t, welcome: result, night: true);
    expect(find.text('欢迎回来'), findsOneWidget);
    expect(find.text('专注 1 分钟'), findsOneWidget);
    expect(find.textContaining('露珠 +'), findsNothing);
    await tap(t, find.text('轻轻陪它'));
    final portrait = t.widget<AmuPortrait>(find.byType(AmuPortrait));
    expect(portrait.looking, isFalse);
    expect(portrait.night, isTrue);
    expect(growth.dew, 1);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('失败保留原露珠，重试成功再显示奖励', (t) async {
    final store = _FailStore();
    growth.dispose();
    growth = AmuGrowth(store);
    await start(t);
    await tap(t, find.text('摸摸它'));
    expect(find.textContaining('轻触可重试'), findsOneWidget);
    expect(growth.dew, 0);
    store.fail = false;
    await tap(t, find.text('摸摸它'));
    expect(growth.dew, 1);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('小屏大字可以滚动访问所有操作，呼吸入口先退出伙伴页', (t) async {
    await growth.rename('这是一只可爱的云尾貂呀');
    var breath = 0;
    await start(t, compact: true, onBreathe: () => breath++);
    expect(t.takeException(), isNull);
    await t.ensureVisible(find.text('一起呼吸'));
    await t.pumpAndSettle();
    await tap(t, find.text('一起呼吸'));
    expect(breath, 1);
  });

  testWidgets('伙伴与成长页的 iOS 触区、语义和颜色对比度', (t) async {
    final semantics = t.ensureSemantics();
    try {
      await start(t);
      for (int i = 0; i < 2; i++) {
        await expectLater(t, meetsGuideline(iOSTapTargetGuideline));
        await expectLater(t, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(t, meetsGuideline(textContrastGuideline));
        if (i == 0) await tap(t, find.bySemanticsLabel('露珠与成长，0 滴'));
      }
      expect(newestDiscovery(26, 23), '暮色花雨');
    } finally {
      semantics.dispose();
    }
  });
}
