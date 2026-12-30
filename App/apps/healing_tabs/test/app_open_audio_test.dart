import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:healing_tabs/core/ads/app_open_ad_manager.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/core/audio/healing_audio_handler.dart';
import 'package:healing_tabs/features/tabs/home/home_scene_catalog.dart';

import 'fake_sound_audio_player.dart';

class _Ads extends AppOpenAdManager {
  int attempts = 0;

  @override
  Future<bool> showAdIfAvailable({VoidCallback? onComplete}) async {
    attempts++;
    onComplete?.call();
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Ads ads;
  late AppOpenAdLifecycleReactor reactor;
  late FakeSoundAudioPlayer player;
  late AppAudioCoordinator audio;

  setUp(() {
    Get.testMode = true;
    ads = _Ads();
    reactor = AppOpenAdLifecycleReactor(ads);
    player = FakeSoundAudioPlayer();
    audio = AppAudioCoordinator(player);
  });

  tearDown(() async {
    reactor.dispose();
    audio.onClose();
    Get.reset();
    await player.dispose();
  });

  test('无声音会话时只在前台事件尝试展示，音频服务尚未注册也可用', () {
    reactor.onAppStateChanged(AppState.background);
    expect(ads.attempts, 0);
    reactor.onAppStateChanged(AppState.foreground);
    expect(ads.attempts, 1);
    Get.put(audio);
    reactor.onAppStateChanged(AppState.foreground);
    expect(ads.attempts, 2);
  });

  test('正在播放、锁屏暂停或恢复均不弹广告，系统停止后下次回前台才尝试', () async {
    Get.put(audio);
    final handler = HealingAudioHandler()..attach(audio);
    final track = HomeSceneCatalog.soundAssets.first;
    await audio.playSoundAsset(track.id, track);
    reactor.onAppStateChanged(AppState.foreground);
    expect(ads.attempts, 0);
    await handler.pause();
    expect(audio.isPlaying.value, isFalse);
    reactor.onAppStateChanged(AppState.foreground);
    expect(ads.attempts, 0);
    await handler.play();
    expect(audio.isPlaying.value, isTrue);
    reactor.onAppStateChanged(AppState.foreground);
    expect(ads.attempts, 0);
    await handler.stop();
    expect(ads.attempts, 0);
    reactor.onAppStateChanged(AppState.foreground);
    expect(ads.attempts, 1);
  });

  test('小岛声景和不展示锁屏卡片的呼吸底声同样保留原界面', () async {
    Get.put(audio);
    await audio.playHomeScene('rain', 'rain.mp3', title: '雨声');
    reactor.onAppStateChanged(AppState.foreground);
    await audio.playHomeScene('breath', 'forest.mp3');
    expect(audio.hasSystemMediaSession, isFalse);
    reactor.onAppStateChanged(AppState.foreground);
    await audio.pause();
    reactor.onAppStateChanged(AppState.foreground);
    expect(ads.attempts, 0);
    await audio.releaseOwner(AppAudioOwner.homeScene);
    reactor.onAppStateChanged(AppState.foreground);
    expect(ads.attempts, 1);
  });
}
