import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healing_tabs/core/storage/key_value_store.dart';
import 'package:healing_tabs/features/island/amu_growth.dart';
import 'package:healing_tabs/features/island/amu_journal.dart';

class _FailableStore extends FakeKeyValueStore {
  bool reject = true;

  @override
  Future<void> setString(String key, String value) async {
    if (reject) throw StateError('storage full');
    await super.setString(key, value);
  }
}

void main() {
  late FakeKeyValueStore store;
  late AmuGrowth growth;

  setUp(() {
    store = FakeKeyValueStore();
    growth = AmuGrowth(store, now: () => DateTime(2026, 12, 29, 8));
  });
  tearDown(() => growth.dispose());

  Future<AmuMemory?> record(
    String id, {
    int rounds = 3,
    int seconds = 57,
    bool completed = true,
    String pattern = '4-7-8',
    AmuGrowth? account,
  }) => (account ?? growth).recordBreath(
    sessionId: id,
    rounds: rounds,
    seconds: seconds,
    completed: completed,
    pattern: pattern,
  );

  test('按需迁移旧专注和抚摸，呼吸按组发奖，重启后保留名字和两类回忆', () async {
    final v1 = jsonEncode({
      'version': 1,
      'name': '松松',
      'pets': ['2026-12-28'],
      'focus': [
        {
          'id': 'focus-1',
          'seconds': 1500,
          'completed': true,
          'at': DateTime.utc(2026, 12, 29, 2).millisecondsSinceEpoch,
          'offset': -300,
        },
      ],
    });
    await store.setString(AmuGrowth.storageKey, v1);
    await growth.load();
    expect(await store.getString(AmuGrowth.storageKey), v1);
    expect(growth.memorySummary, '1 次专注');
    expect((await record('breath-1'))?.dew, 2);
    final next = AmuGrowth(store);
    addTearDown(next.dispose);
    await next.load();
    expect(next.name, '松松');
    expect(next.memorySummary, '1 次专注 · 3 轮呼吸');
    expect((next.focusCount, next.focusSeconds), (1, 1500));
    expect((next.memoryCount, next.breathCount, next.breathRounds), (2, 1, 3));
    expect(next.dew, 8);
    expect(next.recent.last.day, '2026-12-28');
    expect(next.recent.last.isBreath, isFalse);
    final latest = next.recent.first;
    expect(latest.day, '2026-12-29');
    expect((latest.pattern, latest.seconds, latest.rounds), ('4-7-8', 57, 3));
    expect(await record('breath-1', account: next), isNull);
    expect(
      await next.focus(sessionId: 'focus-1', seconds: 1500, completed: true),
      0,
    );
  });

  test('提前结束只累计已完成轮次，不满一轮保留有效时长，零秒不留记录', () async {
    expect(await record('zero', seconds: 0), isNull);
    await expectLater(record('  '), throwsArgumentError);
    await expectLater(record('x', rounds: -1), throwsArgumentError);
    await expectLater(record('x', pattern: ' '), throwsArgumentError);
    expect(await store.getString(AmuGrowth.storageKey), isNull);
    await record('short', seconds: 4, rounds: 0, completed: false);
    expect(growth.memorySummary, '1 次呼吸');
    final result = await record(
      'early',
      seconds: 22,
      rounds: 1,
      completed: false,
    );
    expect(result?.completed, isFalse);
    expect(growth.memorySummary, '1 轮呼吸');
    expect((growth.dew, growth.focusSeconds, growth.memoryCount), (0, 0, 2));
  });

  test('自由段满 60 秒才发奖，切换前的节拍轮数只计一次', () async {
    await record(
      'short',
      pattern: '自由呼吸',
      seconds: 59,
      rounds: 0,
      completed: false,
    );
    await record(
      'mixed',
      pattern: '自由呼吸',
      seconds: 19 + 59,
      rounds: 1,
      completed: false,
    );
    expect(growth.dew, 0);
    await record('minute', pattern: '自由呼吸', seconds: 60, rounds: 0);
    expect(growth.dew, 2);
    await record(
      'mixed-complete',
      pattern: '自由呼吸',
      seconds: 19 + 60,
      rounds: 1,
    );
    expect(growth.dew, 4);
    expect(growth.breathRounds, 2);
    expect(growth.focusCount, 0);
    expect(growth.memorySummary, '2 轮呼吸');
  });

  test('并发回调、超过最近 8 条及跨页面重试均不重复奖励', () async {
    final other = AmuGrowth(store);
    addTearDown(other.dispose);
    final entries = await Future.wait([
      record('first'),
      record('first', account: other),
      record(' first '),
    ]);
    expect(entries.whereType<AmuMemory>(), hasLength(1));
    for (var n = 0; n < 8; n++) {
      await record('id$n', pattern: '平衡呼吸', seconds: 8, rounds: 1);
    }
    expect(growth.recent, hasLength(8));
    expect(growth.recent.last.sessionId, 'id0');
    expect(await record('first', account: other), isNull);
    expect((other.memoryCount, other.breathRounds, other.dew), (9, 11, 18));
  });

  test('呼吸写入失败不展示奖励，原会话可重试且只发一次', () async {
    final disk = _FailableStore();
    final account = AmuGrowth(disk);
    addTearDown(account.dispose);
    await expectLater(record('retry', account: account), throwsStateError);
    expect((account.dew, account.memoryCount), (0, 0));
    disk.reject = false;
    expect((await record('retry', account: account))?.dew, 2);
    expect(await record('retry', account: account), isNull);
    expect((account.dew, account.memoryCount), (2, 1));
  });

  test('损坏的轮数和未知练习拒绝覆盖，原有回忆保留', () async {
    await record('first');
    final saved = jsonDecode((await store.getString(AmuGrowth.storageKey))!);
    final entry = saved['memories'].single as Map<String, dynamic>;
    for (final change in [
      {'rounds': -1},
      {'kind': 'unknown'},
      {'pattern': ''},
    ]) {
      final damaged = jsonEncode({
        ...saved as Map<String, dynamic>,
        'memories': [
          {...entry, ...change},
        ],
      });
      await store.setString(AmuGrowth.storageKey, damaged);
      await expectLater(record('second'), throwsFormatException);
      expect(growth.dew, 2);
      expect(await store.getString(AmuGrowth.storageKey), damaged);
    }
  });

  Future<void> openJournal(WidgetTester tester, {bool compact = false}) async {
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
            disableAnimations: true,
            textScaler: TextScaler.linear(compact ? 1.6 : 1),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAmuJournal(context, growth, memories: true),
              child: const Text('回看'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('回看'));
    await tester.pumpAndSettle();
  }

  testWidgets('专注和呼吸同页汇总，记录能读出模式、轮数、时长及收获', (tester) async {
    await growth.recordFocus(
      sessionId: 'focus',
      seconds: 1500,
      completed: true,
    );
    await record('breath');
    final handle = tester.ensureSemantics();
    try {
      await openJournal(tester);
      expect(find.text('和阿沐一起专注了 25 分钟，呼吸了 3 轮'), findsOneWidget);
      expect(find.text('4-7-8 呼吸 · 3 轮'), findsOneWidget);
      expect(find.text('2026 / 12 / 29 · 57 秒'), findsOneWidget);
      expect(find.text('完成专注 · 25 分钟'), findsOneWidget);
      expect(find.text('+2 滴'), findsOneWidget);
      expect(find.text('+5 滴'), findsOneWidget);
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await tester.tap(find.byTooltip('关闭'));
      await tester.pumpAndSettle();
      expect(growth.dew, 7);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('只有自由呼吸也显示回忆，零轮和混合练习在小屏大字下不溢出', (tester) async {
    await record('free', pattern: '自由呼吸', seconds: 60, rounds: 0);
    await openJournal(tester, compact: true);
    expect(find.text('和阿沐一起做了 1 次呼吸练习'), findsOneWidget);
    expect(find.text('自由呼吸 · 1 分钟'), findsOneWidget);
    expect(find.textContaining('专注'), findsNothing);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byTooltip('关闭'));
    await tester.pumpAndSettle();
    await record('mixed', pattern: '自由呼吸', seconds: 79, rounds: 1);
    await tester.tap(find.text('回看'));
    await tester.pumpAndSettle();
    expect(find.text('自由呼吸 · 共 1 分 19 秒'), findsOneWidget);
    expect(find.textContaining('含 1 轮节拍'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
