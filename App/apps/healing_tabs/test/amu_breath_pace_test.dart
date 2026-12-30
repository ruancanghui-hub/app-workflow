import 'package:flutter_test/flutter_test.dart';
import 'package:healing_tabs/features/breath/breath_pace.dart';
import 'package:healing_tabs/features/island/amu_motion.dart';

void main() {
  BreathFrame at(
    int ms, {
    BreathPlan plan = defaultBreathPlan,
    BreathFrame? from,
  }) => BreathFrame.at(plan, Duration(milliseconds: ms), freeFrom: from);

  test('4-7-8 三轮在 57 秒结束，跨帧仍精确进到下一阶段', () {
    expect(at(0).left, 4);
    expect(at(3999).left, 1);
    expect(at(4000).step, BreathStep.hold);
    expect(at(7000).left, 4);
    expect(at(10999).left, 1);
    expect(at(11000).step, BreathStep.exhale);
    expect(at(11000).left, 8);
    expect(at(19000).step, BreathStep.inhale);
    expect(at(19000).roundsDone, 1);
    expect(at(56999).earned, isFalse);
    expect(at(57000).earned, isTrue);
    expect(at(63000).elapsed, const Duration(seconds: 57));
    expect(at(63000).roundsDone, 3);
  });

  test('平衡与箱式均按选定轮次计时，停留时肺部回落', () {
    const even = (pattern: BreathPattern.balance, rounds: 10);
    expect(at(4000, plan: even).step, BreathStep.exhale);
    expect(at(79999, plan: even).roundsDone, 9);
    expect(at(80000, plan: even).finished, isTrue);
    const box = (pattern: BreathPattern.box, rounds: 1);
    expect(at(4000, plan: box).step, BreathStep.hold);
    expect(at(8000, plan: box).step, BreathStep.exhale);
    expect(at(12000, plan: box).step, BreathStep.rest);
    expect(at(13500, plan: box).expansion, 0);
    expect(at(16000, plan: box).finished, isTrue);
  });

  test('呼气让晨雾逐轮消散，水纹和呼吸没有倒跳，声音淡入淡出', () {
    expect(at(0).fade, 0);
    expect(at(2000).fade, 1);
    expect(at(56000).fade, lessThan(.5));
    expect(at(57000).fade, 0);
    expect(at(4000).expansion, 1);
    expect(at(10999).expansion, 1);
    expect(at(11000).clarity, 0);
    expect(at(15000).release, .5);
    expect(at(19000).clarity, closeTo(1 / 3, .001));
    expect(at(38000).clarity, closeTo(2 / 3, .001));
    expect(at(57000).clarity, 1);
    for (final pattern in BreathPattern.values) {
      final plan = (pattern: pattern, rounds: 3);
      var previous = at(0, plan: plan);
      for (var i = 50; i <= 57000; i += 50) {
        final b = at(i, plan: plan);
        expect(b.clarity, greaterThanOrEqualTo(previous.clarity));
        expect(b.release, greaterThanOrEqualTo(previous.release));
        expect((b.expansion - previous.expansion).abs(), lessThan(.021));
        previous = b;
      }
    }
  });

  test('清醒和夜间动作读取同一份呼吸幅度，屏息不重启原来的短周期', () {
    for (final night in [true, false]) {
      for (final ms in [0, 2000, 4000, 5999, 8100, 10500, 15000, 18999]) {
        final f = at(ms);
        final amu = AmuMotion(
          f.seconds,
          night: night,
          pacedExpansion: f.expansion,
        );
        expect(amu.guided, isTrue);
        expect(amu.breath, f.expansion);
        if (night) expect(amu.blink, 0);
      }
    }
  });

  test('自由呼吸保留节拍轮次且独立满 60 秒才结算', () {
    final start = at(25245);
    final first = at(25245, from: start);
    expect(first.expansion, start.expansion);
    expect(first.clarity, start.clarity);
    expect(first.release, start.release);
    expect(first.freeDuration, Duration.zero);
    expect(at(85244, from: start).earned, isFalse);
    final end = at(85245, from: start);
    expect(end.earned, isTrue);
    expect(end.finished, isFalse);
    expect(end.roundsDone, 1);
    expect(end.step, BreathStep.free);
  });
}
