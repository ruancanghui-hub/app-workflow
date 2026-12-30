import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../breath/breath_pace.dart';

/// Seconds on the visible portrait's clock. Idle actions have different
/// periods, with a longer exhale and a short second blink in one sequence.
class AmuMotion {
  AmuMotion(
    double seconds, {
    required this.night,
    double? responseAge,
    double? pacedExpansion,
  }) {
    final phase = seconds / (night ? 5.6 : 4.1);
    final cycle = phase % 1;
    final expansion = cycle < .41 ? cycle / .41 : (1 - cycle) / .59;
    breath = pacedExpansion ?? .5 - .5 * math.cos(math.pi * expansion);
    guided = pacedExpansion != null;
    final age = responseAge ?? 1000;
    final blinkTime = seconds % 17.6;
    blink = night
        ? 0
        : math.max(
            _blink(age - .73),
            const [
              1.74,
              6.8,
              7.2,
              12.86,
            ].fold<double>(0, (b, at) => math.max(b, _blink(blinkTime - at))),
          );
    // The weight of the tail delays the tip relative to the root. A small
    // counter-swing settles back onto the stone without a constant wag.
    final wave = seconds % (night ? 11.7 : 7.8);
    for (var joint = 0; joint < 4; joint++) {
      final lag = joint * .092;
      final idle = _arc(wave - 1.95 - lag, night ? 2.6 : 2.1);
      final flick = _arc(age - lag, 1.14) + .42 * _arc(age - 1.19 - lag, .92);
      curls[joint] = math.max(idle * .56, flick);
    }
    nod = night ? 0 : _arc(age - .12, 1.48);
  }

  final bool night;
  late final bool guided;
  late final double breath, blink, nod;
  final curls = Float64List(4);

  static double _blink(double t) {
    if (t < 0 || t > .205) return 0;
    final f = t < .076 ? t / .076 : (t < .11 ? 1.0 : (.205 - t) / .095);
    return .5 - .5 * math.cos(f * math.pi);
  }

  static double _arc(double t, double span) {
    if (t <= 0 || t >= span) return 0;
    return .5 - .5 * math.cos(2 * math.pi * t / span);
  }
}

/// Each photograph uses the same 887 × 1774 camera. Leave the sky and the
/// foreground static and redraw just the character, in source coordinates.
class AmuPortrait extends StatefulWidget {
  const AmuPortrait({
    super.key,
    required this.night,
    required this.response,
    required this.looking,
    this.pace,
  });

  final bool night, looking;
  final int response;
  final ValueListenable<BreathFrame>? pace;

  @override
  State<AmuPortrait> createState() => _AmuPortraitState();
}

