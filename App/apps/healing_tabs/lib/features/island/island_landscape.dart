import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'island_time.dart';
import 'island_wildlife.dart';

const _morningPhoto = 'assets/images/island/day.png';
const _photos = [
  _morningPhoto,
  'assets/images/island/noon.png',
  'assets/images/island/dusk.png',
  'assets/images/island/night.png',
  'assets/images/island/forest.png',
];

/// Weights for morning, noon, dusk and night, in that order. Midnight belongs
/// to the same continuous interval as the previous 22:45 and next 07:16.
List<double> islandSceneWeights(int minutes) {
  const anchors = [436, 800, 1092, 1365, 1440 + 436];
  final clock = minutes % 1440;
  final time = clock < anchors.first ? clock + 1440 : clock;
  final right = anchors.indexWhere((anchor) => anchor > time);
  final left = right - 1;
  final fraction = (time - anchors[left]) / (anchors[right] - anchors[left]);
  return List<double>.filled(4, 0)
    ..[left] = 1 - fraction
    ..[right % 4] = fraction;
}

class IslandLandscape extends StatefulWidget {
  // This is the first visible layer before a saved time is restored.
  static const initialImage = AssetImage(_morningPhoto);

  const IslandLandscape({
    super.key,
    required this.minutes,
    required this.scrubbing,
    required this.forest,
    required this.visible,
    this.dew = 0,
  });

  final int minutes;
  final bool scrubbing;
  final bool forest;
  final bool visible;
  final int dew;

  @override
  State<IslandLandscape> createState() => _IslandLandscapeState();
}

class _IslandLandscapeState extends State<IslandLandscape>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late final _fade = AnimationController(vsync: this, value: 1);
  // RenderImage listens to opacity for paint invalidation. Replacing a
  // constant animation each frame can leave the cached photo unchanged.
  late final _alphas = List.generate(
    _photos.length,
    (i) => _fade.drive(Animatable<double>.fromCallback((t) => _alpha(i, t))),
  );
  // Mist moves a fraction of a point between updates. Do not keep the
  // GPU composing every glass surface at display refresh rate while idle.
  final _ambient = ValueNotifier<double>(0);
  final _elapsed = Stopwatch();
  Timer? _ambientTimer;
  late List<double> _to = _target;
  late List<double> _from = _to;
  late final _lakeFrames = Listenable.merge([_ambient, _fade]);
  final _loading = <int, Future<bool>>{};
  int _generation = 0;
  bool _foreground = true;
  bool _motionEnabled = true;

  List<double> get _target => widget.forest
      ? const [0.0, 0.0, 0.0, 0.0, 1.0]
      : [...islandSceneWeights(widget.minutes), 0.0];

  bool get _animate => _foreground && widget.visible && _motionEnabled;

  double _weight(int index, double t) =>
      t == 1 ? _to[index] : _from[index] + (_to[index] - _from[index]) * t;

  List<double> get _current =>
      List.generate(_photos.length, (i) => _weight(i, _fade.value));

  // Convert the target contribution to source-over alpha. The first
  // visible photograph is always opaque, even if a fade is interrupted.
  double _alpha(int index, double t) {
    final weight = _weight(index, t);
    if (weight <= 0) return 0;
    var sum = weight;
    for (var i = 0; i < index; i++) {
      sum += _weight(i, t);
    }
    return weight / sum;
  }

  @override
  void initState() {
    super.initState();
    _fade.addListener(_trimLayers);
    WidgetsBinding.instance.addObserver(this);
    final state = WidgetsBinding.instance.lifecycleState;
    _foreground = state == null || state == AppLifecycleState.resumed;
  }

  void _trimLayers() {
    if (_fade.value == 1 && _from != _to) setState(() => _from = _to);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncMotion();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motionEnabled =
        !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    _syncMotion();
  }

  @override
  void didUpdateWidget(IslandLandscape oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.visible != widget.visible) _syncMotion();
    if (oldWidget.forest != widget.forest ||
        oldWidget.minutes != widget.minutes) {
      _transition(_target, widget.scrubbing);
    }
  }

  void _syncMotion() {
    if (!_animate) {
      _elapsed.stop();
      _ambientTimer?.cancel();
      _ambientTimer = null;
      if (_fade.isAnimating) _fade.value = 1;
    } else if (_ambientTimer == null) {
      _elapsed.start();
      _ambientTimer = Timer.periodic(const Duration(milliseconds: 83), (_) {
        // The 28 s butterfly flight does not share the mist's 216 s loop.
        if (_fade.isAnimating) return;
        _ambient.value = _elapsed.elapsedMilliseconds / 1000;
      });
    }
  }

  // One decode per asset even when a scrub traverses the same boundary
  // several times before the first frame has arrived.
  Future<bool> _load(int index) => _loading.putIfAbsent(index, () async {
    var loaded = true;
    await precacheImage(
      AssetImage(_photos[index]),
      context,
      onError: (_, _) => loaded = false,
    );
    _loading.remove(index);
    return loaded;
  });

  Future<void> _transition(List<double> target, bool scrubbing) async {
    final request = ++_generation;
    final pending = [
      for (var i = 0; i < target.length; i++)
        if (target[i] > 0 && _to[i] == 0 && _weight(i, _fade.value) == 0)
          _load(i),
    ];
    if (pending.isNotEmpty && (await Future.wait(pending)).contains(false)) {
      return;
    }
    if (!mounted || request != _generation) return;
    // Keep the union of the two sets mounted. RenderImage and the lake
    // painter listen directly to the controller. There is no frame-by-frame
    // widget build, image resolution or stack layout during the dissolve.
    setState(() {
      _from = _current;
      _to = target;
      _fade.value = _animate ? 0 : 1;
    });
    if (!_animate) return;
    _fade.animateTo(
      1,
      duration: Duration(milliseconds: scrubbing ? 140 : 1200),
      curve: scrubbing ? Curves.easeOutCubic : Curves.easeInOut,
    );
  }

  double _contribution(int i) => _weight(i, _fade.value);

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ambientTimer?.cancel();
    _ambient.dispose();
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final highContrast = MediaQuery.highContrastOf(context);
    return ExcludeSemantics(
      child: IgnorePointer(
        child: ColoredBox(
          color: const Color(0xff10273e),
          child: Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    for (var i = 0; i < _photos.length; i++)
                      if (_to[i] > 0 || (_fade.value < 1 && _from[i] > 0))
                        Image.asset(
                          _photos[i],
                          key: ValueKey(_photos[i]),
                          fit: BoxFit.cover,
                          opacity: _alphas[i],
                          errorBuilder: (_, _, _) => const SizedBox.expand(),
                        ),
                  ],
                ),
              ),
              Center(
                child: FractionallySizedBox(
                  widthFactor: 1,
                  heightFactor: .24,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: _LakeLight(
                        _ambient,
                        frames: _lakeFrames,
                        weight: _contribution,
                        afterDark:
                            IslandPeriod.at(widget.minutes) ==
                            IslandPeriod.night,
                        dew: widget.dew,
                      ),
                    ),
                  ),
                ),
              ),
              if (highContrast)
                const ColoredBox(color: Color(0x66081629))
              else
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0x350b213f),
                        Color(0x000b213f),
                        Color(0x0007172d),
                        Color(0x2807172d),
                        Color(0x38061324),
                      ],
                      stops: [0, .28, .58, .66, 1],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Paint just the band between 38% and 62% of the screen. Neither the entire
