import 'dart:convert';

import '../core/compliance/local_data_wiper.dart';
import '../core/storage/key_value_store.dart';

/// Island and classic players share the same ordered list of favourite IDs.
/// Preserve any remote IDs even when the offline catalogue cannot show them.
class SoundShelf {
  SoundShelf(this.store);
  final KeyValueStore store;
  static const _favorites = 'sound_favorites_v1';
  static const _recent = 'island_recent_sounds_v1';

  Future<Set<String>> _read(String key) async {
    final raw = await store.getString(key);
    if (raw == null || raw.isEmpty) return {};
    return (jsonDecode(raw) as List).whereType<String>().toSet();
  }

  Future<Set<String>> favorites() => _read(_favorites);
  Future<Set<String>> recent() => _read(_recent);

  Future<Set<String>> toggle(String id) =>
      LocalDataWiper.synchronized(store, () async {
        final ids = await favorites();
        if (!ids.remove(id)) ids.add(id);
        await store.setString(_favorites, jsonEncode(ids.toList()));
        return ids;
      });

  Future<Set<String>> addAll(Iterable<String> newIds) =>
      LocalDataWiper.synchronized(store, () async {
        final ids = await favorites()
          ..addAll(newIds);
        await store.setString(_favorites, jsonEncode(ids.toList()));
        return ids;
      });

  Future<Set<String>> remember(String id) =>
      LocalDataWiper.synchronized(store, () async {
        final ids = await recent()
          ..remove(id);
        final next = {id, ...ids.take(19)};
        await store.setString(_recent, jsonEncode(next.toList()));
        return next;
      });
}
