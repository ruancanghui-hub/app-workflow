import 'dart:convert';

import 'package:flutter/widgets.dart' show ChangeNotifier, StringCharacters;

import '../../core/compliance/local_data_wiper.dart';
import '../../core/storage/key_value_store.dart';

/// One settled exercise. The original local date survives time-zone changes.
class AmuMemory {
  const AmuMemory._(
    this.sessionId,
    this.seconds,
    this.completed,
    this.at,
    this._offset, {
    this.rounds = 0,
    this.pattern,
  });

  final String sessionId;
  final int seconds;
  final bool completed;
  final DateTime at;
  final int _offset;
  final int rounds;
  final String? pattern;

  bool get isBreath => pattern != null;
  int get dew => isBreath ? (completed ? 2 : 0) : seconds ~/ 300;
  String get day => _day(at.toUtc().add(Duration(minutes: _offset)));

  Map<String, Object> _toJson() => {
    'kind': isBreath ? 'breath' : 'focus',
    'id': sessionId,
    'seconds': seconds,
    'completed': completed,
    'at': at.millisecondsSinceEpoch,
    'offset': _offset,
    if (isBreath) ...{'rounds': rounds, 'pattern': pattern!},
  };

  factory AmuMemory._read(Object? value, {required bool legacyFocus}) {
    if (value
        case {
          'id': final String id,
          'seconds': final int seconds,
          'completed': final bool completed,
          'at': final int at,
          'offset': final int offset,
        }
        when id.trim().isNotEmpty &&
            id == id.trim() &&
            seconds > 0 &&
            offset.abs() <= 840) {
      final (rounds, pattern) = switch (value) {
        _ when legacyFocus => (0, null),
        {'kind': 'focus'} => (0, null),
        {
          'kind': 'breath',
          'rounds': final int rounds,
          'pattern': final String pattern,
        }
            when rounds >= 0 && pattern.trim().isNotEmpty =>
          (rounds, pattern),
        _ => throw const FormatException('练习类型无法读取'),
      };
      return AmuMemory._(
        id,
        seconds,
        completed,
        DateTime.fromMillisecondsSinceEpoch(at),
        offset,
        rounds: rounds,
        pattern: pattern,
      );
    }
    throw const FormatException('练习记录无法读取');
  }
}

String _day(DateTime at) => at.toIso8601String().split('T').first;

