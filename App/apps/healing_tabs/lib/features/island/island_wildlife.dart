import 'dart:math' as math;
import 'dart:ui';

import 'amu_growth.dart';

/// [band] is the existing lake paint area, from 38% to 62% of the viewport.
/// No particle keeps its own timer, position or random seed.
void paintIslandWildlife(
  Canvas canvas,
  Size band, {
  required int dew,
  required double seconds,
  required bool afterDark,
  required double dusk,
  required double night,
}) {
  if (dew < AmuGrowth.butterflyDew) return;
  final scale = (band.width / 390).clamp(.85, 1.25);
  if (!afterDark) _butterfly(canvas, band, scale, seconds);
  if (dew >= AmuGrowth.fireflyDew) {
    _fireflies(canvas, band, scale, seconds, .12 + .50 * dusk + .88 * night);
  }
  if (dew >= AmuGrowth.petalDew) {
    _petals(canvas, band, scale, seconds, .8 + .15 * dusk - .36 * night);
  }
}

const _turn = math.pi * 2;

final _wing = Path()
  ..moveTo(0, 0)
  ..cubicTo(0, -3, 3, -7, 6, -6)
  ..quadraticBezierTo(8, -5, 4, -2)
  ..cubicTo(5, .5, 3, 2, 0, 0);

void _butterfly(Canvas canvas, Size band, double scale, double seconds) {
  // A long arc over the pine, with a small turn to catch the breeze.
  final phase = _turn * seconds / 28;
  final x = .47 + .08 * math.cos(phase) + .06 * math.sin(2 * phase);
  final y = .25 + .053 * math.cos(3 * phase) - .012 * math.sin(9 * phase);
  final flap = .62 + .38 * math.cos(_turn * seconds / .68);
  canvas.save();
  canvas.translate(x * band.width, y * band.height);
  canvas.scale(scale, scale);
  canvas.rotate(.24 * math.cos(phase * 2));
  canvas.scale(flap, 1.2 - .25 * flap);
  final brush = Paint();
  for (var side = 0; side < 2; side++) {
    canvas.drawPath(_wing, brush..color = const Color(0xfffffde7));
    canvas.scale(-1, 1);
  }
  canvas.drawLine(
    const Offset(0, -2.6),
    const Offset(0, 1.2),
    brush
      ..strokeWidth = .9
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xffc9b487),
  );
  canvas.restore();
}

final _light = Gradient.radial(
  Offset.zero,
  9,
  const [
    Color(0xfffffde0),
    Color(0xfffff5ad),
    Color(0x66ffdd80),
    Color(0x00ffdc78),
  ],
  const [0, .12, .23, 1],
);

void _fireflies(
  Canvas canvas,
  Size band,
  double scale,
  double seconds,
  double light,
) {
  // Leave a gap around the window and its reflection.
  const points = [
    Offset(.28, .48),
    Offset(.35, .53),
    Offset(.39, .415),
    Offset(.535, .47),
    Offset(.6, .52),
    Offset(.69, .445),
  ];
  final brush = Paint()..shader = _light;
  for (var i = 0; i < points.length; i++) {
    final phase = _turn * (seconds / 6 + i * .39);
    final pulse = .52 + .48 * math.cos(phase);
    final point = points[i];
    canvas.save();
    canvas.translate(
      band.width * (point.dx + .012 * math.sin(phase / 2)),
      band.height * (point.dy - .036 * math.cos(phase / 2 + i)),
    );
    canvas.scale(scale, scale);
    brush.color = const Color(0xffffffff).withValues(alpha: light * pulse);
    canvas.drawCircle(Offset.zero, 9, brush);
    canvas.restore();
  }
}

final _petal = Path()
  ..moveTo(-1.7, 3)
  ..cubicTo(-3, -.2, -.7, -3.3, 1.8, -3)
  ..quadraticBezierTo(2.4, 1.4, -1.7, 3);

void _petals(
  Canvas canvas,
  Size band,
  double scale,
  double seconds,
  double light,
) {
  final brush = Paint();
  for (final (start, delay) in const [(.38, 2), (.57, 5), (.72, 0)]) {
    final t = ((seconds + delay) % 9) / 9;
    if (t == 0) continue;
    final sway = math.sin(_turn * t);
    canvas.save();
    canvas.translate(
      band.width * (start - .075 * t + .022 * sway),
      band.height * (.05 + .51 * t),
    );
    canvas.rotate(5 * t);
    canvas.scale(scale * (.75 + .25 * sway), scale);
    brush.color = const Color(
      0xffffded4,
    ).withValues(alpha: light * math.sin(math.pi * t));
    canvas.drawPath(_petal, brush);
    canvas.restore();
  }
}
