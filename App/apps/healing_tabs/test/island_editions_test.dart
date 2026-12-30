import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healing_tabs/data/moodist_sound_catalog.dart';
import 'package:healing_tabs/data/sound_playback_resolver.dart';
import 'package:healing_tabs/domain/models/sound_asset.dart';
import 'package:healing_tabs/domain/models/sound_playback_source.dart';
import 'package:healing_tabs/features/island/island_catalog.dart';
import 'package:healing_tabs/features/tabs/home/home_scene_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('声库短标题互不重名，原声逐条使用中文名', () {
    final scenes = IslandCatalog.byId;
    final titles = <String, String>{};
    for (final scene in scenes.values) {
      expect(
        titles[scene.title],
        isNull,
        reason: '${scene.title} · ${scene.id}',
      );
      titles[scene.title] = scene.id;
    }
    for (final sound in MoodistSoundCatalog.sounds) {
      final scene = scenes[sound.id]!;
      expect(
        scene.title,
        matches(RegExp(r'^[\u4e00-\u9fff]{2,6}$')),
        reason: sound.id,
      );
      expect(scene.copy, sound.tags.last);
    }
    expect(scenes['moodist_rain_rain-on-leaves']!.title, '雨打树叶');
    expect(scenes['moodist_nature_walk-on-leaves']!.title, '踩过落叶');
    expect(scenes['moodist_noise_white-noise']!.title, '白噪音');
    expect(scenes['moodist_binaural_binaural-alpha']!.title, '阿尔法波');
  });

  test('原声目录与打包录音、封面逐一对应，收藏 ID 不随改名变化', () async {
    final files = (await AssetManifest.loadFromAssetBundle(
      rootBundle,
    )).listAssets();
    final tracks = MoodistSoundCatalog.sounds;
    expect(tracks, hasLength(89));
    expect(tracks.map((sound) => sound.id).toSet(), hasLength(tracks.length));
    final audio = files.where(
      (path) => path.startsWith('assets/sounds/moodist_'),
    );
    final art = files.where(
      (path) => path.startsWith('assets/images/sound/cover_art/moodist_'),
    );
    expect(tracks.map(resolveSoundPlaybackUri), unorderedEquals(audio));
    expect(
      tracks.map((s) => IslandCatalog.byId[s.id]!.backgroundAsset),
      unorderedEquals(art),
    );
    for (final sound in tracks) {
      final scene = IslandCatalog.byId[sound.id]!;
      expect(scene.soundAsset, sound.playback.path);
      expect(scene.soundAsset.split('/').last.split('.').first, sound.id);
      expect(
        scene.backgroundAsset,
        'assets/images/sound/cover_art/${sound.id}.png',
      );
    }
  });

  test('十辑声景按各自曲序展示，首页与声音库共享同一组稳定 ID', () {
    const editions = [
      ['dawn', 'moss', 'cape', 'snow'],
      ['pages', 'train', 'hearth', 'stacks'],
      ['chimes', 'oars', 'whale', 'dew'],
      ['tent', 'pond', 'tide', 'purr'],
    ];
    final ids = islandEditions.map((scene) => scene.id);
    expect(
      ids,
      editions.expand((album) => album).map((name) => 'yunyao_$name'),
    );
    expect(IslandCatalog.albums.map((album) => album.name), [
      '寻野',
      '独处',
      '留白',
      '晚安',
      '田野',
      '听雨',
      '远行',
      '小憩',
      '入山',
      '暮野',
    ]);
    expect(
      IslandCatalog.albums.expand((album) => album.tracks),
      orderedEquals([...islandEditions, ...islandSeries]),
    );
    for (final album in IslandCatalog.albums) {
      expect(album.tracks, hasLength(4));
      expect(album.tracks.map(IslandCatalog.series), everyElement(album.name));
      expect(album.featured, containsAllInOrder(album.tracks));
      for (final scene in album.tracks) {
        expect(IslandCatalog.assets[scene.id]?.playback.path, scene.soundAsset);
      }
    }
    expect(HomeSceneCatalog.sceneIds, containsAll(ids));
    expect(HomeSceneCatalog.sceneIds.length, HomeSceneCatalog.scenes.length);
    expect(islandEditions.map((scene) => scene.title).toSet(), hasLength(16));
    expect(
      islandEditions.map((scene) => scene.backgroundAsset).toSet(),
      hasLength(16),
    );
  });

  test('收藏数据还原后仍能免费离线播放同一首曲目', () {
    final assets = HomeSceneCatalog.soundAssets;
    for (final scene in islandEditions) {
      final asset = assets.singleWhere((asset) => asset.id == scene.id);
      final restored = SoundAsset.fromJson(asset.toJson());
      expect(restored.title, scene.title);
      expect(restored.subtitle, scene.copy);
      expect(restored.isFree, isTrue);
      expect(restored.playback.kind, SoundSourceKind.bundled);
      expect(
        resolveSoundPlaybackUri(restored),
        'assets/sounds/${scene.id}.m4a',
      );
    }
  });

  test('每首都能从 Flutter 资源包读取对应的 AAC 音频和 PNG 封面', () async {
    var totalBytes = 0;
    for (final scene in islandEditions) {
      final art = await rootBundle.load(scene.backgroundAsset);
      expect(art.getUint32(0), 0x89504e47, reason: scene.backgroundAsset);
      final audio = await rootBundle.load(scene.soundAsset);
      final header = latin1.decode(Uint8List.sublistView(audio, 0, 4096));
      expect(header.substring(4, 8), 'ftyp', reason: scene.soundAsset);
      expect(header, contains('mp4a'), reason: scene.soundAsset);
      totalBytes += audio.lengthInBytes;
    }
    expect(totalBytes, lessThan(12000000));
  });
}
