import '../../core/storage/key_value_store.dart';
import '../../domain/models/sound_asset.dart';
import '../../domain/repositories/sound_repository.dart';
import '../../features/tabs/home/home_scene_catalog.dart';
import 'remote_sound_api.dart';
import 'sound_catalog_data.dart';
import 'sound_catalog_sync.dart';
import 'sound_shelf.dart';

class SoundRepositoryImpl implements SoundRepository {
  SoundRepositoryImpl(this._store, this._remoteSoundApi);

  late final _shelf = SoundShelf(_store);

  final KeyValueStore _store;
  final RemoteSoundApi _remoteSoundApi;

  List<SoundAsset> _catalog = List<SoundAsset>.from(kLaunchSoundCatalog);
  int? _serverAudioTotal;
  int? _serverAudioFetched;
  bool _syncAttempted = false;

  @override
  int? get serverAudioTotal => _serverAudioTotal;

  @override
  int? get serverAudioFetched => _serverAudioFetched;

  @override
  Future<List<SoundAsset>> listAll() async {
    if (!_syncAttempted) {
      _syncAttempted = true;
      await refreshFromServer();
    }
    return List<SoundAsset>.unmodifiable(_catalog);
  }

  @override
  Future<void> refreshFromServer() async {
    try {
      final page = await _remoteSoundApi.fetchAll();
      if (page == null) return;
      final result = mergeCatalogWithServer(page);
      _catalog = result.catalog;
      _serverAudioTotal = result.serverTotal;
      _serverAudioFetched = result.serverFiles;
    } catch (_) {
      _catalog = List<SoundAsset>.from(kLaunchSoundCatalog);
    }
  }

  @override
  Future<SoundAsset?> findById(String id) async {
    for (final scene in HomeSceneCatalog.soundAssets) {
      if (scene.id == id) return scene;
    }
    await listAll();
    for (final sound in _catalog) {
      if (sound.id == id) return sound;
    }
    return null;
  }

  @override
  Future<List<SoundAsset>> listFavorites() async {
    final ids = await _shelf.favorites();
    if (ids.isEmpty) return [];

    final favorites = <SoundAsset>[];
    for (final id in ids) {
      final asset = await findById(id);
      if (asset != null) favorites.add(asset);
    }
    return favorites;
  }

  @override
  Future<void> toggleFavorite(String soundId) async {
    await _shelf.toggle(soundId);
  }

  @override
  Future<bool> isFavorite(String soundId) async =>
      (await _shelf.favorites()).contains(soundId);
}
