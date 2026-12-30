import 'dart:math' as math;

import 'package:flutter/material.dart';

enum IslandGlyph {
  tail,
  expand,
  collapse,
  focus,
  breath,
  meditate,
  sleep,
  wave,
  rain,
  stream,
  play,
  pause,
  down,
  close,
  check,
  sun,
  moon,
}

/// The enclosing button supplies its label and hit area.
class IslandIcon extends StatelessWidget {
  const IslandIcon(
    this.glyph, {
    super.key,
    this.size = 24,
    this.color = Colors.white,
  });

  final IslandGlyph glyph;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _IslandIconPainter(glyph, color),
    );
  }
}

// The prototype uses a 24 × 24 viewBox. Timer, Wind, Maximize, Minimize,
// ChevronDown, X, Check, Sun and Moon are adapted from Lucide (ISC / MIT).
class _IslandIconPainter extends CustomPainter {
  const _IslandIconPainter(this.glyph, this.color);

  final IslandGlyph glyph;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 24);
    if (glyph == IslandGlyph.tail) {
      _paintTail(canvas);
    } else {
      _paintSymbol(canvas, size.width);
    }
    canvas.restore();
  }

  void _paintSymbol(Canvas canvas, double width) {
    final ink = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = switch (glyph) {
        IslandGlyph.expand || IslandGlyph.collapse => 1.8,
        IslandGlyph.focus ||
        IslandGlyph.breath ||
        IslandGlyph.meditate ||
        IslandGlyph.sleep => 1.45,
        IslandGlyph.wave => 2.2,
        IslandGlyph.play => 2,
        IslandGlyph.pause => 3.25,
        IslandGlyph.down when width == 17 => 2,
        _ => 1.65,
      }
      ..color = color;
    final path = Path();

    switch (glyph) {
      case IslandGlyph.tail:
        return;
      case IslandGlyph.expand:
      case IslandGlyph.collapse:
        path.moveTo(8, 3);
        if (glyph == IslandGlyph.expand) {
          path
            ..lineTo(5, 3)
            ..arcToPoint(
              const Offset(3, 5),
              radius: const Radius.circular(2),
              clockwise: false,
            )
            ..lineTo(3, 8);
        } else {
          path
            ..lineTo(8, 6)
            ..arcToPoint(const Offset(6, 8), radius: const Radius.circular(2))
            ..lineTo(3, 8);
        }
        for (var i = 0; i < 4; i++) {
          canvas.drawPath(path, ink);
          canvas.translate(24, 0);
          canvas.rotate(math.pi / 2);
        }
        return;
      case IslandGlyph.focus:
        path
          ..moveTo(10, 2)
          ..lineTo(14, 2)
          ..moveTo(12, 14)
          ..lineTo(15, 11)
          ..addOval(const Rect.fromLTWH(4, 6, 16, 16));
      case IslandGlyph.breath:
        path
          ..moveTo(12.8, 19.6)
          ..arcToPoint(
            const Offset(14, 16),
            radius: const Radius.circular(2),
            largeArc: true,
            clockwise: false,
          )
          ..lineTo(2, 16)
          ..moveTo(17.5, 8)
          ..arcToPoint(
            const Offset(19.5, 12),
            radius: const Radius.circular(2.5),
            largeArc: true,
          )
          ..lineTo(2, 12)
          ..moveTo(9.8, 4.4)
          ..arcToPoint(
            const Offset(11, 8),
            radius: const Radius.circular(2),
            largeArc: true,
          )
          ..lineTo(2, 8);
      case IslandGlyph.meditate:
        path
          ..moveTo(12, 20.5)
          ..cubicTo(7, 17, 5.9, 10.8, 12, 3.3)
          ..cubicTo(17.9, 10.8, 17.3, 16.8, 12, 20.5)
          ..close()
          ..moveTo(12, 20.5)
          ..cubicTo(5.9, 20.5, 1, 16.2, 1, 7.5)
          ..cubicTo(3, 7.6, 5.9, 8.5, 8.3, 10.6)
          ..moveTo(12, 20.5)
          ..cubicTo(18.1, 20.5, 23, 16.2, 23, 7.5)
          ..cubicTo(21, 7.6, 18.1, 8.5, 15.7, 10.6);
      case IslandGlyph.sleep:
        path
          ..moveTo(15, 1.4)
          ..arcToPoint(
            const Offset(21.4, 12.2),
            radius: const Radius.circular(7.5),
            largeArc: true,
            clockwise: false,
          )
          ..arcToPoint(const Offset(15, 1.4), radius: const Radius.circular(8))
          ..close()
          ..moveTo(1, 18)
          ..cubicTo(4, 16, 7, 17, 10, 18)
          ..cubicTo(13, 19, 16, 20, 21, 18)
          ..moveTo(3, 21.6)
          ..cubicTo(6, 19.6, 9, 20.6, 12, 21.6)
          ..cubicTo(15, 22.6, 18, 23.6, 22, 21.6);
      case IslandGlyph.wave:
        path
          ..moveTo(2, 10)
          ..lineTo(2, 14)
          ..moveTo(7, 6)
          ..lineTo(7, 18)
          ..moveTo(12, 2)
          ..lineTo(12, 22)
          ..moveTo(17, 6)
          ..lineTo(17, 18)
          ..moveTo(22, 10)
          ..lineTo(22, 14);
        canvas.drawCircle(const Offset(22, 6), 1.1, Paint()..color = color);
      case IslandGlyph.rain:
        path
          ..moveTo(7, 15)
          ..cubicTo(0, 15, 0, 6, 7, 6.5)
          ..cubicTo(9, 0, 18, 2, 18, 8)
          ..cubicTo(23.5, 8, 23.5, 15, 18, 15)
          ..moveTo(10, 13)
          ..lineTo(8, 18)
          ..moveTo(14, 13)
          ..lineTo(11, 21)
          ..moveTo(16, 16.5)
          ..lineTo(14.8, 20);
      case IslandGlyph.stream:
        for (final y in [7.0, 12.0, 17.0]) {
          path
            ..moveTo(2, y)
            ..cubicTo(6, y - 5, 9, y + 5, 13, y)
            ..cubicTo(17, y - 5, 19, y + 3, 22, y);
        }
      case IslandGlyph.play:
        path
          ..moveTo(7, 4.5)
          ..lineTo(7, 19.5)
          ..lineTo(19, 12)
          ..close();
        canvas.drawPath(path, Paint()..color = color);
      case IslandGlyph.pause:
        path
          ..moveTo(8, 4.5)
          ..lineTo(8, 19.5)
          ..moveTo(16, 4.5)
          ..lineTo(16, 19.5);
      case IslandGlyph.down:
        path
          ..moveTo(6, 9)
          ..lineTo(12, 15)
          ..lineTo(18, 9);
      case IslandGlyph.close:
        path
          ..moveTo(18, 6)
          ..lineTo(6, 18)
          ..moveTo(6, 6)
          ..lineTo(18, 18);
      case IslandGlyph.check:
        path
          ..moveTo(20, 6)
          ..lineTo(9, 17)
          ..lineTo(4, 12);
      case IslandGlyph.sun:
        canvas.translate(12, 12);
        canvas.drawCircle(Offset.zero, 4, ink);
        for (var i = 0; i < 8; i++) {
          canvas.drawLine(const Offset(0, -10), const Offset(0, -8), ink);
          canvas.rotate(math.pi / 4);
        }
        return;
      case IslandGlyph.moon:
        path
          ..moveTo(20.985, 12.486)
          ..arcToPoint(
            const Offset(11.512, 3.014),
            radius: const Radius.circular(9),
            largeArc: true,
          )
          ..relativeCubicTo(.405, -.022, .617, .46, .402, .803)
          ..arcToPoint(
            const Offset(20.182, 12.085),
            radius: const Radius.circular(6),
            clockwise: false,
          )
          ..relativeCubicTo(.344, -.215, .825, -.004, .803, .401);
    }
    canvas.drawPath(path, ink);
  }

  void _paintTail(Canvas canvas) {
    const background = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment(.5, 1),
      colors: [Color(0xffe7c3a9), Color(0xff917d8c)],
    );
    const fur = LinearGradient(
      begin: Alignment(.3, -1),
      end: Alignment(-.4, 1),
      colors: [Color(0xfffffcf1), Color(0xfffbebdf), Color(0xffe9cac6)],
      stops: [0, .55, 1],
    );
    canvas.drawCircle(
      const Offset(12, 12),
      12,
      Paint()
        ..shader = background.createShader(const Rect.fromLTWH(0, 0, 24, 24)),
    );
    final plume = Path()
      ..moveTo(7, 12.9)
      ..cubicTo(5, 6.8, 11.1, 4.5, 15.1, 6.1)
      ..lineTo(14, 5.3)
      ..relativeCubicTo(6.7, 1.4, 8, 8.5, 3.2, 13.3)
      ..relativeLineTo(.4, -1.5)
      ..relativeCubicTo(-2.6, 3.3, -7.9, 3.5, -10.9, 1.6)
      ..relativeCubicTo(4.5, 1, 9, -2.1, 8.5, -5.3)
      ..relativeLineTo(-.2, 1.2)
      ..cubicTo(14.8, 10.4, 10, 9.1, 8, 12)
      ..relativeLineTo(.6, -1.6)
      ..close();
    canvas.drawPath(
      plume,
      Paint()..shader = fur.createShader(const Rect.fromLTRB(6.6, 5.3, 20, 20)),
    );
    final sheen = Path()
      ..moveTo(6, 18)
      ..relativeCubicTo(8, 3.1, 14, -5.7, 9, -9)
      ..moveTo(7, 10)
      ..relativeCubicTo(5, -8, 17.5, .8, 8, 8);
    canvas.drawPath(
      sheen,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = .36
        ..color = const Color(0x88ffffff),
    );
  }

  @override
  bool shouldRepaint(_IslandIconPainter oldDelegate) =>
      oldDelegate.glyph != glyph || oldDelegate.color != color;
}
