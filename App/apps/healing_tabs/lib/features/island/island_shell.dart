import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/assets/healing_assets.dart';
import '../../core/audio/app_audio_coordinator.dart';
import '../../core/compliance/local_data_wiper.dart';
import '../../core/haptics/healing_haptics.dart';
import '../../core/storage/key_value_store.dart';
import '../../core/widgets/island_press.dart';
import '../../data/sound_shelf.dart';
import '../../domain/services/sound_audio_player.dart';
import '../breath/island_breath.dart';
import '../focus/widgets/focus_start_sheet.dart';
import '../navigation/app_navigation.dart';
import '../root_shell/root_shell_controller.dart';
import '../sleep_session/widgets/sleep_history_sheet.dart';
import '../tabs/device/device_tab_page.dart';
import '../tabs/home/home_scene_catalog.dart';
import '../tabs/meditation/meditation_tab_page.dart';
import '../tabs/sleep/sleep_tab_page.dart';
import 'amu_growth.dart';
import 'amu_journal.dart';
import 'island_catalog.dart';
import 'island_companion.dart';
import 'island_dock.dart';
import 'island_home.dart';
import 'island_icons.dart';
import 'island_landscape.dart';
import 'island_library.dart';
import 'island_sounds.dart';
import 'island_time.dart';
import 'nature_player.dart';
import 'nature_score.dart';
import 'nature_weather.dart';

class IslandShell extends StatefulWidget {
  const IslandShell({super.key});

  static bool get enabled =>
      defaultTargetPlatform == TargetPlatform.iOS &&
      const bool.fromEnvironment('YUNYAO_ISLAND', defaultValue: true);

  // Use the existing splash interval without blocking consent or navigation.
  static Future<void> warmStart(BuildContext context) async {
    if (!enabled) return;
    await precacheImage(
      IslandLandscape.initialImage,
      context,
      onError: (_, _) {},
    );
    if (!context.mounted ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    await precacheImage(
      albumProvider(IslandCatalog.albums.first),
      context,
      onError: (_, _) {},
    );
  }

  @override
  State<IslandShell> createState() => _IslandShellState();
}

class _IslandShellState extends State<IslandShell> with WidgetsBindingObserver {
  final _store = Get.find<KeyValueStore>();
  late final _growth = AmuGrowth(_store);
  late final _shelf = IslandShelf(SoundShelf(_store));
  final _audio = Get.find<AppAudioCoordinator>();
  final _root = Get.find<RootShellController>();
  static const _clockKey = 'island_clock_v1';
  static const _firstDayKey = 'island_first_day_v1';

  int _tab = 0;
  bool _soundsMounted = false;
  bool _calm = false, _busy = false, _forest = false;
  IslandTime _saved = (minute: IslandPeriod.morning.anchor, automatic: false);
  IslandTime? _draft;
  bool _scrubbing = false;
  DateTime _first = DateTime.now();
  String? _chosen;
  final _score = NatureScore.presets[1].obs;
  NatureScore _audible = NatureScore.presets[1];
  bool _immersive = false, _edited = false;

  bool get _natureSession =>
      _audio.activeContentId.value == NatureScore.id &&
      _audio.activeOwner.value == AppAudioOwner.homeScene;
  Timer? _timer;
  late final Worker _legacy;
  bool _changed = false;
  IslandTime get _clock => _draft ?? _saved;
  IslandPeriod get _period => IslandPeriod.at(_clock.minute);

  // Count local dates rather than elapsed 24-hour periods across DST.
  DateTime _date(DateTime t) => DateTime.utc(t.year, t.month, t.day);
  int get _days =>
      math.max(1, _date(DateTime.now()).difference(_date(_first)).inDays + 1);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _audio.beforeHomeResume = _prepareResume;
    _legacy = ever(_root.activeTab, (tab) {
      if (tab == HealingRootTab.home) _select(0);
      if (tab == HealingRootTab.device) _select(2);
    });
    unawaited(_load());
    _growth.addListener(_growthChanged);
    unawaited(
      _growth.load().catchError((Object _) {
        if (mounted) _notice('暂时无法读取伙伴记录，原有记录会保留');
      }),
    );
    _tick();
  }

