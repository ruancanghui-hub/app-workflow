import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healing_tabs/core/audio/app_audio_coordinator.dart';
import 'package:healing_tabs/core/storage/key_value_store.dart';
import 'package:healing_tabs/domain/services/sound_audio_player.dart';
import 'package:healing_tabs/features/breath/amu_breath_audio.dart';
import 'package:healing_tabs/features/breath/island_breath.dart';
import 'package:healing_tabs/features/island/amu_growth.dart';
import 'package:healing_tabs/features/island/island_time.dart';

import 'fake_sound_audio_player.dart';

class _DelayedPlayer extends FakeSoundAudioPlayer implements SoundAudioVolume {
  @override
  double volume = .8;
  int loads = 0;
  Completer<void>? loading, pausing;

  @override
  Future<void> setVolume(double value) async => volume = value;

  @override
  Future<void> prepareAsset(String assetPath) async {
    loads++;
    await loading?.future;
    await super.prepareAsset(assetPath);
  }

  @override
  Future<void> pause() async {
    await super.pause();
    await pausing?.future;
  }
}

void main() {
  late _DelayedPlayer player;
  late AppAudioCoordinator audio;
  late AmuGrowth growth;

  setUp(() {
    player = _DelayedPlayer();
    audio = AppAudioCoordinator(player);
    growth = AmuGrowth(FakeKeyValueStore());
  });

  tearDown(() {
    audio.onClose();
    player.disposeForTest();
    growth.dispose();
  });

  Future<void> practise(WidgetTester t, {bool focus = false}) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => IslandBreathPage(
                    period: IslandPeriod.morning,
                    growth: growth,
                    fromFocus: focus,
                    audio: AmuBreathAudio(night: false, coordinator: audio),
                  ),
                ),
              ),
              child: const Text('进入'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('进入'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(find.text('开始呼吸'));
    await t.pump();
    await t.pump(const Duration(seconds: 57));
    await t.pump();
    expect(find.text('呼吸完成'), findsOneWidget);
    expect(growth.recent.single.seconds, 57);
    expect(growth.dew, 2);
  }

  testWidgets('暂停回执延迟时如期结算并能返回，迟到的清理不打断新声景', (t) async {
    player.pausing = Completer<void>();
    await practise(t, focus: true);
    expect(player.isPlaying, isFalse);
    await t.tap(find.text('回到专注'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 450));
    await t.pump(const Duration(milliseconds: 400));
    expect(find.text('进入'), findsOneWidget);
    await audio.playHomeScene('wind', 'wind');
    player.pausing!.complete();
    await t.pump();
    expect(audio.isHomeScenePlaying('wind'), isTrue);
    expect(player.volume, .8);
    expect(growth.dew, 2);
  });

  testWidgets('上一段环境声还在加载时再练一次，旧声源释放后仅追随当前帧', (t) async {
    player.loading = Completer<void>();
    await practise(t);
    expect(player.loads, 1);
    await t.tap(find.text('再来一次'));
    await t.pump();
    await t.tap(find.text('开始呼吸'));
    await t.pump();
    await t.pump(const Duration(seconds: 4));
    expect(player.loads, 1);
    expect(find.text('屏息'), findsOneWidget);
    player.loading!.complete();
    await t.pump();
    expect(player.loads, 2);
    expect(audio.isHomeScenePlaying('forest_stream'), isTrue);
    expect(player.volume, closeTo(.8 * .85, .002));
    expect(growth.dew, 2);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump();
    expect(player.isPlaying, isFalse);
    expect(player.volume, .8);
  });
}
