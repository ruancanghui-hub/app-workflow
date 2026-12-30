import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../island/amu_motion.dart';
import '../island/island_time.dart';
import 'breath_pace.dart';

/// Paint in the original camera coordinates of AmuPortrait. Both use a
/// centred cover crop so the ripples stay below the island on narrow phones.
class BreathLandscape extends StatelessWidget {
  const BreathLandscape({
    super.key,
    required this.period,
    required this.frame,
    required this.practising,
    required this.welcome,
  });

  final IslandPeriod period;
  final ValueListenable<BreathFrame> frame;
  final bool practising, welcome;

  @override
  Widget build(BuildContext context) {
    final night = period == IslandPeriod.night;
    final still = MediaQuery.disableAnimationsOf(context);
    final high = MediaQuery.highContrastOf(context);
    return ExcludeSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          AmuPortrait(
            night: night,
            looking: welcome && !night,
            response: welcome ? 1 : 0,
            pace: practising ? frame : null,
          ),
          if (period == IslandPeriod.noon || period == IslandPeriod.dusk)
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: period == IslandPeriod.dusk
                      ? const [
                          Color(0x993b274e),
                          Color(0x67ed855e),
                          Colors.transparent,
                        ]
                      : const [
                          Color(0x9910689a),
                          Color(0x77afdff3),
                          Colors.transparent,
                        ],
                ),
              ),
            ),
          RepaintBoundary(
            child: CustomPaint(
              willChange: practising && !still,
              painter: _Lake(
                frame,
                night: night,
                still: still,
                active: practising,
              ),
            ),
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: high
                    ? const [
                        Color(0xe1081529),
                        Color(0x9114243e),
                        Color(0x08001020),
                        Color(0x10011020),
                        Color(0xdb08172a),
                        Color(0xff08172a),
                      ]
                    : const [
                        Color(0x80071a34),
                        Color(0x41112945),
                        Color(0x000b1d32),
                        Color(0x0007192b),
                        Color(0x9802182a),
                        Color(0xef031527),
                      ],
                stops: const [0, .24, .39, .59, .77, 1],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Lake extends CustomPainter {
  _Lake(
    this.frames, {
    required this.night,
    required this.still,
    required this.active,
  }) : super(repaint: active && !still ? frames : null);

  final ValueListenable<BreathFrame> frames;
  final bool night, still, active;

  // The camera moves these patches and modulates their opacity. The stop
  // colours and shape stay identical for the lifetime of this painter.
  late final _sky = _glow(
    night ? const Color(0xffaecdfb) : const Color(0xffffd09a),
  );
  late final _mist = _glow(
    night ? const Color(0xff96bbdb) : const Color(0xffe6f2ff),
  );
  late final _light = night ? const Color(0xffc0e8ff) : const Color(0xffffe5b9);
  late final _shine = _glow(_light);

  static Paint _glow(Color color) => Paint()
    ..shader = ui.Gradient.radial(
      Offset.zero,
      1,
      [color, color.withValues(alpha: .55), color.withValues(alpha: 0)],
      const [0, .47, 1],
    );

  void _haze(
    Canvas c,
    Offset center,
    double width,
    double height,
    Paint brush,
    double opacity,
  ) {
    if (opacity <= 0) return;
    c.save();
    c.translate(center.dx, center.dy);
    c.scale(width, height);
    c.drawCircle(
      Offset.zero,
      1,
      brush..color = Colors.white.withValues(alpha: opacity),
    );
    c.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final frame = frames.value;
    final t = still ? 0.0 : frame.seconds;
    final open = still ? .4 : frame.expansion;
    final clear = still ? (active ? .15 : .5) : frame.clarity;
    final release = still ? 0.0 : frame.release;
    final zoom = math.max(size.width / 887, size.height / 1774);
    canvas.save();
    canvas.translate(
      (size.width - 887 * zoom) / 2,
      (size.height - 1774 * zoom) / 2,
    );
    canvas.scale(zoom);
    // Cold layers thin out from the centre, revealing a warm ridge behind.
    _haze(
      canvas,
      Offset(285 - 38 * clear, 666),
      490,
      190,
      _sky,
      (night ? .08 : .24) * (.25 + .5 * clear + .25 * open),
    );
    final opacity = (night ? .12 : .25) * (1 - clear) * (.87 + .13 * open);
    final left = (887 - size.width / zoom) / 2;
    for (int i = 0; i < 8; i++) {
      final side = i.isEven ? -1 : 1;
      final drift = math.sin(t * .16 + i * 1.42) * 34;
      final low = (i * 57) % 182 > 42;
      final x =
          450 +
          side *
              ((low ? 304 : 166) +
                  clear * 265 +
                  (i % 3) * 52 +
                  drift -
                  open * 25);
      final radius = (low ? 234 : 365) + (i % 3) * 34.0;
      if (x + radius < left || x - radius > 887 - left) continue;
      final y = 694.0 + (i * 57) % 182 + 7 * math.sin(i + t * .23) - 19 * clear;
      _haze(canvas, Offset(x, y), radius, 54 + 9 * (i % 4), _mist, opacity);
    }
    // Travelling crests in the exposed water between the reflected window
    // and the foreground stone. Two luminance bands give the wave a trough.
    canvas.save();
    canvas.translate(234, 1056);
    final strength = .65 + .21 * open + .14 * math.sin(math.pi * (release % 1));
    _haze(canvas, Offset.zero, 133, 25, _shine, .24 * strength);
    final travel = t / 17 + release * .83;
    for (int i = 0; i < 4; i++) {
      final u = (travel + i / 4) % 1;
      final opacity = math.sin(math.pi * u) * strength;
      final rx = 12 + 185 * u;
      final ry = rx * .177;
      final oval = Rect.fromCenter(
        center: Offset.zero,
        width: 2 * rx,
        height: 2 * ry,
      );
      final rotation = Matrix4.rotationZ(.35 * math.sin(t * .45 + i)).storage;
      for (final shade in const [true, false]) {
        final color = shade ? const Color(0xff0b2a42) : _light;
        final brush = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = shade ? 3.1 : 2.4
          ..shader = ui.Gradient.sweep(
            Offset.zero,
            [
              for (final a in const [
                0.0,
                .55,
                .24,
                1.0,
                .12,
                0.0,
                .6,
                .23,
                .75,
                0.0,
              ])
                color.withValues(alpha: opacity * a * (shade ? .58 : .98)),
            ],
            const [0, .11, .22, .33, .44, .55, .66, .77, .88, 1],
            TileMode.clamp,
            0,
            math.pi * 2,
            rotation,
          );
        canvas.drawOval(shade ? oval.shift(const Offset(0, 2)) : oval, brush);
      }
    }
    for (var i = 0; i < 9; i++) {
      final dx = math.sin(i * 7.7) * 34;
      final dy = math.sin(i * 1.7) * 12;
      final shine = .5 + .5 * math.cos(i * 2.74 + t * 1.85);
      _haze(
        canvas,
        Offset(dx, dy),
        4 + 13 * shine,
        2.3,
        _shine,
        shine * strength,
      );
    }
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Lake old) =>
      old.frames != frames ||
      old.still != still ||
      old.night != night ||
      old.active != active;
}

/// A stationary label stays legible inside a glass meniscus that moves from
/// 72% to full radius. The small pearl traces a single phase on its inside.
class BreathLens extends CustomPainter {
  BreathLens(
    this.frames, {
    required this.still,
    required this.active,
    required this.high,
  }) : super(repaint: active && !still ? frames : null);
  final ValueListenable<BreathFrame> frames;
  final bool still, active, high;

  // Unit-circle gradients follow the changing radius via the canvas matrix.
  // Their stops and the rim's width in logical pixels never animate.
  late final _halo = Paint()
    ..shader = ui.Gradient.radial(
      Offset.zero,
      1.38,
      const [
        Color(0x00d4f4ff),
        Color(0x00d4f4ff),
        Color(0x36c5e5fc),
        Color(0x00ceeaff),
      ],
      const [0, .61, .714, 1],
    );
  late final _glass = Paint()
    ..shader = ui.Gradient.linear(
      const Offset(-1, -1),
      const Offset(1, 1),
      high
          ? const [Color(0xff203a57), Color(0xff0d2341)]
          : const [
              Color(0x498dd4ec),
              Color(0x7736577b),
              Color(0x982e446a),
              Color(0x55f8cfb0),
            ],
      high ? null : const [0, .29, .72, 1],
    );
  late final _edge = Paint()
    ..shader = ui.Gradient.radial(
      Offset.zero,
      1,
      const [
        Color(0x0074beee),
        Color(0x0074beee),
        Color(0x24e2f6ff),
        Color(0x74e4faff),
        Color(0x2060b7ec),
      ],
      const [0, .73, .9, .979, 1],
    );
  late final _rim = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.15
    ..shader = ui.Gradient.sweep(
      Offset.zero,
      const [
        Color(0x55d0ebff),
        Color(0xfffee4c5),
        Color(0x50fff4d9),
        Color(0x27a4d3fc),
        Color(0xfff0fffe),
        Color(0x4efafefe),
        Color(0x55d0ebff),
      ],
      const [0, .16, .33, .50, .67, .83, 1],
    );
  late final _pearl = Paint()
    ..shader = ui.Gradient.radial(Offset.zero, 9, const [
      Colors.white,
      Color(0x00f9ffff),
    ]);
  late final _reflections = [
    for (final (angle, tint) in const [
      (-2.26, Color(0xe2ffffff)),
      (.92, Color(0x99ffe5bd)),
    ])
      (
        angle,
        Paint()
          ..shader = ui.Gradient.radial(Offset.zero, 1, [
            tint,
            tint.withValues(alpha: 0),
          ]),
      ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final frame = frames.value;
    final guided = active && !frame.isFree;
    final open = still || !active ? .66 : frame.expansion;
    final progress = !still && guided ? frame.fraction : 0.0;
    final r = size.shortestSide * .48 * (.72 + .28 * open);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.save();
    canvas.scale(r);
    canvas.drawCircle(Offset.zero, 1.38, _halo);
    canvas.drawCircle(Offset.zero, 1, _glass);
    canvas.drawCircle(Offset.zero, 1, _edge);
    canvas.restore();
    canvas.drawCircle(Offset.zero, r, _rim);
    final inset = r * .895;
    canvas.drawCircle(
      Offset.zero,
      inset,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .75
        ..color = Colors.white30,
    );
    if (guided && !still) {
      const start = -math.pi / 2;
      final sweep = math.pi * 2 * progress;
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: inset),
        start,
        sweep,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..color = const Color(0xd6fffbf1),
      );
      final dot = Offset.fromDirection(start + sweep, inset);
      canvas.save();
      canvas.translate(dot.dx, dot.dy);
      canvas.drawCircle(Offset.zero, 9, _pearl);
      canvas.drawCircle(Offset.zero, 2.9, Paint()..color = Colors.white);
      canvas.restore();
    }
    for (final (angle, reflection) in _reflections) {
      canvas.save();
      canvas.rotate(angle);
      canvas.translate(r * .928, 0);
      canvas.scale(.042 * r, .165 * r);
      canvas.drawCircle(Offset.zero, 1, reflection);
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BreathLens old) =>
      old.frames != frames ||
      old.still != still ||
      old.active != active ||
      old.high != high;
}