  void _growthChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    try {
      final mix = NatureScore.decode(await _store.getString(NatureScore.key));
      if (!mounted) return;
      if (!_edited) _score.value = _audible = mix;
      final clock = await _store.getString(_clockKey);
      final first = DateTime.tryParse(
        await _store.getString(_firstDayKey) ?? '',
      );
      if (!mounted) return;
      setState(() {
        if (first != null) _first = first;
        if (!_changed && clock != null) {
          final saved = int.tryParse(clock);
          if (clock == 'auto') {
            _saved = (minute: localMinutes(), automatic: true);
          }
          if (saved != null && saved >= 0 && saved < 1440) {
            _saved = (minute: saved, automatic: false);
          }
        }
      });
      _tick();
      if (first == null) {
        await _store.setString(_firstDayKey, _first.toIso8601String());
      }
    } catch (_) {
      if (mounted) _notice('暂时无法读取偏好，仍可在本次使用中切换时光');
    }
  }

  void _tick() {
    _timer?.cancel();
    final now = DateTime.now();
    final next = _saved.automatic
        ? DateTime(now.year, now.month, now.day, now.hour, now.minute + 1)
        : DateTime(now.year, now.month, now.day + 1);
    _timer = Timer(next.difference(now), _updateClock);
  }

  void _updateClock() {
    if (!mounted) return;
    setState(() {
      if (_saved.automatic) _saved = (minute: localMinutes(), automatic: true);
    });
    _tick();
    _syncNature();
  }

  @override
  void didHaveMemoryPressure() {
    if (_soundsMounted && _tab != 1) setState(() => _soundsMounted = false);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _updateClock();
    } else {
      _timer?.cancel();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_audio.beforeHomeResume == _prepareResume) {
      _audio.beforeHomeResume = null;
    }
    _legacy.dispose();
    _shelf.dispose();
    _growth.dispose();
    _timer?.cancel();
    super.dispose();
  }

  final _libraryMessenger = GlobalKey<ScaffoldMessengerState>();

  void _notice(String message) {
    final messenger =
        _libraryMessenger.currentState ?? ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _time() async {
    _changed = true;
    setState(() => _draft = _saved);
    final result = await pickIslandTime(context, _saved, (value) {
      if (!mounted) return;
      setState(() {
        _scrubbing = !IslandPeriod.values.any((p) => p.anchor == value.minute);
        _draft = value;
      });
      _syncNature();
    });
    if (!mounted) return;
    setState(() {
      _draft = null;
      _scrubbing = false;
      if (result != null) {
        _saved = result.automatic
            ? (minute: localMinutes(), automatic: true)
            : result;
        _forest = false;
      }
    });
    _tick();
    _syncNature();
    if (result == null) return;
    try {
      await _store.setString(
        _clockKey,
        result.automatic ? 'auto' : result.minute.toString(),
      );
    } catch (_) {
      if (mounted) _notice('时光已切换，本次选择未能保存');
    }
  }

  void _select(int value) {
    if (value == _tab) return;
    HealingHaptics.selection();
    if (value != 0) unawaited(_refreshShelf());
    setState(() {
      _tab = value;
      if (value == 1) _soundsMounted = true;
    });
  }

  HomeScene _scene(String? current) {
    final fallback = IslandPeriod.at(_saved.minute) == IslandPeriod.night
        ? 'lakeside_moon'
        : 'mountain_cloud_sea';
    final id = IslandCatalog.byId.containsKey(current)
        ? current
        : _chosen ?? fallback;
    return IslandCatalog.byId[id]!;
  }

  Future<void> _listen(HomeScene scene) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _chosen = scene.id;
      _forest = scene.id == 'morning_forest' && _period == IslandPeriod.morning;
    });
    try {
      if (_audio.activeContentId.value == scene.id) {
        if (_audio.isPlaying.value) {
          await _audio.pause();
        } else {
          await _audio.resume();
        }
      } else {
        await _audio.playHomeScene(
          scene.id,
          scene.soundAsset,
          title: scene.title,
          subtitle: IslandCatalog.series(scene),
          coverImageAsset: scene.backgroundAsset,
        );
      }
      if (mounted && _audio.isHomeScenePlaying(scene.id)) {
        unawaited(
          _shelf.remember(scene).catchError((Object _) {
            if (mounted) _notice('声音已播放，最近记录未能保存');
          }),
        );
      }
    } catch (_) {
      if (mounted) _notice('声音暂时无法播放，轻点重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _openNature({bool start = false}) {
    if (_busy) return;
    setState(() {
      _immersive = true;
      _calm = _forest = false;
      _tab = 0;
    });
    if (start && !_audio.isHomeScenePlaying(NatureScore.id)) _toggleNature();
  }

  Future<void> _applyLevels() {
    final levels = _score.value.at(_clock.minute);
    return _audio.setNatureLevels(
      wind: levels.wind,
      rain: levels.rain,
      stream: levels.stream,
    );
  }

  String get _natureCover {
    final image = const [
      'day',
      'noon',
      'dusk',
      'night',
    ][IslandPeriod.at(_saved.minute).index];
    return 'assets/images/island/$image.png';
  }

  // System controls and the app share one resume path. A paused, fully
  // muted mix must restore its last audible fader values before play().
  Future<void> _prepareResume() async {
    if (!mounted || !_natureSession) return;
    if (_score.value.quiet) _score.value = _audible;
    _publishMix();
    await _applyLevels();
  }

  void _publishMix() {
    if (!_natureSession) return;
    // Keep the last audible name when the three faders are at zero.
    // Do not publish a new artwork for each step of a light preview.
    _audio.nowPlayingTitle.value = _audible.title;
    _audio.nowPlayingCover.value = _natureCover;
  }

  void _syncNature() {
    if (!_natureSession) return;
    _publishMix();
    unawaited(
      _applyLevels().catchError((Object _) {
        if (mounted) _notice('声景调节暂时不可用');
      }),
    );
  }

  void _mix(NatureScore score) {
    _edited = true;
    _score.value = score;
    if (!score.quiet) _audible = score;
    _syncNature();
  }

  Future<void> _commitMix() async {
    final score = _score.value;
    if (score.quiet) {
      if (_audio.isHomeScenePlaying(NatureScore.id)) await _toggleNature();
      return;
    }
    try {
      await LocalDataWiper.synchronized(
        _store,
        () => _store.setString(NatureScore.key, score.encode()),
      );
    } catch (_) {
      if (mounted) _notice('本次混音未能保存，仍可继续聆听');
    }
  }

  Future<void> _toggleNature() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_audio.isHomeScenePlaying(NatureScore.id)) {
        await _audio.pause();
      } else {
        if (_natureSession) {
          await _audio.resume();
        } else {
          if (_score.value.quiet) _score.value = _audible;
          await _applyLevels();
          if (!mounted) return;
          await _audio.playHomeScene(
            NatureScore.id,
            NatureMixer.asset,
            title: _audible.title,
            subtitle: '自然声景',
            coverImageAsset: _natureCover,
          );
          // A fader may have moved while the local decoders were starting.
          if (mounted && _natureSession) {
            _publishMix();
            await _applyLevels();
            if (_score.value.quiet) await _audio.pause();
          }
        }
      }
    } catch (_) {
      if (mounted) _notice('自然声景暂时无法播放，轻点重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _tool(IslandGlyph glyph) {
    switch (glyph) {
      case IslandGlyph.focus:
        showFocusStartSheet(
          context,
          soundId: _natureSession
              ? NatureScore.id
              : _scene(_audio.activeContentId.value).id,
          initialMinutes: 25,
          onFocusEnd: _onFocusEnd,
          onBreathe: (muted) => _breathe(fromFocus: true, muted: muted),
        );
      case IslandGlyph.breath:
        _breathe();
      case IslandGlyph.meditate:
        openMeditationPractice(5);
      case IslandGlyph.sleep:
        openSleepMonitoring();
      default:
        break;
    }
  }

  Future<void> _onFocusEnd({
    required String sessionId,
    required int seconds,
    required bool completed,
  }) async {
    if (!mounted || seconds <= 0) return;
    AmuMemory? entry;
    try {
      entry = await _growth.recordFocus(
        sessionId: sessionId,
        seconds: seconds,
        completed: completed,
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('专注记录暂时没能保存'),
          action: SnackBarAction(
            label: '重试',
            onPressed: () => _onFocusEnd(
              sessionId: sessionId,
              seconds: seconds,
              completed: completed,
            ),
          ),
        ),
      );
      return;
    }
    if (!mounted || entry == null || ModalRoute.isCurrentOf(context) == false) {
      return;
    }
    if (!completed) {
      _notice(entry.dew == 0 ? '这段专注已记在共同回忆里' : '专注已记录，收下 ${entry.dew} 滴露珠');
      return;
    }
    _updateClock();
    await _partner(welcome: entry);
  }

  Future<void> _breathe({bool fromFocus = false, bool muted = false}) =>
      showIslandBreath(
        context,
        period: _period,
        growth: _growth,
        fromFocus: fromFocus,
        muted: muted,
      );

  Future<void> _partner({AmuMemory? welcome}) => showIslandCompanion(
    context,
    period: _period,
    growth: _growth,
    welcome: welcome,
    days: _days,
    onBreathe: _breathe,
  );
  Future<void> _refreshShelf() async {
    try {
      await _shelf.load();
    } catch (_) {
      if (mounted) _notice('暂时无法读取声音收藏');
    }
  }

  Future<void> _like(HomeScene scene) async {
    try {
      await _shelf.toggle(scene);
      if (mounted) HealingHaptics.selection();
    } catch (_) {
      if (mounted) _notice('收藏未能保存，请重试');
    }
  }

  void _showLibrary([IslandAlbum? album]) {
    unawaited(_refreshShelf());
    showIslandLibrary(
      context,
      shelf: _shelf,
      messenger: _libraryMessenger,
      onSelect: _listen,
      onLike: _like,
      album: album,
    );
  }

  void _legacyPage(HealingRootTab tab) {
    Navigator.of(context).push(
      CupertinoPageRoute<void>(
        builder: (_) {
          final page = switch (tab) {
            HealingRootTab.device => DeviceTabPage(
              activeTab: tab,
              onTabSelected: _root.requestTab,
            ),
            HealingRootTab.sleep => SleepTabPage(
              activeTab: tab,
              onTabSelected: _root.requestTab,
            ),
            _ => MeditationTabPage(
              activeTab: tab,
              onTabSelected: _root.requestTab,
            ),
          };
          return Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [
                page,
                Positioned(
                  left: 20,
                  bottom: math.max(
                    24,
                    MediaQuery.viewPaddingOf(context).bottom,
                  ),
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.chevron_left),
                    label: const Text('返回足迹'),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _footprints(double inset) {
    const ink = Color(0xff1c3542);
    const muted = Color(0xff516473);
    final next = _growth.nextDew;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final large = MediaQuery.textScalerOf(context).scale(16) > 22;
    final night = _period == IslandPeriod.night;
    void journal() => showAmuJournal(context, _growth);

    Widget itinerary(
      IconData icon,
      String label,
      VoidCallback tap, {
      String? detail,
    }) {
      return IslandPress(
        label: detail == null ? label : '$label，$detail',
        onTap: tap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(15, 11, 12, 11),
          child: Row(
            children: [
              CircleAvatar(
                radius: 19,
                backgroundColor: const Color(0xffe8f1f2),
                child: Icon(icon, color: const Color(0xff3b6668), size: 20),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (detail != null)
                      Text(
                        detail,
                        style: const TextStyle(
                          color: muted,
                          fontSize: 13,
                          height: 1.6,
                        ),
                      ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: muted, size: 21),
            ],
          ),
        ),
      );
    }

    Widget group(List<Widget> rows) => DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xeaffffff),
        borderRadius: BorderRadius.circular(23),
      ),
      child: Column(children: rows),
    );

    Widget stat(int value, String label) => Expanded(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$value',
              style: const TextStyle(
                color: ink,
                fontSize: 26,
                fontWeight: FontWeight.w500,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: muted, fontSize: 13),
          ),
        ],
      ),
    );

    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xffd8e7ee), Color(0xffeef4f5), Color(0xfffaf7f2)],
        ),
      ),
      child: ListView(
        key: const PageStorageKey('journal-scroll'),
        padding: EdgeInsets.fromLTRB(
          20,
          math.max(60, MediaQuery.paddingOf(context).top + 10),
          20,
          inset + 24,
        ),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '足迹',
                  style: TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w600,
                    color: ink,
                    letterSpacing: 1,
                  ),
                ),
              ),
              const IslandPress(
                label: '我的与设置',
                onTap: openMePage,
                child: SizedBox.square(
                  dimension: 48,
                  child: Icon(Icons.tune_rounded, color: ink),
                ),
              ),
              IslandPress(
                label: '我的伙伴${_growth.name}',
                onTap: _partner,
                child: const SizedBox.square(
                  dimension: 48,
                  child: Center(child: IslandIcon(IslandGlyph.tail, size: 40)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          IslandPress(
            label: '相伴第 $_days 天，${_growth.stage}，露珠与成长，${_growth.dew} 滴',
            onTap: journal,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(25),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(
                      'assets/images/island/${night ? 'amu-sleep' : 'amu'}.png',
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, .05),
                      cacheWidth: 980,
                    ),
                  ),
                  const Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Color(0xdc112637),
                            Color(0x78162f40),
                            Color(0x00102638),
                          ],
                          stops: [0, .5, .8],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 24, 18, 23),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '与${_growth.name} · ${_growth.stage}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '相伴第 $_days 天',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 23,
                            fontWeight: FontWeight.w600,
                            letterSpacing: .5,
                          ),
                        ),
                        const SizedBox(height: 36),
                        const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '露珠与成长',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            Icon(
                              Icons.chevron_right_rounded,
                              color: Colors.white,
                              size: 18,
                            ),
                          ],
                        ),
                        const SizedBox(height: 9),
                        FractionallySizedBox(
                          widthFactor: .44,
                          child: TweenAnimationBuilder<double>(
                            duration: reduce
                                ? Duration.zero
                                : const Duration(milliseconds: 750),
                            curve: Curves.easeOutCubic,
                            tween: Tween(
                              begin: 0.0,
                              end: next == null ? 1 : _growth.dew / next,
                            ),
                            builder: (_, v, child) => LinearProgressIndicator(
                              value: v,
                              backgroundColor: Colors.white30,
                              color: Colors.white,
                              minHeight: 4,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                        const SizedBox(height: 7),
                        Text(
                          next == null ? '已集齐岛上风景' : '${_growth.dew} / $next 滴',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 9),
          IslandPress(
            label:
                '累计专注 ${_growth.focusSeconds ~/ 60} 分钟，呼吸 ${_growth.breathRounds} 轮，${_growth.dew} 滴露珠，查看共同回忆',
            onTap: () => showAmuJournal(context, _growth, memories: true),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Row(
                children: [
                  stat(_growth.focusSeconds ~/ 60, large ? '分钟' : '专注分钟'),
                  stat(_growth.breathRounds, large ? '呼吸' : '呼吸轮数'),
                  stat(_growth.dew, large ? '露珠' : '收集露珠'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 11),
          group([
            itinerary(
              Icons.eco_outlined,
              '共同回忆',
              () => showAmuJournal(context, _growth, memories: true),
              detail: _growth.memoryCount == 0
                  ? '一起呼吸，留下第一段回忆'
                  : _growth.memorySummary,
            ),
            ListenableBuilder(
              listenable: _shelf,
              builder: (_, child) => itinerary(
                Icons.headphones_rounded,
                '声音库与收藏',
                _showLibrary,
                detail: _shelf.recent.isEmpty
                    ? null
                    : '最近听过 · ${_shelf.recent.first.title}',
              ),
            ),
            itinerary(
              Icons.favorite_border_rounded,
              '休息与健康',
              () => _legacyPage(HealingRootTab.device),
            ),
            itinerary(
              Icons.nights_stay_outlined,
              '伴睡记录',
              () => showSleepHistorySheet(context),
            ),
          ]),
          const SizedBox(height: 16),
          group([
            itinerary(
              Icons.bedtime_outlined,
              '助眠内容',
              () => _legacyPage(HealingRootTab.sleep),
            ),
            itinerary(
              Icons.spa_outlined,
              '冥想内容',
              () => _legacyPage(HealingRootTab.meditation),
            ),
          ]),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final bottom = math.max(
      MediaQuery.viewPaddingOf(context).bottom,
      math.max(24.0, size.height * .035),
    );
    final dockHeight = (size.height * .08).clamp(59.0, 70.0);
    final inset = bottom + dockHeight;
    final showDock = !_immersive && !_calm && _draft == null;
    final reduce = MediaQuery.disableAnimationsOf(context);
    final visible = ModalRoute.isCurrentOf(context) ?? true;
    final minute = _clock.minute;
    return PopScope(
      canPop: !_immersive,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _immersive) setState(() => _immersive = false);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: _tab == 0
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: Scaffold(
          backgroundColor: const Color(0xff10273e),
          body: Stack(
            fit: StackFit.expand,
            children: [
              Offstage(
                offstage: _tab != 0,
                child: IslandLandscape(
                  dew: _growth.dew,
                  minutes: minute,
                  scrubbing: _scrubbing,
                  forest:
                      _forest &&
                      _draft == null &&
                      _period == IslandPeriod.morning,
                  visible: _tab == 0 && (visible || _draft != null),
                ),
              ),
              if (_tab == 0)
                Obx(
                  () => NatureWeather(
                    mix: _audio.isHomeScenePlaying(NatureScore.id)
                        ? _score.value.at(minute)
                        : null,
                    minute: minute,
                    visible: visible || _draft != null,
                  ),
                ),
              if (_immersive)
                Obx(
                  () => NaturePlayer(
                    minute: minute,
                    score: _score.value,
                    playing: _audio.isHomeScenePlaying(NatureScore.id),
                    busy: _busy,
                    preview: _draft != null,
                    onChange: _mix,
                    onCommit: _commitMix,
                    onTime: _time,
                    onClose: () => setState(() => _immersive = false),
                    onPlay: _toggleNature,
                  ),
                ),
              if (_tab == 0 && !_immersive)
                Obx(() {
                  final nature = _natureSession;
                  final current = _audio.activeContentId.value;
                  final scene = _scene(current);
                  final external =
                      _audio.hasPlayerSession &&
                      !IslandCatalog.byId.containsKey(current);
                  return IslandHome(
                    companionName: _growth.name,
                    period: _period,
                    days: _days,
                    track: nature
                        ? _score.value.title
                        : external
                        ? (_audio.nowPlayingTitle.value ?? '正在播放')
                        : scene.title,
                    playing: _audio.isPlaying.value,
                    busy: _busy,
                    dockInset: inset,
                    calm: _calm,
                    preview: _draft != null,
                    forest: _forest && _period == IslandPeriod.morning,
                    onTime: _time,
                    onCalm: () => setState(() => _calm = !_calm),
                    onPartner: _partner,
                    onSound: nature
                        ? _openNature
                        : external
                        ? openNowPlayingPlayer
                        : () => _select(1),
                    onPlay: nature
                        ? _toggleNature
                        : external
                        ? _audio.togglePlayerPlayPause
                        : () => _listen(scene),
                    onTool: _tool,
                  );
                }),
              // Lazy on the first visit. Keep the settled page alive without
              // ticking, hit testing or exposing it to VoiceOver while hidden.
              if (_soundsMounted)
                Visibility(
                  key: const ValueKey('sound-tab'),
                  visible: _tab == 1,
                  maintainState: true,
                  child: Obx(
                    () => IslandSounds(
                      period: _period,
                      onNature: () => _openNature(start: true),
                      companionName: _growth.name,
                      bottomInset: inset,
                      playingId: _audio.isPlaying.value
                          ? _audio.activeContentId.value
                          : null,
                      onSelect: _listen,
                      shelf: _shelf,
                      onLike: _like,
                      onLibrary: _showLibrary,
                      onCompanion: _partner,
                    ),
                  ),
                ),
              if (_tab == 2) _footprints(inset),
              if (!_immersive)
                Positioned(
                  bottom: bottom,
                  left: size.width * .04,
                  right: size.width * .04,
                  height: dockHeight,
                  child: IgnorePointer(
                    ignoring: !showDock,
                    child: AnimatedOpacity(
                      duration: reduce
                          ? Duration.zero
                          : const Duration(milliseconds: 340),
                      opacity: showDock ? 1 : 0,
                      child: IslandDock(index: _tab, onChanged: _select),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
