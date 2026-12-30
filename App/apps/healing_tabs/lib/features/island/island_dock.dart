import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/haptics/healing_haptics.dart';

/// The parent places the capsule above the home indicator. Only the parent
/// owns the selected tab: tracking a finger never constructs another page.
class IslandDock extends StatefulWidget {
  const IslandDock({super.key, required this.index, required this.onChanged})
    : assert(index >= 0 && index < 3);

  final int index;
  final ValueChanged<int> onChanged;

  @override
  State<IslandDock> createState() => _IslandDockState();
}

class _IslandDockState extends State<IslandDock> {
  static const _labels = ['小岛', '声音', '足迹'];
  static const _inset = 5.0;
  final _nodes = List.generate(_labels.length, (_) => FocusNode());
  int? _pointer;
  Offset _origin = Offset.zero;
  double? _slide;
  int? _focus, _pressed;

  @override
  void dispose() {
    for (final node in _nodes) {
      node.dispose();
    }
    super.dispose();
  }

  void _select(int index) {
    if (index != widget.index) widget.onChanged(index);
  }

  void _down(PointerDownEvent event, Size size) {
    if (_pointer != null || event.buttons != 1) return;
    _pointer = event.pointer;
    _origin = event.localPosition;
    setState(() => _pressed = _position(_origin, size)?.round());
  }

  double? _position(Offset point, Size size) {
    if (point.dx < -15 ||
        point.dx > size.width + 15 ||
        point.dy < -16 ||
        point.dy > size.height + 16) {
      return null;
    }
    return ((point.dx - _inset) * 3 / (size.width - 2 * _inset) - .5).clamp(
      0.0,
      2.0,
    );
  }

  void _move(PointerMoveEvent event, Size size) {
    if (event.pointer != _pointer) return;
    final point = _position(event.localPosition, size);
    final slot = point?.round();
    final dragging =
        _slide != null || (event.localPosition.dx - _origin.dx).abs() > 6;
    final target = dragging ? point ?? widget.index.toDouble() : null;
    if (dragging && slot != null && _pressed != slot) {
      HealingHaptics.selection();
    }
    if (_pressed != slot || _slide != target) {
      setState(() {
        _pressed = slot;
        _slide = target;
      });
    }
  }