class _AmuPortraitState extends State<AmuPortrait>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final _ticker = createTicker(_tick);
  late _Rig _rig = _Rig(widget.night);
  final _time = ValueNotifier<double>(0);
  final _images = <String, _Texture>{};
  final _subscriptions = <ImageStream, ImageStreamListener>{};
  double? _response, _lastTick;
  double _start = 0, _goal = 0, _turnAt = 0;
  bool _reduce = false, _visible = true, _foreground = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
    if (widget.response > 0) _response = 0;
    if (widget.looking) _goal = 1;
    _loadPortrait();
  }

  void _loadPortrait() {
    for (final name in widget.night ? ['amu-sleep'] : ['amu', 'amu-greet']) {
      final stream = AssetImage(
        'assets/images/island/$name.png',
      ).resolve(ImageConfiguration.empty);
      final listener = ImageStreamListener((info, sync) {
        if (!mounted) {
          info.dispose();
          return;
        }
        _images[name]?.dispose();
        _images[name] = _Texture(info);
        if (!sync) setState(() {});
      });
      _subscriptions[stream] = listener;
      stream.addListener(listener);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduce = MediaQuery.disableAnimationsOf(context);
    _visible =
        (ModalRoute.isCurrentOf(context) ?? true) &&
        TickerMode.valuesOf(context).enabled;
    _syncTicker();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncTicker();
  }

  void _syncTicker() {
    if (_visible && _foreground && !_reduce && widget.pace == null) {
      if (!_ticker.isActive) _ticker.start();
    } else {
      _ticker.stop();
      _lastTick = null;
    }
  }

  void _tick(Duration elapsed) {
    final t = elapsed.inMicroseconds / 1e6;
    final dt = t - (_lastTick ?? t);
    if (_lastTick == null) {
      _lastTick = t;
      return;
    }
    if (dt < .031) return;
    _lastTick = t;
    _time.value += math.min(dt, .1);
  }

  double _pose(double t) {
    if (_reduce) return _goal;
    final f = ((t - _turnAt) / .67).clamp(0.0, 1.0);
    return ui.lerpDouble(
      _start,
      _goal,
      Curves.easeInOutCubicEmphasized.transform(f),
    )!;
  }

  @override
  void didUpdateWidget(AmuPortrait oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.night != widget.night) {
      _releasePortrait();
      _rig = _Rig(widget.night);
      _loadPortrait();
    }
    if (oldWidget.pace != widget.pace) {
      _syncTicker();
      if (widget.pace == null) _time.value = 0;
    }
    if (oldWidget.response != widget.response) _response = _time.value;
    if (widget.looking != oldWidget.looking) {
      _start = _pose(_time.value);
      _goal = widget.looking ? 1 : 0;
      _turnAt = _time.value;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    _time.dispose();
    _releasePortrait();
    super.dispose();
  }

  void _releasePortrait() {
    _subscriptions.forEach(
      (stream, listener) => stream.removeListener(listener),
    );
    _subscriptions.clear();
    for (final info in _images.values) {
      info.dispose();
    }
    _images.clear();
  }

  @override
  Widget build(BuildContext context) {
    final base = _images[widget.night ? 'amu-sleep' : 'amu'];
    final greet = _images['amu-greet'];
    if (base == null) return const ColoredBox(color: Color(0xff183457));
    final background = RawImage(image: base.info.image, fit: BoxFit.cover);
    if (_reduce && (!widget.looking || greet == null)) {
      return ExcludeSemantics(child: background);
    }
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (_, constraints) {
          final s = math.max(
            constraints.maxWidth / 887,
            constraints.maxHeight / 1774,
          );
          final r = _Rig.area;
          return Stack(
            fit: StackFit.expand,
            children: [
              background,
              Positioned(
                left: (constraints.maxWidth - 887 * s) / 2 + r.left * s,
                top: (constraints.maxHeight - 1774 * s) / 2 + r.top * s,
                width: r.width * s,
                height: r.height * s,
                child: RepaintBoundary(
                  child: CustomPaint(
                    willChange: !_reduce,
                    painter: _PortraitPainter(
                      base,
                      greet,
                      _rig,
                      _time,
                      _pose,
                      _response,
                      _reduce,
                      widget.pace,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// The texture and shader have exactly the same lifetime. Only the mesh
// changes while Amu breathes, so keep the sampler off the hot paint path.
class _Texture {
  _Texture(this.info);

  final ImageInfo info;
  late final _shader = ui.ImageShader(
    info.image,
    TileMode.clamp,
    TileMode.clamp,
    Matrix4.identity().storage,
    filterQuality: FilterQuality.low,
  );
  Paint? _brush;
  Paint get brush => _brush ??= (Paint()..shader = _shader);

  void dispose() {
    if (_brush != null) _shader.dispose();
    info.dispose();
  }
}

class _PortraitPainter extends CustomPainter {
  _PortraitPainter(
    this.base,
    this.greet,
    this.rig,
    this.time,
    this.pose,
    this.response,
    this.still,
    this.pace,
  ) : super(repaint: still ? null : pace ?? time);
  final ValueListenable<BreathFrame>? pace;
  final _Texture base;
  final _Texture? greet;
  final _Rig rig;
  final ValueNotifier<double> time;
  final double Function(double) pose;
  final double? response;
  final bool still;

  @override
  void paint(Canvas canvas, Size size) {
    final frame = still ? null : pace?.value;
    final t = still ? 0.0 : frame?.seconds ?? time.value;
    final motion = AmuMotion(
      t,
      night: rig.night,
      pacedExpansion: frame?.expansion,
      responseAge: still || response == null ? null : t - response!,
    );
    final turn = greet == null ? 0.0 : pose(t);
    canvas.save();
    canvas.scale(size.width / _Rig.area.width);
    canvas.translate(-_Rig.area.left, -_Rig.area.top);
    rig.draw(canvas, base, greet, turn, motion);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PortraitPainter old) =>
      old.base != base ||
      old.greet != greet ||
      old.pace != pace ||
      old.still != still ||
      old.response != response ||
      old.pose != pose ||
      still;
}

/// A small textured skeleton. The shoulder lifts about the ribs, the neck
/// follows the shoulder, and the tail curls away from the stone. Bind weights
/// and topology are calculated once. Feet, contact edge and distant scenery
/// have zero weight. Perspective projection is centred on the animal.
class _Rig {
  static const area = Rect.fromLTRB(330, 693, 870, 1293);
  static const _cols = 46, _rows = 51, _count = _cols * _rows;
  final bool night;
  final _uv = Float32List(_count * 2);
  final _xy = Float32List(_count * 2);
  late final Uint16List _moving, _indices, _face;
  late final int _bodyCount;
  final _depths = Float64List(4);
  final _bends = Float64List(4);
  bool _tailRaised = false;
  double _lastTurn = 0;
  final _chest = Float32List(_count);
  final _head = Float32List(_count);
  final _tail = Float32List(_count);
  final _paws = Float32List(_count);
  final _blend = Float32List(_count);
  final _colors = Int32List(_count);
  final _joints = Uint8List(_count);
  final _mix = Float32List(_count);

  _Rig(this.night) {
    final moving = <int>[], tailOnly = <int>[];
    const movingPart = 1, face = 2;
    final parts = Uint8List(_count);
    for (int i = 0; i < _count; i++) {
      final col = i % _cols, row = i ~/ _cols;
      final x = area.left + col * 12, y = area.top + row * 12;
      _uv[2 * i] = x;
      _uv[2 * i + 1] = y;
      // A soft collar around the rib cage keeps the feet still.
      _chest[i] = night
          ? _oval(x, y, 651, 974, 199, 123)
          : _oval(x, y, 574, 896, 182, 140);
      _head[i] = night
          ? _oval(x, y, 474, 1009, 121, 91)
          : _oval(x, y, 487, 812, 133, 119);
      _paws[i] = night ? 0 : _oval(x, y, 499, 973, 43, 52);
      // The two photographed poses share the lake, haunches and tail.
      // Cover both ear silhouettes as well as the paw's resting position.
      _blend[i] =
          ((1.0 - math.max((x - 509).abs() / 154, (y - 890).abs() / 196)) * 8)
              .clamp(0.0, 1.0);
      final length = (night ? (562 - x) / 166 : (744 - x) / 230).clamp(
        0.0,
        1.0,
      );
      _joints[i] = math.min(2, (length * 3).floor());
      _mix[i] = length * 3 - _joints[i];
      final envelope = night
          ? _oval(x, y, 465, 1108, 122, 62)
          : _oval(x, y, 610, 1167, 166, 95);
      _tail[i] = envelope * length;
      if (_chest[i] > 0 || _head[i] > 0 || _paws[i] > 0) {
        moving.add(i);
      } else if (_tail[i] > 0) {
        tailOnly.add(i);
      }
      if (!night && _blend[i] > 0) parts[i] |= face;
    }
    _xy.setAll(0, _uv);
    _bodyCount = moving.length;
    _moving = Uint16List.fromList(moving..addAll(tailOnly));
    for (final i in _moving) {
      parts[i] |= movingPart;
    }

    // Keep every quad touching a moving vertex, including its neighbours
    // pinned to the photograph. All other pixels already exist in RawImage.
    // The resting tail stays on the same sampler to avoid a texture pop.
    final surface = <int>[], greeting = <int>[];
    for (int i = 0; i < _count - _cols; i++) {
      if (i % _cols == _cols - 1) continue;
      final j = i + _cols;
      final mask = parts[i] | parts[i + 1] | parts[j] | parts[j + 1];
      if (mask == 0) continue;
      final quad = [i, i + 1, j, i + 1, j + 1, j];
      if (mask & movingPart != 0) surface.addAll(quad);
      if (mask & face != 0) greeting.addAll(quad);
    }
    _indices = Uint16List.fromList(surface);
    _face = Uint16List.fromList(greeting);
  }

  static double _oval(
    double x,
    double y,
    double cx,
    double cy,
    double rx,
    double ry,
  ) {
    final a = (x - cx) / rx, b = (y - cy) / ry;
    final edge = ((1 - math.sqrt(a * a + b * b)) / .46).clamp(0.0, 1.0);
    return edge * edge * (3 - 2 * edge);
  }

  void draw(
    Canvas canvas,
    _Texture base,
    _Texture? greet,
    double turn,
    AmuMotion m,
  ) {
    // Precompute four joint angles. Rotation about the vertical axis produces
    // foreshortening as the white plume swings toward the camera.
    var waving = false;
    for (var i = 0; i < m.curls.length; i++) {
      final angle = m.curls[i] * (night ? .17 : .35);
      if (angle != 0) waving = true;
      _depths[i] = math.sin(angle);
      _bends[i] = 1 - math.cos(angle);
    }
    final lift = m.breath * (night ? 7.6 : 6.4) * (m.guided ? 1.96 : 1);
    final headY =
        (night ? -1.1 : -3.9) * m.breath * (m.guided ? 1.75 : 1) + 4.4 * m.nod;
    final headX = night ? 0.0 : -1.45 * m.breath - 1.8 * m.nod;
    // Include the tail once after each flick so its border vertices settle.
    final count = waving || _tailRaised ? _moving.length : _bodyCount;
    _tailRaised = waving;
    for (int n = 0; n < count; n++) {
      final i = _moving[n];
      final u = _uv[2 * i], v = _uv[2 * i + 1];
      final rise = _chest[i] * lift;
      var z = rise;
      var px = u;
      var py = v;
      if (waving && _tail[i] > 0) {
        final j = _joints[i];
        final reach = _tail[i] * (night ? 126 : 215);
        final k = _mix[i];
        final depth = _depths[j] + (_depths[j + 1] - _depths[j]) * k;
        final bend = _bends[j] + (_bends[j + 1] - _bends[j]) * k;
        final curl = m.curls[j] + (m.curls[j + 1] - m.curls[j]) * k;
        z += reach * depth;
        px += reach * bend;
        py -= _tail[i] * curl * (night ? 12 : 28);
      }
      final scale = 1750 / (1750 - z);
      px += _head[i] * headX + rise * (u - (night ? 626 : 630)) * .0038;
      py += -rise + _head[i] * headY - _paws[i] * turn * m.nod * 7;
      _xy[2 * i] = 590 + (px - 590) * scale;
      _xy[2 * i + 1] = 1000 + (py - 1000) * scale;
    }
    if (turn > 0 && turn != _lastTurn) {
      _lastTurn = turn;
      for (int i = 0; i < _count; i++) {
        _colors[i] = (turn * _blend[i] * 255).round() << 24 | 0xffffff;
      }
    }
    void surface(_Texture photo, Uint16List indices, {bool head = false}) {
      final mesh = ui.Vertices.raw(
        ui.VertexMode.triangles,
        _xy,
        textureCoordinates: _uv,
        indices: indices,
        colors: head ? _colors : null,
      );
      canvas.drawVertices(mesh, BlendMode.modulate, photo.brush);
      mesh.dispose();
    }

    surface(base, _indices);
    if (turn > 0 && greet != null) surface(greet, _face, head: true);
    if (m.blink == 0 || night) return;
    canvas.save();
    canvas.translate(headX, headY);
    if (turn < .5) {
      _lid(
        canvas,
        457.3,
        815.5,
        -.16,
        7.8,
        6.9,
        m.blink,
        const Color(0xff594033),
      );
    } else {
      _lid(
        canvas,
        471,
        816.6,
        -.35,
        8.5,
        7.9,
        m.blink,
        const Color(0xff8d6250),
      );
      _lid(canvas, 512.8, 798.4, -.4, 8, 7.4, m.blink, const Color(0xff74534b));
    }
    canvas.restore();
  }

  // The lower lid travels a shorter distance. Keep the iris and catchlight
  // visible until the curved upper lid actually crosses them.
  void _lid(
    Canvas canvas,
    double x,
    double y,
    double angle,
    double w,
    double h,
    double close,
    Color fur,
  ) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(angle);
    // Feather the edge into the surrounding fur instead of clipping a disc
    // around the eye. Upper and lower lids meet on a tapered crease.
    canvas.scale(1, h / w);
    final shadow = Color.lerp(fur, const Color(0xff26161b), .38)!;
    final rim = Color.lerp(fur, const Color(0xffe4b383), .22)!;
    for (final top in [false, true]) {
      final edge = w * ((top ? -1.27 : 1.27) * (1 - close) - .12 * close);
      final start = w * (top ? -1.7 : 1.7);
      final curve = Path()
        ..moveTo(-w * 1.64, edge - .38 * w * close)
        ..quadraticBezierTo(
          0,
          edge + w * .97 * close,
          w * 1.64,
          edge - .38 * w * close,
        );
      final lid = Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          w * 1.57,
          [
            top ? shadow : rim,
            fur,
            fur.withValues(alpha: .86),
            fur.withValues(alpha: 0),
          ],
          const [0, .42, .62, 1],
        );
      canvas.drawPath(
        Path.from(curve)
          ..lineTo(w * 1.64, start)
          ..lineTo(-w * 1.64, start)
          ..close(),
        lid,
      );
      if (top) {
        final lash = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.85
          ..shader = ui.Gradient.linear(
            Offset(-w * 1.22, 0),
            Offset(w * 1.22, 0),
            const [
              Color(0x00251918),
              Color(0xe02b1919),
              Color(0xf0211315),
              Color(0x00251918),
            ],
            const [0, .24, .64, 1],
          )
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, .55);
        canvas.drawPath(curve, lash);
      }
    }
    canvas.restore();
  }
}
