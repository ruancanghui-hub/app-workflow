import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'island_landscape.dart';
import 'nature_score.dart';

/// A single paint surface above the photographs. It never samples the
/// backdrop. Audio can continue in other tabs without keeping a ticker alive.
class NatureWeather extends StatefulWidget {
  const NatureWeather({
    super.key,
    required this.mix,
    required this.minute,
    required this.visible,
  });
  final NatureLevels? mix;
  final int minute;
  final bool visible;

  @override
  State<NatureWeather> createState() => _NatureWeatherState();
}

const _silent = (wind: 0.0, rain: 0.0, stream: 0.0);

class _NatureWeatherState extends State<NatureWeather>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker = createTicker(_step);
  final _weather = _Weather();
  Duration _last = Duration.zero;
  bool _still = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    _weather.light = islandSceneWeights(widget.minute);
    _weather.night = _weather.light[3];
    _weather.dusk = _weather.light[2];
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _sync();
  }

  @override
  void didUpdateWidget(NatureWeather oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.minute != widget.minute) {
      _weather.light = islandSceneWeights(widget.minute);
    }
    _sync();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still =
        MediaQuery.disableAnimationsOf(context) ||
        !TickerMode.valuesOf(context).enabled;
    _sync();
  }

  void _sync() {
    if (_still || !_foreground || !widget.visible) {
      _ticker.stop();
      _weather.update(widget.mix ?? _silent, 0, snap: true);
    } else if (!_ticker.isActive && widget.mix != null) {
      _last = Duration.zero;
      _ticker.start();
    }
  }

  void _step(Duration elapsed) {
    final micros = (elapsed - _last).inMicroseconds;
    // Thirty updates/sec for a slow landscape. Quantise to display vsync
    // instead of letting a timer straddle the frame boundary.
    if (micros < 31000) return;
    _last = elapsed;
    _weather.update(widget.mix ?? _silent, (micros / 1e6).clamp(0.0, .1));
    if (widget.mix == null && _weather.silent) _ticker.stop();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          isComplex: false,
          willChange: !_still && widget.mix != null,
          painter: _NaturePainter(_weather),
        ),
      ),
    ),
  );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _weather.dispose();
    super.dispose();
  }
}

class _Weather extends ChangeNotifier {
  double wind = 0, rain = 0, stream = 0, seconds = 0, air = 0, current = 0;
  late List<double> light;
  double night = 0, dusk = 0;
  bool get silent => wind == 0 && rain == 0 && stream == 0;
  final lines = Float32List(96 * 4);
  final brush = Paint();

  void update(NatureLevels target, double dt, {bool snap = false}) {
    final k = snap ? 1.0 : 1 - math.exp(-dt * 9);
    double ease(double a, double b) =>
        snap || (a - b).abs() < .002 ? b : a + (b - a) * k;
    wind = ease(wind, target.wind);
    rain = ease(rain, target.rain);
    stream = ease(stream, target.stream);
    final fade = snap ? 1.0 : 1 - math.exp(-dt * 3.1);
    night += (light[3] - night) * fade;
    dusk += (light[2] - dusk) * fade;
    seconds += dt;
    air += dt * (.014 + .063 * wind) * (1 + .22 * math.sin(seconds * 1.7));
    current += dt * (.045 + .14 * stream);
    notifyListeners();
  }
}