/// photograph nor the glass controls need rebuilding for a ripple.
class _LakeLight extends CustomPainter {
  _LakeLight(
    this.clock, {
    required Listenable frames,
    required this.weight,
    required this.afterDark,
    required this.dew,
  }) : super(repaint: frames);

  final ValueNotifier<double> clock;
  final double Function(int) weight;
  double get dusk => weight(2);
  double get night => weight(3);
  double get forest => weight(4);
  final bool afterDark;
  final int dew;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    if (forest < 1) _paintLake(canvas, size);
    paintIslandWildlife(
      canvas,
      size,
      seconds: clock.value,
      dew: dew,
      afterDark: afterDark,
      night: night,
      dusk: dusk,
    );
  }

  void _paintLake(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height / .24;
    final seconds = clock.value;
    final breeze = .5 - .5 * math.cos(seconds * math.pi / 27);
    final fogWidth = 1.45 * w;
    final drift = -.27 * fogWidth * (1 - breeze);
    final density = (1 - night * .8) * (1 - forest);
    final brush = Paint();
    void mist(double x, double y, double width, double opacity, Color tint) {
      canvas.save();
      canvas.translate(drift + x * fogWidth, y * h);
      canvas.scale(width * fogWidth, .035 * h);
      brush.shader = ui.Gradient.radial(Offset.zero, 1, [
        tint.withValues(alpha: density * opacity),
        tint.withValues(alpha: 0),
      ]);
      canvas.drawCircle(Offset.zero, 1, brush);
      canvas.restore();
    }

    mist(.17, .069, .24, .12, const Color(0xfff3fdff));
    mist(.72, .073, .22, .18, const Color(0xffe0f7ff));

    // Project the window reflection through the same center crop as the lake.
    final sourceWidth = math.max(w, h / 2);
    final center = w * .5 - .038 * sourceWidth;
    final waterline = size.height * .5 + .01 * sourceWidth * 2;
    final ripple = .5 - .5 * math.cos(seconds * math.pi / 4);
    final strength = (.22 + .35 * night) * (1 - forest);
    final halfWidth = sourceWidth * .019 * (.65 + .5 * ripple);
    final depth = h * .074;
    brush
      ..strokeWidth = 1.4
      ..shader = ui.Gradient.linear(
        Offset(center - halfWidth, 0),
        Offset(center + halfWidth, 0),
        [
          const Color(0x00ffce92),
          const Color(0xffffce92).withValues(alpha: strength * .34),
          const Color(0x00ffce92),
        ],
        const [0.0, .5, 1.0],
      );
    for (double dy = 5 - ripple * 10; dy < depth; dy += 5) {
      if (dy < 0) continue;
      final y = waterline + dy;
      final falloff = math.sin(math.pi * dy / depth);
      brush.color = Colors.white.withValues(alpha: falloff);
      canvas.drawLine(
        Offset(center - halfWidth, y),
        Offset(center + halfWidth, y),
        brush,
      );
    }
  }

  @override
  bool shouldRepaint(_LakeLight oldDelegate) =>
      oldDelegate.clock != clock ||
      oldDelegate.dew != dew ||
      oldDelegate.afterDark != afterDark ||
      oldDelegate.weight != weight;
}
