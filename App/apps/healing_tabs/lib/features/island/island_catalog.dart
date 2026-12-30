import 'package:flutter/foundation.dart';

import '../../data/sound_catalog_data.dart';
import '../../data/sound_shelf.dart';
import '../../domain/models/sound_asset.dart';
import '../../domain/models/sound_playback_source.dart';
import '../tabs/home/home_scene_catalog.dart';

class IslandAlbum {
  const IslandAlbum(
    this.name,
    this.group,
    this.line,
    this.cover,
    this.cuts,
    this.classics,
  );

  final String name, group, line, cover;
  final List<String> cuts, classics;
  List<HomeScene> get tracks => [
    for (final id in cuts) IslandCatalog.byId['yunyao_$id']!,
  ];

  List<HomeScene> get featured {
    final entries = tracks;
    return [
      entries.first,
      IslandCatalog.byId[classics.first]!,
      ...entries.skip(1),
      IslandCatalog.byId[classics.last]!,
    ];
  }
}

abstract final class IslandCatalog {
  static const albums = [
    IslandAlbum(
      '寻野',
      '自然',
      '走进第一声鸟鸣里',
      'nature_jungle',
      ['dawn', 'moss', 'cape', 'snow'],
      ['forest_stream', 'morning_forest'],
    ),
    IslandAlbum(
      '独处',
      '专注',
      '把窗外的世界调低一点',
      'transport_inside-a-train',
      ['pages', 'train', 'hearth', 'stacks'],
      ['quiet_mountain_path', 'snow_mountain'],
    ),
    IslandAlbum(
      '留白',
      '冥想',
      '像水一样，慢下来',
      'places_underwater',
      ['chimes', 'oars', 'whale', 'dew'],
      ['mountain_cloud_sea', 'cherry_valley'],
    ),
    IslandAlbum(
      '晚安',
      '助眠',
      '今夜，住进一场小雨',
      'rain_rain-on-tent',
      ['tent', 'pond', 'tide', 'purr'],
      ['lakeside_moon', 'sunset_beach'],
    ),
    IslandAlbum(
      '田野',
      '自然',
      '沿着田埂去看早春',
      'animals_sheep',
      ['v2_orchard', 'v2_farm', 'v2_pasture', 'v2_ford'],
      ['morning_forest', 'cherry_valley'],
    ),
    IslandAlbum(
      '听雨',
      '专注',
      '同一场雨，四处落脚',
      'rain_rain-on-umbrella',
      ['v2_umbrella', 'v2_canopy', 'v2_storm', 'v2_shower'],
      ['forest_stream', 'quiet_mountain_path'],
    ),
    IslandAlbum(
      '远行',
      '旅途',
      '从站台到海的另一边',
      'transport_sailboat',
      ['v2_platform', 'v2_coast', 'v2_sails', 'v2_reef'],
      ['sunset_beach', 'mountain_cloud_sea'],
    ),
    IslandAlbum(
      '小憩',
      '午休',
      '给午后留一壶茶的时间',
      'things_boiling-water',
      ['v2_kettle', 'v2_porch', 'v2_pendulum', 'v2_embers'],
      ['cherry_valley', 'morning_forest'],
    ),
    IslandAlbum(
      '入山',
      '冥想',
      '循着水声走进山里',
      'nature_waterfall',
      ['v2_gravel', 'v2_grove', 'v2_falls', 'v2_ridge'],
      ['quiet_mountain_path', 'snow_mountain'],
    ),
    IslandAlbum(
      '暮野',
      '助眠',
      '等最后一盏灯熄灭',
      'places_night-village',
      ['v2_dusk', 'v2_lantern', 'v2_owl', 'v2_stars'],
      ['lakeside_moon', 'sunset_beach'],
    ),
  ];
  static final groups = albums
      .map((album) => album.group)
      .toSet()
      .toList(growable: false);
  static final _offline = kLaunchSoundCatalog.where(
    (a) => a.isFree && a.playback.kind == SoundSourceKind.bundled,
  );
  static final Map<String, SoundAsset> assets = {
    for (final a in [...HomeSceneCatalog.soundAssets, ..._offline]) a.id: a,
  };
  static final byId = <String, HomeScene>{
    for (final scene in HomeSceneCatalog.scenes) scene.id: scene,
    for (final a in _offline)
      a.id: HomeScene(
        id: a.id,
        title: a.title.split(' · ').last,
        copy: a.id.startsWith('moodist_') ? a.tags.last : a.subtitle,
        soundAsset: a.playback.path,
        backgroundAsset: switch (a.id) {
          'valley_rain' =>
            'assets/images/sound/cover_art/moodist_nature_jungle.png',
          'pine_forest' => 'assets/images/island/forest.png',
          _ => 'assets/images/sound/cover_art/${a.id}.png',
        },
      ),
  };

  static String series(HomeScene scene) {
    return _index[scene.id]?.name ??
        (scene.id.startsWith('moodist_') ? scene.copy : '松岛经典');
  }

  static final _index = {
    for (final album in albums)
      for (final entry in album.cuts) 'yunyao_$entry': album,
  };

  static bool matches(HomeScene scene, String term) {
    if (term.isEmpty) return true;
    final album = _index[scene.id];
    return '${scene.title} ${scene.copy} ${series(scene)} ${album?.group ?? ''} ${scene.id}'
        .toLowerCase()
        .contains(term);
  }
}

/// Shared by the sounds tab, album detail and library. Only successful writes
/// update the UI. Never keep a failed playback attempt in the recent list.
class IslandShelf extends ChangeNotifier {
  IslandShelf(this._store);
  final SoundShelf _store;
  Set<String> _favorites = {}, _recent = {};
  bool _closed = false;
  int _revision = 0;
  bool liked(HomeScene scene) => _favorites.contains(scene.id);
  Iterable<HomeScene> _resolve(Iterable<String> ids) =>
      ids.map((id) => IslandCatalog.byId[id]).whereType<HomeScene>();
  Iterable<HomeScene> get favorites => _resolve(_favorites.toList().reversed);
  Iterable<HomeScene> get recent => _resolve(_recent);

  Future<void> load() async {
    final revision = _revision;
    final favorites = await _store.favorites();
    final recent = await _store.recent();
    if (_closed || _revision != revision) return;
    _favorites = favorites;
    _recent = recent;
    notifyListeners();
  }

  Future<void> toggle(HomeScene scene) async {
    _favorites = await _store.toggle(scene.id);
    _revision++;
    if (!_closed) notifyListeners();
  }

  Future<void> collect(IslandAlbum album) async {
    _favorites = await _store.addAll(
      album.tracks.reversed.map((scene) => scene.id),
    );
    _revision++;
    if (!_closed) notifyListeners();
  }

  Future<void> remember(HomeScene scene) async {
    _recent = await _store.remember(scene.id);
    _revision++;
    if (!_closed) notifyListeners();
  }

  @override
  void dispose() {
    _closed = true;
    super.dispose();
  }
}