class _NaturePainter extends CustomPainter {
  _NaturePainter(this.sky) : super(repaint: sky);
  final _Weather sky;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || sky.silent) return;
    final w = size.width, h = size.height;
    final brush = sky.brush
      ..shader = null
      ..style = PaintingStyle.fill
      ..color = Colors.white;
    final tint = Color.lerp(
      Color.lerp(const Color(0xffefffff), const Color(0xffffcfaa), sky.dusk),
      const Color(0xffaedbff),
      sky.night,
    )!;
    final wet = sky.rain;
    final wind = sky.wind;
    final water = sky.stream;
    final t = sky.seconds;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (wet > 0) {
      canvas.drawColor(
        Color.lerp(
          const Color(0xff294967),
          const Color(0xff0a1d36),
          sky.night,
        )!.withValues(alpha: wet * .23),
        BlendMode.srcOver,
      );
    }

    // Thin veils caught at the shoreline in the lee of the mountains.
    if (wind + wet > 0) {
      brush.shader = ui.Gradient.radial(Offset.zero, 1, [
        tint.withValues(
          alpha: (.17 * wind + .09 * wet) * (1 - .43 * sky.night),
        ),
        tint.withValues(alpha: 0),
      ]);
      for (var i = 0; i < 5; i++) {
        canvas.save();
        final x = (i * .39 + sky.air * (.43 + .07 * i)) % 1.75 - .36;
        canvas.translate(
          w * x,
          h * (.444 + .009 * math.sin(i * 4.0 + t * .32)),
        );
        canvas.scale(w * (.23 + .03 * i), h * (.012 + .005 * (i % 3)));
        canvas.drawCircle(Offset.zero, 1, brush);
        canvas.restore();
      }
      brush.shader = null;
    }

    // Warm seeds are carried on the wind, nearly invisible in steady rain.
    if (wind > 0) {
      for (var i = 0; i < 26; i++) {
        final x = (i * .618 + sky.air * (.55 + .14 * (i % 7))) % 1;
        final y =
            .245 + (i * .1851) % .29 + .014 * math.sin(13 * x + i + t * .67);
        final life = math.sin(math.pi * x);
        brush.color = tint.withValues(
          alpha:
              life *
              wind *
              (1 - .82 * wet) *
              (.42 + .26 * math.sin(2 * i + t * 1.4)),
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x * w, y * h),
            width: 1.3 + i % 4 * .54,
            height: .7 + i % 3 * .35,
          ),
          brush,
        );
      }
    }

    // Lake reflections stretch laterally and move faster toward the viewer.
    brush.strokeCap = StrokeCap.round;
    if (water > 0) {
      for (var i = 0; i < 68; i++) {
        final depth = (i * .381966) % 1;
        final phase = (i * .2173 + sky.current * (.56 + depth)) % 1;
        final alpha = math.sin(phase * math.pi);
        final width = (2 + depth * 15) * alpha;
        final x = w * ((.733 * i + .18 * depth + phase * .108) % 1);
        final y =
            h * (.522 + .132 * depth * depth + .002 * math.sin(t * 1.3 + i));
        brush
          ..strokeWidth = .4 + .64 * depth
          ..color = tint.withValues(
            alpha: water * alpha * (.12 + .25 * (i % 5) / 5),
          );
        canvas.drawLine(
          Offset(x - width * .5, y),
          Offset(x + width * .5, y),
          brush,
        );
      }
    }

    if (wet > 0) {
      // Three batched depth planes. An inclined trajectory is driven by
      // the same gust that carries the mist and seeds.
      final tilt = .018 + wind * (.16 + .038 * math.sin(t * .7));
      for (var plane = 0; plane < 3; plane++) {
        final n = (wet * (96 - 22 * plane)).ceil();
        final points = sky.lines;
        final len = 5.0 + 5 * plane;
        for (var i = 0; i < n; i++) {
          final seed = plane * 97 + i;
          final y =
              ((seed * .618034 + t * (.49 + .19 * plane + .051 * (i % 6))) %
                      1) *
                  .84 -
              .05;
          final x = ((seed * .414214 + tilt * y * h / w) % 1) * w;
          final index = i * 4;
          points[index] = x;
          points[index + 1] = y * h;
          points[index + 2] = x + len * tilt;
          points[index + 3] = y * h + len;
        }
        brush
          ..strokeWidth = .44 + .21 * plane
          ..color = tint.withValues(
            alpha: (.12 + .053 * plane) * math.min(1.0, wet * 4),
          );
        canvas.drawRawPoints(
          ui.PointMode.lines,
          Float32List.sublistView(points, 0, n * 4),
          brush,
        );
      }
      brush
        ..style = PaintingStyle.stroke
        ..strokeWidth = .66;
      for (var i = 0; i < 36; i++) {
        final phase = (t * (.81 + .16 * (i % 4)) + i * .618034) % 1;
        final tick = (t * (.81 + .16 * (i % 4)) + i * .618034).floor();
        final depth = (.7823 * i + .39 * tick) % 1;
        final x = w * ((i * .381966 + .534 * tick) % 1);
        final y = h * (.52 + .156 * depth * depth);
        final r = (5 + depth * 13) * (1 - (1 - phase) * (1 - phase));
        brush.color = tint.withValues(alpha: wet * .43 * (1 - phase));
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(x, y),
            width: r * 2,
            height: r * (.24 + .15 * depth),
          ),
          brush,
        );
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_NaturePainter oldDelegate) => oldDelegate.sky != sky;
}
