import 'package:shared_preferences/shared_preferences.dart';

import 'key_value_store.dart';

class SharedPreferencesKeyValueStore implements KeyValueStore {
  SharedPreferencesKeyValueStore(this._prefs);

  final SharedPreferences _prefs;

  static Future<SharedPreferencesKeyValueStore> create() async {
    final prefs = await SharedPreferences.getInstance();
    return SharedPreferencesKeyValueStore(prefs);
  }

  @override
  Future<void> setString(String key, String value) async {
    await _persist(() => _prefs.setString(key, value));
  }

  @override
  Future<String?> getString(String key) async => _prefs.getString(key);

  @override
  Future<void> remove(String key) async {
    await _persist(() => _prefs.remove(key));
  }

  Future<void> _persist(Future<bool> Function() write) async {
    try {
      if (!await write()) throw StateError('本机数据未能保存');
    } catch (_) {
      // The plugin updates its in-memory cache *before* the platform write.
      // A retry must not mistake an uncommitted reward for a saved one.
      await _prefs.reload();
      rethrow;
    }
  }
}
