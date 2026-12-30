import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:healing_tabs/core/compliance/local_data_wiper.dart';
import 'package:healing_tabs/core/storage/key_value_store.dart';
import 'package:healing_tabs/core/storage/shared_preferences_store.dart';
import 'package:healing_tabs/features/island/amu_growth.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late FakeKeyValueStore store;
  late AmuGrowth growth;
  late DateTime now;

  setUp(() {
    store = FakeKeyValueStore();
    now = DateTime(2026, 12, 29, 23, 59);
    growth = AmuGrowth(store, now: () => now);
  });
  tearDown(() => growth.dispose());

  test('初遇空白，按真实本地日首摸计一滴，拨岛上时光和回拨日期不重复', () async {
    await growth.load();
    expect((growth.name, growth.dew, growth.stage), ('阿沐', 0, '初遇'));
    expect(growth.nextDew, 5);
    expect(growth.recent, isEmpty);
    expect(await store.getString(AmuGrowth.storageKey), isNull);
    final taps = await Future.wait(List.generate(8, (_) => growth.pet()));
    expect(taps, [1, 0, 0, 0, 0, 0, 0, 0]);
    await store.setString('island_clock_v1', '1365');
    final afterRestart = AmuGrowth(store, now: () => now);
    addTearDown(afterRestart.dispose);
    expect(await afterRestart.pet(), 0);
    now = DateTime(2026, 12, 30);
    expect(await afterRestart.pet(), 1);
    now = DateTime(2026, 12, 29);
    expect(await growth.pet(), 0);
    expect(growth.dew, 2);
    expect(growth.focusCount, 0);
    expect(growth.recent, isEmpty);
  });

  test('专注按完整五分钟结算，提前结束保留已满部分，零时长无记忆', () async {
    expect(
      await growth.recordFocus(sessionId: 'zero', seconds: 0, completed: false),
      isNull,
    );
    expect(
      await growth.recordFocus(sessionId: 'bad', seconds: -1, completed: false),
      isNull,
    );
    await expectLater(
      growth.focus(sessionId: '  ', seconds: 900, completed: true),
      throwsArgumentError,
    );
    expect(await store.getString(AmuGrowth.storageKey), isNull);
    final short = await growth.recordFocus(
      sessionId: 'short',
      seconds: 299,
      completed: true,
    );
    expect(short?.dew, 0);
    expect(short?.day, '2026-12-29');
    expect(
      await growth.recordFocus(
        sessionId: 'short',
        seconds: 300,
        completed: true,
      ),
      isNull,
    );
    expect(
      await growth.focus(sessionId: 'cut', seconds: 599, completed: false),
      1,
    );
    expect(growth.recent.first.completed, isFalse);
    expect(
      await growth.focus(sessionId: 'five', seconds: 300, completed: true),
      1,
    );
    expect(growth.focusCount, 3);
    expect(growth.focusSeconds, 1198);
    expect(growth.dew, 2);
  });

  test('多次回调、并发改名、触摸与重启均不重复结算，也不覆盖彼此', () async {
    final other = AmuGrowth(store, now: () => now);
    addTearDown(other.dispose);
    final results = await Future.wait([
      growth.focus(sessionId: 'focus1', seconds: 1500, completed: true),
      other.pet(),
      other.rename('松松').then((_) => 0),
      other.focus(sessionId: 'focus1', seconds: 1500, completed: true),
      growth.focus(sessionId: 'focus2', seconds: 315, completed: false),
    ]);
    expect(results, [5, 1, 0, 0, 1]);
    final fresh = AmuGrowth(store);
    addTearDown(fresh.dispose);
    await fresh.load();
    expect(fresh.name, '松松');
    expect(fresh.dew, 7);
    expect(fresh.recent.map((m) => m.sessionId), ['focus2', 'focus1']);
    expect(fresh.recent.first.day, '2026-12-29');
    expect(
      await fresh.recordFocus(
        sessionId: 'focus1',
        seconds: 1800,
        completed: true,
      ),
      isNull,
    );
  });

  test('阶段门槛正确，超过最高档继续累计，早期记录退出最近八条后仍可防重', () async {
    for (var i = 1; i <= 26; i++) {
      await growth.focus(sessionId: 'id$i', seconds: 300, completed: true);
      expect(growth.dew, i);
      expect(
        (growth.stage, growth.nextDew),
        switch (i) {
          < 5 => ('初遇', 5),
          < 12 => ('相识', 12),
          < 25 => ('相伴', 25),
          _ => ('相依', null),
        },
      );
    }
    expect(growth.recent, hasLength(8));
    expect(growth.recent.last.sessionId, 'id19');
    expect(growth.recent.clear, throwsUnsupportedError);
    expect(
      await growth.focus(sessionId: 'id1', seconds: 300, completed: true),
      0,
    );
    expect(growth.focusCount, 26);
    expect(growth.dew, 26);
  });

  test('取名限 1 至 12 个可见字符，支持组合表情，拒绝空白和换行', () async {
    const emoji = '👨‍👩‍👧‍👦';
    final fullName = List.filled(12, emoji).join();
    await growth.rename('  $fullName  ');
    for (final invalid in ['', '　 ', '\u200b', '小\n松', '$fullName松']) {
      await expectLater(growth.rename(invalid), throwsFormatException);
      expect(growth.name, fullName);
    }
    expect(await store.getString('local_account_v1'), isNull);
  });

  test('损坏或未来版本的记录不清零也不覆盖', () async {
    await growth.pet();
    for (final broken in [
      '{',
      '{"version":2,"name":"阿沐","pets":[],"focus":[]}',
      '{"version":1,"name":"阿沐","pets":["2026-02-30"],"focus":[]}',
      '{"version":1,"name":"阿沐","pets":[],"focus":[{}]}',
    ]) {
      await store.setString(AmuGrowth.storageKey, broken);
      await expectLater(growth.load(), throwsFormatException);
      await expectLater(growth.rename('松松'), throwsFormatException);
      expect(growth.dew, 1);
      expect(await store.getString(AmuGrowth.storageKey), broken);
    }
  });

  test('插件拒写后清理乐观缓存，界面不发奖，同一次重试能正常结算', () async {
    final prefs = _RejectFirstWrite();
    final real = AmuGrowth(SharedPreferencesKeyValueStore(prefs));
    addTearDown(real.dispose);
    var changes = 0;
    real.addListener(() => changes++);
    await expectLater(real.pet(), throwsStateError);
    expect((changes, real.dew), (0, 0));
    expect(prefs.getString(AmuGrowth.storageKey), isNull);
    expect(await real.pet(), 1);
    expect(await real.pet(), 0);
    expect((changes, real.dew), (1, 1));
  });

  test('正在写入时清除本机数据，已排队奖励不会回流到新账号', () async {
    final delayed = _DelayedStore();
    final old = AmuGrowth(delayed);
    final reward = old.pet();
    final wipe = LocalDataWiper.wipeAll(delayed);
    old.dispose();
    delayed.ready.complete();
    await reward;
    await wipe;
    expect(await delayed.getString(AmuGrowth.storageKey), isNull);
    final fresh = AmuGrowth(delayed);
    addTearDown(fresh.dispose);
    await fresh.load();
    expect(fresh.dew, 0);
    expect(await fresh.pet(), 1);
  });

  test('保存时区独立于查看时区，不按后来的本地日重算记忆', () async {
    final saved = DateTime.utc(2026, 12, 30, 2).millisecondsSinceEpoch;
    await store.setString(
      AmuGrowth.storageKey,
      jsonEncode({
        'version': 1,
        'name': '阿沐',
        'pets': <String>[],
        'focus': [
          {
            'id': 'night',
            'seconds': 600,
            'completed': true,
            'at': saved,
            'offset': -300,
          },
        ],
      }),
    );
    await growth.load();
    expect(growth.recent.single.day, '2026-12-29');
    expect(growth.dew, 2);
  });
}

class _DelayedStore extends FakeKeyValueStore {
  final ready = Completer<void>();

  @override
  Future<void> setString(String key, String value) async {
    await ready.future;
    await super.setString(key, value);
  }
}

class _RejectFirstWrite implements SharedPreferences {
  bool reject = true;
  String? cached;

  @override
  Future<bool> setString(String key, String value) async {
    cached = value;
    if (!reject) return true;
    reject = false;
    return false;
  }

  @override
  String? getString(String key) => cached;

  @override
  Future<void> reload() async => cached = null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