/// A single key commits the session and its reward together. Never store a
/// mutable balance alongside the receipts that determine it.
class AmuGrowth extends ChangeNotifier {
  AmuGrowth(this._store, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  static const storageKey = 'island_amu_v1';
  static const butterflyDew = 5;
  static const fireflyDew = 12;
  static const petalDew = 25;

  final KeyValueStore _store;
  final DateTime Function() _now;
  _Journal _journal = _Journal();
  String? _raw;
  bool _disposed = false;

  String get name => _journal.name;
  int get dew => _journal.dew;
  int get memoryCount => _journal.memories.length;
  int get focusCount => _journal.focusCount;
  int get focusSeconds => _journal.focusSeconds;
  int get breathCount => memoryCount - focusCount;
  int get breathRounds => _journal.breathRounds;
  String get memorySummary => [
    if (focusCount > 0 || breathCount == 0) '$focusCount 次专注',
    if (breathRounds > 0)
      '$breathRounds 轮呼吸'
    else if (breathCount > 0)
      '$breathCount 次呼吸',
  ].join(' · ');
  List<AmuMemory> get recent => _journal.recent;

  String get stage => switch (dew) {
    < butterflyDew => '初遇',
    < fireflyDew => '相识',
    < petalDew => '相伴',
    _ => '相依',
  };

  int? get nextDew => switch (dew) {
    < butterflyDew => butterflyDew,
    < fireflyDew => fireflyDew,
    < petalDew => petalDew,
    _ => null,
  };

  Future<void> load() async {
    await _commit<Object>();
  }

  static String? nameError(String input) {
    final value = input.trim();
    if (!RegExp(r'[^\s\p{C}\p{M}]', unicode: true).hasMatch(value)) {
      return '给它取个名字吧';
    }
    if (RegExp(r'[\x00-\x1f\x7f\u2028\u2029]').hasMatch(value)) {
      return '名字中请勿换行';
    }
    if (value.characters.length > 12) return '名字最多 12 个字';
    return null;
  }

  Future<void> rename(String input) async {
    final error = nameError(input);
    if (error != null) throw FormatException(error);
    final name = input.trim();
    await _commit<bool>((current) {
      if (current.name == name) return null;
      return (current.copyWith(name: name), true);
    });
  }

  Future<int> pet() async {
    final date = _day(_now());
    final reward = await _commit<int>((current) {
      if (current.pets.contains(date)) return null;
      return (current.copyWith(pets: {...current.pets, date}), 1);
    });
    return reward ?? 0;
  }

  /// A new short session returns a memory worth zero dew. A duplicate event
  /// returns null so an interrupted navigation cannot replay the welcome.
  Future<AmuMemory?> recordFocus({
    required String sessionId,
    required int seconds,
    required bool completed,
  }) => _record(sessionId: sessionId, seconds: seconds, completed: completed);

  /// The session owns the free-only clock. Its completion flag excludes time
  /// spent following a rhythm before switching to free breathing.
  Future<AmuMemory?> recordBreath({
    required String sessionId,
    required int seconds,
    required int rounds,
    required bool completed,
    required String pattern,
  }) async {
    final mode = pattern.trim();
    if (mode.isEmpty) throw ArgumentError.value(pattern, 'pattern');
    if (rounds < 0) throw ArgumentError.value(rounds, 'rounds');
    return _record(
      sessionId: sessionId,
      seconds: seconds,
      rounds: rounds,
      completed: completed && (mode == '自由呼吸' ? seconds >= 60 : rounds > 0),
      pattern: mode,
    );
  }

  Future<AmuMemory?> _record({
    required String sessionId,
    required int seconds,
    required bool completed,
    int rounds = 0,
    String? pattern,
  }) async {
    final id = sessionId.trim();
    if (id.isEmpty) throw ArgumentError.value(sessionId, 'sessionId');
    if (seconds <= 0) return null;
    final at = _now();
    return _commit<AmuMemory>((current) {
      if (current.memories.containsKey(id)) return null;
      final memory = AmuMemory._(
        id,
        seconds,
        completed,
        at,
        at.timeZoneOffset.inMinutes,
        rounds: rounds,
        pattern: pattern,
      );
      return (
        current.copyWith(memories: {...current.memories, id: memory}),
        memory,
      );
    });
  }

  Future<int> focus({
    required String sessionId,
    required int seconds,
    required bool completed,
  }) async {
    final receipt = await recordFocus(
      sessionId: sessionId,
      seconds: seconds,
      completed: completed,
    );
    return receipt?.dew ?? 0;
  }

  // Always read under the shared lock. A closing route and a new island can
  // briefly hold two models for the same store. Only a successful write may
  // become visible to either the current model or a subsequently loaded one.
  Future<T?> _commit<T>([(_Journal, T)? Function(_Journal)? edit]) {
    return LocalDataWiper.synchronized(_store, () async {
      var raw = await _store.getString(storageKey);
      // Repeated taps are a set lookup, even after years of focus sessions.
      var current = _raw == raw ? _journal : _Journal.read(raw);
      final change = edit?.call(current);
      if (change != null) {
        current = change.$1;
        raw = current.encode();
        await _store.setString(storageKey, raw);
      }
      if (!_disposed && _raw != raw) {
        _raw = raw;
        _journal = current;
        notifyListeners();
      }
      return change?.$2;
    });
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class _Journal {
  _Journal({this.name = '阿沐', this.pets = const {}, this.memories = const {}});

  final String name;
  final Set<String> pets;
  final Map<String, AmuMemory> memories;

  _Journal copyWith({
    String? name,
    Set<String>? pets,
    Map<String, AmuMemory>? memories,
  }) => _Journal(
    name: name ?? this.name,
    pets: pets ?? this.pets,
    memories: memories ?? this.memories,
  );

  late final int dew = memories.values.fold<int>(
    pets.length,
    (sum, entry) => sum + entry.dew,
  );
  late final int focusCount = memories.values.where((m) => !m.isBreath).length;
  late final int focusSeconds = memories.values.fold<int>(
    0,
    (sum, entry) => entry.isBreath ? sum : sum + entry.seconds,
  );
  late final int breathRounds = memories.values.fold<int>(
    0,
    (sum, entry) => sum + entry.rounds,
  );
  late final List<AmuMemory> recent = List.unmodifiable(
    memories.values
        .skip(memories.length > 8 ? memories.length - 8 : 0)
        .toList()
        .reversed,
  );

  String encode() => jsonEncode({
    'version': 2,
    'name': name,
    'pets': pets.toList(),
    'memories': [for (final entry in memories.values) entry._toJson()],
  });

  // Refuse to overwrite a damaged or newer journal with an empty one.
  factory _Journal.read(String? raw) {
    if (raw == null) return _Journal();
    final data = jsonDecode(raw);
    if (data case {
      'version': final int version,
      'name': final String name,
      'pets': final List pets,
    } when AmuGrowth.nameError(name) == null) {
      // Read the original focus-only schema in place until the next write.
      final entries = switch (data) {
        {'version': 1, 'focus': final List focus} => focus,
        {'version': 2, 'memories': final List memories} => memories,
        _ => throw const FormatException('伙伴数据版本或记录无法读取'),
      };
      final days = <String>{};
      final memories = <String, AmuMemory>{};
      for (final day in pets) {
        final parsed = day is String
            ? DateTime.tryParse('${day}T00:00:00Z')
            : null;
        if (parsed == null || _day(parsed) != day || !days.add(day)) {
          throw const FormatException('相伴日期无法读取');
        }
      }
      for (final entry in entries) {
        final memory = AmuMemory._read(entry, legacyFocus: version == 1);
        if (memories.containsKey(memory.sessionId)) {
          throw const FormatException('练习记录重复');
        }
        memories[memory.sessionId] = memory;
      }
      return _Journal(name: name.trim(), pets: days, memories: memories);
    }
    throw const FormatException('伙伴数据无法读取');
  }
}
