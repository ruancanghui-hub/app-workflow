import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healing_tabs/features/breath/breath_pace.dart';
import 'package:healing_tabs/features/island/amu_motion.dart';

Future<void> _loadImages(WidgetTester tester) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
  final context = tester.element(find.byType(ScaffoldMessenger));
  await tester.runAsync(() async {
    for (final name in ['amu', 'amu-greet', 'amu-sleep']) {
      await precacheImage(
        AssetImage('assets/images/island/$name.png'),
        context,
      );
    }
  });
}

void main() {
  testWidgets('同一角色昼夜切换释放旧纹理，减少动态只绘制静态底图', (tester) async {
    await _loadImages(tester);
    Future<ui.Image> pose({
      bool night = false,
      bool still = false,
      bool visible = true,
    }) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: TickerMode(
              enabled: visible,
              child: AmuPortrait(night: night, response: 0, looking: false),
            ),
          ),
        ),
      );
      await tester.pump();
      return tester.widget<RawImage>(find.byType(RawImage)).image!;
    }

    final awake = await pose();
    expect(tester.binding.transientCallbackCount, 1);
    await pose(visible: false);
    expect(tester.binding.transientCallbackCount, 0);
    final asleep = await pose(night: true);
    expect(awake.debugDisposed, isTrue);
    expect(awake.isCloneOf(asleep), isFalse);
    expect(tester.binding.transientCallbackCount, 1);
    final still = await pose(still: true);
    expect(asleep.debugDisposed, isTrue);
    expect(still.isCloneOf(awake), isTrue);
    expect(find.byType(CustomPaint), findsNothing);
    expect(tester.binding.transientCallbackCount, 0);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(still.debugDisposed, isTrue);
  });

  testWidgets('稀疏网格停止摆尾后恢复原位，呼吸页面不再另起计时', (tester) async {
    await _loadImages(tester);
    for (final night in [false, true]) {
      final pace = ValueNotifier(
        BreathFrame.at(defaultBreathPlan, Duration.zero),
      );
      final key = GlobalKey();
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: MediaQuery(
            data: const MediaQueryData(),
            child: RepaintBoundary(
              key: key,
              child: AmuPortrait(
                night: night,
                response: 0,
                looking: false,
                pace: pace,
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(tester.binding.transientCallbackCount, 0);

      Future<Uint8List> pixels(int millis) async {
        pace.value = BreathFrame.at(
          defaultBreathPlan,
          Duration(milliseconds: millis),
        );
        await tester.pump();
        return (await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage();
          try {
            final data = await image.toByteData(
              format: ui.ImageByteFormat.rawRgba,
            );
            return data!.buffer.asUint8List();
          } finally {
            image.dispose();
          }
        }))!;
      }

      // Both frames are on the same hold, after the blink and before the
      // next. Only the very end of the tail still moves at 4.12 seconds.
      final resting = await pixels(5700);
      final curl = await pixels(4120);
      expect(listEquals(resting, curl), isFalse);
      expect(listEquals(resting, await pixels(5700)), isTrue);
      expect(listEquals(resting, await pixels(6000)), isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
      pace.dispose();
    }
  });
}
