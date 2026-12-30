import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healing_tabs/features/island/island_landscape.dart';

Widget _scene(int minutes, {bool forest = false, bool animated = false}) {
  return MediaQuery(
    data: MediaQueryData(disableAnimations: !animated),
    child: Directionality(
      textDirection: TextDirection.ltr,
      child: IslandLandscape(
        minutes: minutes,
        scrubbing: false,
        forest: forest,
        visible: true,
      ),
    ),
  );
}

void main() {
  test('四个预设时刻各自只显示一张原图', () {
    expect(islandSceneWeights(7 * 60 + 16), [1, 0, 0, 0]);
    expect(islandSceneWeights(13 * 60 + 20), [0, 1, 0, 0]);
    expect(islandSceneWeights(18 * 60 + 12), [0, 0, 1, 0]);
    expect(islandSceneWeights(22 * 60 + 45), [0, 0, 0, 1]);
  });

  test('整天最多混合两幅相邻照片，跨时段保持亮度和连续性', () {
    for (var minute = 0; minute < 1440; minute++) {
      final weights = islandSceneWeights(minute);
      final next = islandSceneWeights(minute + 1);
      expect(weights, everyElement(inInclusiveRange(0, 1)));
      expect(weights.reduce((a, b) => a + b), closeTo(1, 1e-12));
      expect(weights[0] * weights[2], 0);
      expect(weights[1] * weights[3], 0);
      // 黄昏到夜晚是最短的锚点间距，273 分钟。
      for (var i = 0; i < 4; i++) {
        expect(
          (next[i] - weights[i]).abs(),
          lessThanOrEqualTo(1 / 273 + 1e-12),
        );
      }
    }
  });

  test('跨午夜使用 22:45 到次日 07:16 的同一段夜色', () {
    expect(islandSceneWeights(1439)[0], closeTo(74 / 511, 1e-12));
    expect(islandSceneWeights(0)[0], closeTo(75 / 511, 1e-12));
    expect(islandSceneWeights(0)[3], closeTo(436 / 511, 1e-12));
    expect(islandSceneWeights(1440), islandSceneWeights(0));
  });

  testWidgets('底图不透明，减少动态时即时落到目标时刻', (tester) async {
    await tester.pumpWidget(_scene(15 * 60 + 46));
    final photos = tester.widgetList<Image>(find.byType(Image)).toList();
    expect(photos, hasLength(2));
    expect(photos.first.opacity!.value, 1);
    expect(photos.last.opacity!.value, .5);

    await tester.pumpWidget(_scene(18 * 60 + 12));
    final dusk = tester.widget<Image>(find.byType(Image));
    expect(dusk.image, const AssetImage('assets/images/island/dusk.png'));
    expect(dusk.opacity!.value, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('换光过程中照片持续收到重绘通知，半程两幅图各占一半', (tester) async {
    await tester.pumpWidget(_scene(436, animated: true));
    final context = tester.element(find.byType(IslandLandscape));
    await tester.runAsync(() async {
      for (final asset in ['day', 'night']) {
        await precacheImage(
          AssetImage('assets/images/island/$asset.png'),
          context,
        );
      }
    });
    await tester.pumpWidget(_scene(1365, animated: true));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final layer = tester.widgetList<Image>(find.byType(Image)).last.opacity!;
    expect(layer.value, inExclusiveRange(0, .5));
    final notifications = <double>[];
    void sample() => notifications.add(layer.value);
    layer.addListener(sample);
    try {
      await tester.pump(const Duration(milliseconds: 300));
      expect(notifications, isNotEmpty);
      expect(notifications.last, closeTo(.5, .003));
      await tester.pump(const Duration(milliseconds: 300));
      expect(notifications.last, inExclusiveRange(.5, 1));
      await tester.pump(const Duration(milliseconds: 300));
      expect(notifications.last, 1);
      expect(find.byType(Image), findsOneWidget);
    } finally {
      layer.removeListener(sample);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('选择晨林近景时只渲染居中铺满的晨林底图', (tester) async {
    await tester.pumpWidget(_scene(7 * 60 + 16, forest: true));
    final photo = tester.widget<Image>(find.byType(Image));
    expect(photo.image, const AssetImage('assets/images/island/forest.png'));
    expect(photo.fit, BoxFit.cover);
    expect(photo.alignment, Alignment.center);
    expect(photo.opacity!.value, 1);
    await tester.pumpAndSettle();
  });
}
