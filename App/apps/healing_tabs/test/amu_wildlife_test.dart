import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:healing_tabs/features/island/island_landscape.dart';
import 'package:healing_tabs/features/island/island_wildlife.dart';

List<Invocation> paint(
  int dew, {
  double seconds = 1,
  double dusk = 0,
  double night = 0,
}) {
  final canvas = TestRecordingCanvas();
  paintIslandWildlife(
    canvas,
    const Size(390, 202.56),
    seconds: seconds,
    dew: dew,
    afterDark: night == 1,
    night: night,
    dusk: dusk,
  );
  expect(canvas.getSaveCount(), 0);
  return canvas.invocations.map((call) => call.invocation).toList();
}

Iterable<Invocation> calls(List<Invocation> frame, Symbol method) =>
    frame.where((call) => call.memberName == method);

void main() {
  test('露珠累计到 5、12、25 时依次绘制白蝶、六点萤火和三片花瓣', () {
    expect(paint(0), isEmpty);
    expect(paint(4), isEmpty);
    expect(calls(paint(5), #drawPath), hasLength(2));
    expect(calls(paint(11), #drawCircle), isEmpty);
    expect(calls(paint(12), #drawCircle), hasLength(6));
    expect(calls(paint(24), #drawPath), hasLength(2));
    final full = paint(25);
    expect(calls(full, #drawPath), hasLength(5));
    expect(calls(full, #drawCircle), hasLength(6));
    expect(calls(paint(125, night: 1), #drawPath), hasLength(3));
  });

  test('萤火错相发光，从白天到黄昏到夜晚逐渐变亮，每六秒一个周期', () {
    List<double> levels({
      double dusk = 0,
      double night = 0,
      double seconds = 1,
    }) => calls(
      paint(12, seconds: seconds, dusk: dusk, night: night),
      #drawCircle,
    ).map((call) => (call.positionalArguments.last as Paint).color.a).toList();

    final day = levels(), dusk = levels(dusk: 1), night = levels(night: 1);
    expect(night.toSet().length, greaterThan(3));
    expect(levels(night: 1, seconds: 7), night);
    for (var i = 0; i < 6; i++) {
      expect(day[i], lessThan(dusk[i]));
      expect(dusk[i], lessThan(night[i]));
    }
  });

  testWidgets('减少动态时仍显示解锁内容，仅重绘湖面区域，白蝶遵从实际场景时段', (tester) async {
    Future<int> paths(int minutes, int dew) async {
      await tester.pumpWidget(
        MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: IslandLandscape(
              key: ValueKey(minutes),
              minutes: minutes,
              dew: dew,
              scrubbing: false,
              forest: false,
              visible: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final band = find.byType(CustomPaint);
      final size = tester.getSize(band);
      expect(
        size.height,
        closeTo(tester.getSize(find.byType(IslandLandscape)).height * .24, .01),
      );
      final canvas = TestRecordingCanvas();
      tester.widget<CustomPaint>(band).painter!.paint(canvas, size);
      return canvas.invocations
          .where((call) => call.invocation.memberName == #drawPath)
          .length;
    }

    expect(await paths(300, 4), 0);
    expect(await paths(300, 5), 2);
    expect(await paths(1259, 5), 2);
    expect(await paths(1260, 5), 0);
    expect(await paths(299, 5), 0);
    await tester.pump(const Duration(seconds: 10));
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
