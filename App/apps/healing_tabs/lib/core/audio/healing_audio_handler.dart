import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';

import 'app_audio_coordinator.dart';

/// Bridges [AppAudioCoordinator] to system lock-screen / notification controls.
class HealingAudioHandler extends BaseAudioHandler {
  AppAudioCoordinator? _coord;
  Worker? _playingWorker;
  Worker? _metaWorker;
  StreamSubscription<Duration>? _clockSub;
  var _notificationPermissionAsked = false;
  String? _cachedCoverKey;
  Future<Uri?>? _cachedArt;
  var _refreshScheduled = false;
  int _mediaRevision = 0, _stateRevision = 0;

  void attach(AppAudioCoordinator coordinator) {
    if (identical(_coord, coordinator)) return;
    _detachWorkers();
    _coord = coordinator;

    _clockSub = coordinator.positionDiscontinuities.listen((position) {
      if (!identical(_coord, coordinator) ||
          !coordinator.hasSystemMediaSession) {
        return;
      }
      unawaited(_publishState(discontinuity: position));
    });
    _playingWorker = ever(coordinator.isPlaying, (_) {
      unawaited(_publishState());
    });
    _metaWorker = everAll(
      [
        coordinator.activeOwner,
        coordinator.activeContentId,
        coordinator.nowPlayingTitle,
        coordinator.nowPlayingSubtitle,
        coordinator.nowPlayingCover,
      ],
      (_) {
        // Owner, ID and metadata are written together. Publish one snapshot.
        if (_refreshScheduled) return;
        _refreshScheduled = true;
        scheduleMicrotask(() {
          _refreshScheduled = false;
          unawaited(_publishMediaAndState());
        });
      },
    );

    unawaited(_publishMediaAndState());
  }

  void _detachWorkers() {
    unawaited(_clockSub?.cancel());
    _clockSub = null;
    _playingWorker?.dispose();
    _metaWorker?.dispose();
    _playingWorker = null;
    _metaWorker = null;
  }

  Future<void> ensureNotificationPermission() async {
    if (_notificationPermissionAsked) return;
    _notificationPermissionAsked = true;
    if (kIsWeb) return;
    if (defaultTargetPlatform != TargetPlatform.android) return;
    final status = await Permission.notification.status;
    if (status.isGranted || status.isLimited) return;
    await Permission.notification.request();
  }

  @protected
  Future<Uri?> resolveArtUri(String cover) async {
    if (cover.startsWith('http://') || cover.startsWith('https://')) {
      return Uri.tryParse(cover);
    }
    if (cover.startsWith('file://')) {
      return Uri.tryParse(cover);
    }
    if (_cachedCoverKey == cover && _cachedArt != null) return _cachedArt;
    _cachedCoverKey = cover;
    final request = _cachedArt = _copyArtwork(cover);
    final result = await request;
    if (result == null && identical(request, _cachedArt)) _cachedArt = null;
    return result;
  }

  Future<Uri?> _copyArtwork(String cover) async {
    try {
      final data = await rootBundle.load(cover);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      // Preserve distinct Chinese file names even when the asset lengths match.
      final ext =
          RegExp(r'\.[a-zA-Z0-9]{1,5}$').firstMatch(cover)?.group(0) ?? '';
      final safe = base64Url.encode(utf8.encode(cover)) + ext;
      final file = File('${Directory.systemTemp.path}/yunyao_media_$safe');
      if (!await file.exists() || await file.length() != bytes.length) {
        await file.writeAsBytes(bytes, flush: true);
      }
      return Uri.file(file.path);
    } catch (e, st) {
      debugPrint('[HealingAudio] art resolve failed: $e\n$st');
      return null;
    }
  }

