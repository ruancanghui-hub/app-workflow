import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healing_tabs/core/storage/key_value_store.dart';
import 'package:healing_tabs/data/sound_playback_resolver.dart';
import 'package:healing_tabs/data/sound_shelf.dart';
import 'package:healing_tabs/domain/models/sound_playback_source.dart';
import 'package:healing_tabs/features/island/island_catalog.dart';
import 'package:healing_tabs/features/tabs/home/home_scene_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cuts = {
    '田野': ['orchard', 'farm', 'pasture', 'ford'],
    '听雨': ['umbrella', 'canopy', 'storm', 'shower'],
    '远行': ['platform', 'coast', 'sails', 'reef'],
    '小憩': ['kettle', 'porch', 'pendulum', 'embers'],
    '入山': ['gravel', 'grove', 'falls', 'ridge'],
    '暮野': ['dusk', 'lantern', 'owl', 'stars'],
  };

  test('六辑各有四首，首页、专辑和离线播放使用同一曲目', () {
    expect(
      islandSeries.map((s) => s.id),
      cuts.values.expand((ids) => ids).map((id) => 'yunyao_v2_$id'),
    );
    expect(HomeSceneCatalog.scenes, containsAllInOrder(islandSeries));
    for (final entry in cuts.entries) {
      final album = IslandCatalog.albums.singleWhere(
        (a) => a.name == entry.key,
      );
      expect(
        album.tracks.map((s) => s.id),
        entry.value.map((id) => 'yunyao_v2_$id'),
      );
      for (final scene in album.tracks) {
        expect(IslandCatalog.series(scene), entry.key);
        expect(IslandCatalog.byId[scene.id], same(scene));
        final asset = IslandCatalog.assets[scene.id]!;
        expect(asset.title, scene.title);
        expect(asset.subtitle, scene.copy);
        expect(asset.playback.kind, SoundSourceKind.bundled);
        expect(asset.isFree, isTrue);
        expect(resolveSoundPlaybackUri(asset), scene.soundAsset);
        expect(scene.soundAsset, 'assets/sounds/${scene.id}.m4a');
      }
    }
  });

  test('整辑收藏可与旧曲共存，重开后保留曲序并按最近一次播放去重', () async {
    final storage = SoundShelf(FakeKeyValueStore());
    final initial = IslandShelf(storage);
    addTearDown(initial.dispose);
    final old = islandEditions.first;
    final album = IslandCatalog.albums.singleWhere((a) => a.name == '暮野');
    final first = album.tracks.first;
    await initial.toggle(old);
    await initial.collect(album);
    await initial.collect(album);
    await initial.remember(first);
    await initial.remember(old);
    await initial.remember(first);

    final restored = IslandShelf(storage);
    addTearDown(restored.dispose);
    await restored.load();
    expect(restored.favorites, [...album.tracks, old]);
    expect(restored.recent, [first, old]);
  });

  test('每首使用独立封面，包内 AAC 均为一分钟且六辑合计低于 18 MB', () async {
    final listed = (await AssetManifest.loadFromAssetBundle(
      rootBundle,
    )).listAssets();
    expect(
      listed.where((a) => a.startsWith('assets/sounds/yunyao_v2_')),
      unorderedEquals(islandSeries.map((s) => s.soundAsset)),
    );
    final covers = islandEditions.map((s) => s.backgroundAsset).toSet();
    var total = 0;
    for (final scene in islandSeries) {
      expect(covers.add(scene.backgroundAsset), isTrue, reason: scene.title);
      final art = await rootBundle.load(scene.backgroundAsset);
      expect(art.getUint32(0), 0x89504e47, reason: scene.backgroundAsset);
      final audio = await rootBundle.load(scene.soundAsset);
      final header = latin1.decode(Uint8List.sublistView(audio, 0, 4096));
      expect(header.substring(4, 8), 'ftyp', reason: scene.id);
      expect(header, contains('mp4a'), reason: scene.id);
      // In a version 0 movie header the two 32-bit fields are timescale and duration.
      final mvhd = header.indexOf('mvhd');
      expect(mvhd, greaterThan(0), reason: scene.id);
      expect(audio.getUint8(mvhd + 4), 0);
      final timescale = audio.getUint32(mvhd + 16);
      expect(timescale, greaterThan(0));
      expect(audio.getUint32(mvhd + 20), timescale * 60, reason: scene.id);
      total += audio.lengthInBytes;
    }
    expect(total, lessThan(18000000));
  });
}
