// Local iPhone review entry point. Uses the normal launch, consent,
// repositories and audio service. Never runs in the production entry point.
import 'dart:async';
import 'dart:io';
import 'dart:ui' show FrameTiming;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/core/audio/healing_audio_handler.dart';
import 'package:healing_tabs/core/compliance/privacy_consent.dart';
import 'package:healing_tabs/core/storage/key_value_store.dart';
import 'package:healing_tabs/features/island/island_catalog.dart';
import 'package:healing_tabs/features/root_shell/root_shell_controller.dart';
import 'package:healing_tabs/main.dart' as app;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  if (kProfileMode) _Sample().start();
  await app.main();
  if (kProfileMode) {
    final request = File(
      '${Directory.systemTemp.path}/yunyao-audio-smoke.once',
    );
    if (await request.exists()) {
      await request.delete();
      unawaited(_samplePlayback());
    }
  }
}

// Explicit device QA launch only. Never bypass consent or override a
// manually selected sound. Stop the trial automatically after two loops.
Future<void> _samplePlayback() async {
  for (var i = 0; i < 25; i++) {
    await Future<void>.delayed(const Duration(seconds: 1));
    if (!Get.isRegistered<RootShellController>() ||
        !Get.isRegistered<AppAudioCoordinator>()) {
      continue;
    }
    final audio = Get.find<AppAudioCoordinator>();
    await Future<void>.delayed(const Duration(seconds: 2));
    if (!Get.isRegistered<RootShellController>() ||
        audio.activeOwner.value != AppAudioOwner.none ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    if (!await PrivacyConsent.hasConsented(Get.find<KeyValueStore>())) return;
    final scene = IslandCatalog.byId['yunyao_v2_umbrella']!;
    try {
      await audio.playHomeScene(
        scene.id,
        scene.soundAsset,
        title: scene.title,
        subtitle: IslandCatalog.series(scene),
        coverImageAsset: scene.backgroundAsset,
        initialGain: .35,
      );
      final version = audio.sourceVersion;
      await Future<void>.delayed(const Duration(minutes: 2));
      if (audio.sourceVersion == version &&
          audio.activeContentId.value == scene.id) {
        await audio.stopSystemMedia();
      }
    } catch (_) {
      debugPrint('Device playback check did not complete');
    }
    return;
  }
}

/// Only aggregate rendering costs and audio-engine counters are written to
/// the app's own temporary directory. No track names, user data or uploads.
/// Finite observation avoids keeping the phone awake during longer sessions.
class _Sample with WidgetsBindingObserver {
  final _binding = WidgetsBinding.instance;
  final _watch = Stopwatch();
  final _rows = <FrameTiming>[];
  final _out = File('${Directory.systemTemp.path}/yunyao-frame-sample.log');
  late final Timer _timer;
  Future<void> _write = Future.value();
  bool _closed = false;
  int _budget = 16667;

  void start() {
    _watch.start();
    _binding.addObserver(this);
    _binding.addTimingsCallback(_collect);
    final hz = _binding.platformDispatcher.views.first.display.refreshRate;
    if (hz > 0) _budget = (1000000 / hz).round();
    _emit('budgetUs=$_budget', reset: true);
    _timer = Timer.periodic(const Duration(seconds: 3), (_) {
      if (_watch.elapsed.inMinutes >= 5) {
        _binding.removeTimingsCallback(_collect);
        _binding.removeObserver(this);
        _timer.cancel();
        _closed = true;
      }
      _flush(_closed ? 'end' : 'tick');
    });
  }

  void _collect(List<FrameTiming> timings) => _rows.addAll(timings);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) =>
      _flush(state.name);

  void _flush(String event) {
    String summary(List<int> values) {
      values.sort();
      return '${values[(values.length * .95).ceil() - 1]}/${values.last}';
    }

    final now = _watch.elapsedMilliseconds;
    final frames = _rows.length;
    final details = _rows.isEmpty
        ? ''
        : ' ui95/max=${summary(_rows.map((f) => f.buildDuration.inMicroseconds).toList())}'
              ' raster95/max=${summary(_rows.map((f) => f.rasterDuration.inMicroseconds).toList())}'
              ' over=${_rows.where((f) => f.buildDuration.inMicroseconds > _budget || f.rasterDuration.inMicroseconds > _budget).length}';
    _rows.clear();
    final line = '$now $event frames=$frames$details';
    if (!Get.isRegistered<AppAudioCoordinator>()) {
      _emit(line);
      return;
    }
    final session = Get.find<AppAudioCoordinator>();
    final published =
        Get.isRegistered<HealingAudioHandler>() &&
        Get.find<HealingAudioHandler>().playbackState.value.playing;
    final hasArt =
        Get.isRegistered<HealingAudioHandler>() &&
        Get.find<HealingAudioHandler>().mediaItem.value?.artUri != null;
    final audio =
        ' art=$hasArt source=${session.sourceVersion} active=${session.isPlaying.value} media=$published';
    if (!session.isPlaying.value) {
      if (frames > 0 || event != 'tick') _emit('$line$audio');
      return;
    }
    final version = session.sourceVersion;
    unawaited(
      session.position
          .then((position) {
            if (version == session.sourceVersion) {
              _emit('$line$audio positionMs=${position.inMilliseconds}');
            }
          })
          .catchError((Object _) {
            _emit('$line$audio position unavailable');
          }),
    );
  }

  void _emit(String line, {bool reset = false}) {
    _write = _write
        .then((_) async {
          await _out.writeAsString(
            '$line\n',
            mode: reset ? FileMode.write : FileMode.append,
          );
        })
        .catchError((Object _) {
          debugPrint('Frame sample unavailable');
        });
  }
}