  void _finish(PointerEvent event, Size size) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    final wasDragging = _slide != null;
    setState(() {
      _pressed = null;
      _slide = null;
    });
    if (event is! PointerUpEvent) return;
    if (!wasDragging && (event.localPosition.dy - _origin.dy).abs() > 38) {
      return;
    }
    final position = _position(event.localPosition, size);
    if (position != null) _select(position.round());
  }

  KeyEventResult _key(int i, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter || key == LogicalKeyboardKey.space) {
      _select(i);
    } else if (key == LogicalKeyboardKey.arrowLeft ||
        key == LogicalKeyboardKey.arrowRight) {
      final next = (i + (key == LogicalKeyboardKey.arrowLeft ? -1 : 1)) % 3;
      _nodes[next].requestFocus();
      _select(next);
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final contrast = MediaQuery.highContrastOf(context);
    final still = MediaQuery.disableAnimationsOf(context);
    final dark = contrast || widget.index == 0;
    final ink = dark ? Colors.white : const Color(0xff162333);
    final blur = dark ? 10.0 : 24.0;
    final held = _slide != null;

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = constraints.biggest;
        return DecoratedBox(
          decoration: const ShapeDecoration(
            shape: StadiumBorder(),
            shadows: [
              BoxShadow(
                color: Color(0x16102C46),
                offset: Offset(0, 6),
                blurRadius: 24,
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(size.height / 2),
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (event) => _down(event, size),
              onPointerMove: (event) => _move(event, size),
              onPointerUp: (event) => _finish(event, size),
              onPointerCancel: (event) => _finish(event, size),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // Limit the expensive capture to this pill. The inner lens is
                  // painted over the same glass without a second backdrop pass.
                  if (!contrast)
                    BackdropFilter(
                      filter: ui.ImageFilter.blur(sigmaX: blur, sigmaY: blur),
                      child: const SizedBox.expand(),
                    ),
                  TweenAnimationBuilder<double>(
                    duration: still || held
                        ? Duration.zero
                        : const Duration(milliseconds: 520),
                    curve: const Cubic(.21, .93, .29, 1.11),
                    tween: Tween(end: _slide ?? widget.index.toDouble()),
                    builder: (context, position, _) =>
                        TweenAnimationBuilder<double>(
                          duration: still
                              ? Duration.zero
                              : Duration(milliseconds: held ? 210 : 320),
                          curve: Curves.easeOutCubic,
                          tween: Tween(end: held && !still ? 1.0 : 0.0),
                          builder: (context, lift, _) => CustomPaint(
                            painter: _Glass(
                              widget.index,
                              contrast,
                              position,
                              lift,
                            ),
                          ),
                        ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: _inset),
                    child: Row(
                      children: [
                        for (var i = 0; i < _labels.length; i++)
                          Expanded(child: _tab(context, i, ink)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _tab(BuildContext context, int i, Color ink) {
    final selected = i == widget.index;
    final pressed = i == _pressed;
    final still = MediaQuery.disableAnimationsOf(context);
    final active = (_slide?.round() ?? widget.index) == i;
    if (!active && !MediaQuery.highContrastOf(context)) {
      ink = ink.withValues(alpha: .86);
    }
    final large = MediaQuery.textScalerOf(context).scale(12) > 21;
    return Semantics(
      container: true,
      selected: selected,
      button: true,
      label: _labels[i],
      onTap: () => _select(i),
      excludeSemantics: true,
      child: Focus(
        focusNode: _nodes[i],
        onKeyEvent: (_, event) => _key(i, event),
        onFocusChange: (focused) => setState(() => _focus = focused ? i : null),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: _inset),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: StadiumBorder(
                side: _focus == i
                    ? BorderSide(color: ink, width: 1.5)
                    : BorderSide.none,
              ),
            ),
            child: Center(
              child: AnimatedScale(
                scale: still
                    ? 1
                    : pressed
                    ? .934
                    : active
                    ? 1.04
                    : 1,
                duration: still
                    ? Duration.zero
                    : Duration(milliseconds: pressed ? 90 : 250),
                curve: pressed ? Curves.easeOut : Curves.easeOutBack,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!large) ...[
                        CustomPaint(
                          size: const Size.square(23),
                          painter: _DockGlyph(i, ink),
                        ),
                        const SizedBox(height: 2),
                      ],
                      Text(
                        _labels[i],
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.3,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.w500,
                          color: ink,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A translucent wash, a directional rim, and an independent sheen on the
/// raised lens. The gradient moves in lens coordinates while scrubbing.
class _Glass extends CustomPainter {
  const _Glass(this.index, this.contrast, this.position, this.lift);
  final int index;
  final bool contrast;
  final double position;
  final double lift;

  static const _dark = LinearGradient(
    begin: Alignment(-1, -.67),
    end: Alignment(1, .67),
    colors: [Color(0x32eaf5ff), Color(0x12d9e6ee), Color(0x24dfedf5)],
    stops: [0, .52, 1],
  );
  static const _light = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xbdffffff), Color(0x9adee8ef)],
  );
  static const _island = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0x4fc6e3ff), Color(0x2dc9e5ff), Color(0x35ffffff)],
    stops: [0, .6, 1],
  );
  static const _sounds = LinearGradient(
    colors: [Color(0x99bcddda), Color(0x63a4cbc4)],
  );
  static const _prints = LinearGradient(
    colors: [Color(0x9ccbdae8), Color(0x66b8cde6)],
  );
  static const _rim = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [
      Color(0x99ffffff),
      Color(0x1effffff),
      Color(0x00e4f6ff),
      Color(0x44d6efff),
    ],
    stops: [0, .29, .77, 1],
  );

  void _outline(Canvas canvas, RRect shape) {
    canvas.drawRRect(
      shape.deflate(contrast ? .7 : .35),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = contrast ? 1.4 : .7
        ..color = Colors.white
        ..shader = contrast ? null : _rim.createShader(shape.outerRect),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final capsule = RRect.fromRectAndRadius(
      rect,
      Radius.circular(size.height / 2),
    );
    const gap = _IslandDockState._inset;
    final slot = (size.width - gap * 2) / 3;
    final bounds = Rect.fromCenter(
      center: Offset(gap + (position + .5) * slot, size.height / 2),
      width: slot * (1 + .07 * lift),
      height: (size.height - 2 * gap) * (1 + .15 * lift),
    );
    final lens = RRect.fromRectAndRadius(
      bounds,
      Radius.circular(bounds.height / 2),
    );
    if (contrast) {
      canvas.drawRRect(capsule, Paint()..color = const Color(0xff1a2b40));
      canvas.drawRRect(lens, Paint()..color = const Color(0xff345477));
      _outline(canvas, lens);
      return;
    }
    final surface = index == 0 ? _dark : _light;
    canvas.drawRRect(capsule, Paint()..shader = surface.createShader(rect));
    _outline(canvas, capsule);

    canvas.drawRRect(
      lens.shift(const Offset(0, 3)),
      Paint()
        ..color = const Color(0x2110283b)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    final fill = [_island, _sounds, _prints][index];
    canvas.drawRRect(lens, Paint()..shader = fill.createShader(bounds));
    final spot = Offset(
      bounds.left + bounds.width * (.25 + (position * .36 - .15) * lift),
      bounds.top,
    );
    canvas.drawRRect(
      lens,
      Paint()
        ..shader = ui.Gradient.radial(spot, bounds.width * .58, [
          Colors.white.withValues(alpha: .21 + .18 * lift),
          const Color(0x00ffffff),
        ]),
    );
    // The outer blur of a cutout falls inward over the edge of the lens.
    canvas.save();
    canvas.clipRRect(lens);
    final edge = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(bounds.inflate(20))
      ..addRRect(lens.deflate(1));
    canvas.drawPath(
      edge,
      Paint()
        ..color = const Color(0x34eaf5ff)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Glass old) =>
      old.index != index ||
      old.contrast != contrast ||
      old.position != position ||
      old.lift != lift;
}

/// Same 24-unit paths as the island, waveform and leaf in the approved design.
class _DockGlyph extends CustomPainter {
  const _DockGlyph(this.index, this.ink);
  final int index;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24);
    final pen = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.6;
    switch (index) {
      case 0:
        final pines = Path()
          ..moveTo(2, 17.3)
          ..quadraticBezierTo(6, 15.2, 9.4, 15.4)
          ..lineTo(9.4, 12.5)
          ..lineTo(6.1, 12.5)
          ..lineTo(8.2, 9.3)
          ..lineTo(7.1, 9.3)
          ..lineTo(10, 4.3)
          ..lineTo(13, 9.3)
          ..lineTo(11.8, 9.3)
          ..lineTo(13.9, 12.5)
          ..lineTo(10.5, 12.5)
          ..lineTo(10.5, 15.3)
          ..lineTo(16.5, 14.8)
          ..lineTo(16.5, 10.8)
          ..lineTo(13.4, 10.8)
          ..lineTo(15.4, 7.5)
          ..lineTo(14, 7.5)
          ..lineTo(17.1, 1.6)
          ..lineTo(20.3, 7.5)
          ..lineTo(19, 7.5)
          ..lineTo(21.3, 10.8)
          ..lineTo(17.8, 10.8)
          ..lineTo(17.8, 15)
          ..lineTo(22.3, 17.5)
          ..close();
        canvas.drawPath(pines, Paint()..color = ink);
        canvas.drawPath(
          Path()
            ..moveTo(2, 20.2)
            ..cubicTo(6.2, 21.9, 9.5, 18.9, 13.1, 20.2)
            ..cubicTo(16.7, 21.5, 18.3, 20.8, 22, 20.2),
          pen,
        );
      case 1:
        pen.strokeWidth = 2.2;
        for (var i = 0; i < 5; i++) {
          final x = 2.0 + i * 5;
          final r = 10.0 - (2 - i).abs() * 4;
          canvas.drawLine(Offset(x, 12 - r), Offset(x, 12 + r), pen);
        }
      case 2:
        canvas.drawPath(
          Path()
            ..moveTo(5.6, 18.4)
            ..cubicTo(-1, 10.2, 8, 2, 22, 2)
            ..cubicTo(22, 16, 14, 25, 5.6, 18.4)
            ..close()
            ..moveTo(2, 22)
            ..lineTo(15.5, 8.5),
          pen,
        );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DockGlyph old) => old.ink != ink || old.index != index;
}
