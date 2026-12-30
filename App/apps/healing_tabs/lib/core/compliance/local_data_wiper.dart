import 'dart:async';

import '../storage/key_value_store.dart';
import 'privacy_consent.dart';

/// 清除本机云遥相关持久化数据（账号、睡眠、收藏、健康授权标记、播放窗、设置、同意）。
abstract final class LocalDataWiper {
  static const keys = <String>[
    'local_account_v1',
    'island_first_day_v1',
    'island_clock_v1',
    'island_nature_v1',
    'island_amu_v1',
    'sleep_active_session_v1',
    'sleep_history_v1',
    'sound_favorites_v1',
    'island_recent_sounds_v1',
    'device_paired_v1',
    'device_bound_v1',
    'device_metrics_v1',
    'meditation_hr_records_v1',
    'night_hr_series_v1',
    'meditation_playback_windows_v1',
    'health_auth_requested_v1',
    'ring_to_health_migrated_v1',
    'settings_guest_v1',
    'settings_notify_v1',
    PrivacyConsent.storeKey,
  ];

  // A pending growth write must finish before deletion, otherwise it could
  // restore a previous account's journal after the key has been removed.
  static final _pending = Expando<Future<void>>();

  static Future<T> synchronized<T>(
    KeyValueStore store,
    Future<T> Function() action,
  ) async {
    final previous = _pending[store];
    final done = Completer<void>();
    _pending[store] = done.future;
    try {
      if (previous != null) await previous;
      return await action();
    } finally {
      if (_pending[store] == done.future) _pending[store] = null;
      done.complete();
    }
  }

  static Future<void> wipeAll(KeyValueStore store) =>
      synchronized(store, () async {
        for (final key in keys) {
          await store.remove(key);
        }
      });
}
