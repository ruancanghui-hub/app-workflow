import 'dart:math' as math;

enum BreathStep {
  inhale('吸气'),
  hold('屏息'),
  exhale('呼气'),
  rest('停留'),
  free('自由呼吸');

  const BreathStep(this.label);
  final String label;
}

enum BreathPattern {
  deep('4-7-8', [
    (BreathStep.inhale, 4),
    (BreathStep.hold, 7),
    (BreathStep.exhale, 8),
  ]),
  balance('平衡呼吸', [(BreathStep.inhale, 4), (BreathStep.exhale, 4)]),
  box('箱式呼吸', [
    (BreathStep.inhale, 4),
    (BreathStep.hold, 4),
    (BreathStep.exhale, 4),
    (BreathStep.rest, 4),
  ]);

  const BreathPattern(this.title, this.beats);
  final String title;
  final List<(BreathStep, int)> beats;
  int get seconds => beats.fold(0, (sum, beat) => sum + beat.$2);
  String get instruction =>
      beats.map((b) => '${b.$1.label} ${b.$2} 秒').join('  ·  ');
}

typedef BreathPlan = ({BreathPattern pattern, int rounds});

const defaultBreathPlan = (pattern: BreathPattern.deep, rounds: 3);

double _ease(double x) => .5 - .5 * math.cos(x * math.pi);

/// A snapshot of active time only. All visual and sound cues use the same
/// sample, even if a frame skips a phase boundary.
class BreathFrame {
  const BreathFrame._(
    this.elapsed,
    this.step,
    this.fraction,
    this.left,
    this.roundsDone,
    this.expansion,
    this.clarity,
    this.release,
    this.fade, {
    this.freeDuration,
    this.finished = false,
  });

  final Duration elapsed;
  final BreathStep step;
  final double fraction;
  final int left, roundsDone;
  final double expansion, clarity, release, fade;
  final bool finished;
  final Duration? freeDuration;

  bool get isFree => freeDuration != null;
  bool get earned => finished || (freeDuration?.inSeconds ?? 0) >= 60;
  double get seconds => elapsed.inMicroseconds / 1e6;

  factory BreathFrame.at(
    BreathPlan plan,
    Duration time, {
    BreathFrame? freeFrom,
  }) {
    final t = time.inMicroseconds / 1e6;
    final rise = _ease((t / 1.6).clamp(0.0, 1.0));
    if (freeFrom != null) {
      final delta = time - freeFrom.elapsed;
      final free = delta.inMicroseconds / 1e6;
      final natural = _ease((free / 5) % 2);
      final blend = _ease((free / 2.5).clamp(0.0, 1.0));
      final opening = _ease((free / 60).clamp(0.0, 1.0));
      return BreathFrame._(
        time,
        BreathStep.free,
        0,
        0,
        freeFrom.roundsDone,
        freeFrom.expansion + (natural - freeFrom.expansion) * blend,
        freeFrom.clarity + (1 - freeFrom.clarity) * opening,
        freeFrom.release + free / 10,
        rise,
        freeDuration: delta,
      );
    }
    final cycle = plan.pattern.seconds;
    final end = cycle * plan.rounds;
    if (t >= end) {
      return BreathFrame._(
        Duration(seconds: end),
        BreathStep.exhale,
        1,
        0,
        plan.rounds,
        0,
        1,
        plan.rounds.toDouble(),
        0,
        finished: true,
      );
    }
    final complete = t ~/ cycle;
    var offset = t - cycle * complete;
    final fade = rise * _ease(((end - t) / 2.4).clamp(0.0, 1.0));
    for (final (step, length) in plan.pattern.beats) {
      if (offset < length) {
        final f = offset / length;
        final expansion = switch (step) {
          BreathStep.inhale => _ease(f),
          BreathStep.hold => 1.0,
          BreathStep.exhale => 1 - _ease(f),
          _ => 0.0,
        };
        // The lake releases a new travelling wave as the lungs empty.
        final released =
            complete +
            switch (step) {
              BreathStep.exhale => f,
              BreathStep.rest => 1.0,
              _ => 0.0,
            };
        final clarity =
            (complete +
                switch (step) {
                  BreathStep.exhale => 1 - expansion,
                  BreathStep.rest => 1.0,
                  _ => 0.0,
                }) /
            plan.rounds;
        return BreathFrame._(
          time,
          step,
          f,
          (length - offset).ceil(),
          complete,
          expansion,
          clarity,
          released,
          fade,
        );
      }
      offset -= length;
    }
    throw StateError('Unknown breathing phase');
  }
}