  Future<void> _publishMediaAndState() async {
    final coord = _coord;
    if (coord == null) return;
    final revision = ++_mediaRevision;
    final version = coord.sourceVersion;
    final title = coord.nowPlayingTitle.value;
    if (!coord.hasSystemMediaSession || title == null || title.isEmpty) {
      mediaItem.add(null);
      return _publishState();
    }

    final item = MediaItem(
      id: coord.activeContentId.value!,
      title: title,
      artist: coord.nowPlayingSubtitle.value,
      album: '云遥',
      duration: coord.duration,
    );
    final cover = coord.nowPlayingCover.value;
    mediaItem.add(item);
    final state = _publishState();
    if (cover != null && cover.isNotEmpty) {
      final art = await resolveArtUri(cover);
      if (art != null &&
          revision == _mediaRevision &&
          identical(coord, _coord) &&
          coord.sourceVersion == version &&
          coord.hasSystemMediaSession &&
          coord.nowPlayingCover.value == cover) {
        mediaItem.add(item.copyWith(artUri: art));
      }
    }
    await state;
  }

  Future<void> _publishState({Duration? discontinuity}) async {
    final coord = _coord;
    if (coord == null) return;
    final revision = ++_stateRevision;
    final version = coord.sourceVersion;
    final hasSession = coord.hasSystemMediaSession;
    var position = Duration.zero;
    if (hasSession) {
      try {
        position = discontinuity ?? await coord.position;
      } catch (_) {
        // A decoder may have been torn down while reading its position.
      }
      if (revision != _stateRevision ||
          !identical(coord, _coord) ||
          coord.sourceVersion != version ||
          !coord.hasSystemMediaSession) {
        return;
      }
    }
    final playing = hasSession && coord.isPlaying.value;
    // audio_service on iOS skips the native clock update when two consecutive
    // loops land on the exact same millisecond with no change in speed.
    if (playing &&
        discontinuity != null &&
        defaultTargetPlatform == TargetPlatform.iOS &&
        playbackState.value.updatePosition.inMilliseconds ==
            position.inMilliseconds) {
      position += const Duration(milliseconds: 1);
    }
    playbackState.add(
      PlaybackState(
        controls: hasSession
            ? [
                if (playing) MediaControl.pause else MediaControl.play,
                MediaControl.stop,
              ]
            : const [],
        // Keep the headset toggle enabled alongside the individual commands.
        systemActions: hasSession
            ? const {MediaAction.playPause, MediaAction.play, MediaAction.pause}
            : const {},
        repeatMode: hasSession
            ? AudioServiceRepeatMode.one
            : AudioServiceRepeatMode.none,
        androidCompactActionIndices: hasSession ? const [0, 1] : const [],
        processingState: hasSession
            ? AudioProcessingState.ready
            : AudioProcessingState.idle,
        playing: playing,
        updatePosition: position,
        speed: 1,
      ),
    );
  }

  @override
  Future<void> click([MediaButton button = MediaButton.media]) async {
    if (button != MediaButton.media) return super.click(button);
    // The published position can still be awaiting the previous decoder.
    if (_coord?.isPlaying.value == true) {
      await pause();
    } else {
      await play();
    }
  }

  @override
  Future<void> play() async {
    final coord = _coord;
    if (coord == null ||
        !coord.hasSystemMediaSession ||
        coord.isPlaying.value) {
      return;
    }
    try {
      await coord.resume();
    } finally {
      await _publishState();
    }
  }

  @override
  Future<void> pause() async {
    final coord = _coord;
    if (coord == null || !coord.hasSystemMediaSession) return;
    await coord.pause();
    await _publishState();
  }

  @override
  Future<void> stop() async {
    final coord = _coord;
    if (coord == null || !coord.hasSystemMediaSession) return;
    await coord.stopSystemMedia();
    // Publish idle only when another source hasn't already replaced this one.
    if (identical(coord, _coord) && !coord.hasSystemMediaSession) {
      await _publishMediaAndState();
    }
  }

  @override
  Future<void> onTaskRemoved() async {
    await stop();
  }
}

Future<HealingAudioHandler> initHealingAudioService() {
  return AudioService.init(
    builder: HealingAudioHandler.new,
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'com.nightelf.yunyao.audio',
      androidNotificationChannelName: '云遥播放',
      androidStopForegroundOnPause: false,
    ),
  );
}
