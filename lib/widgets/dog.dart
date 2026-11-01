import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../state.dart';
import '../theme.dart';

/// Shiba de face, assis, foulard vert. [headOnly] ne montre que la tête (avatars).
/// [animated] : le chien respire, remue la queue et cligne des yeux.
class Dog extends StatefulWidget {
  final Companion companion;
  final double size;
  final bool headOnly, animated;
  const Dog(this.companion, {super.key, this.size = 120, this.headOnly = false, this.animated = false});

  @override
  State<Dog> createState() => _DogState();
}

class _DogState extends State<Dog> with SingleTickerProviderStateMixin {
  AnimationController? _c;

  @override
  void initState() {
    super.initState();
    if (widget.animated) {
      _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    Widget paint(double t) => CustomPaint(
        painter: ShibaPainter(widget.companion, t: t, headOnly: widget.headOnly),
        size: Size.square(widget.size));
    return SizedBox.square(
      dimension: widget.size,
      child: c == null
          ? paint(0)
          : AnimatedBuilder(
              animation: c,
              builder: (_, _) => Transform.translate(
                  offset: Offset(0, -widget.size * 0.012 * math.sin(c.value * 2 * math.pi)),
                  child: paint(c.value)),
            ),
    );
  }
}

class ShibaPainter extends CustomPainter {
  final Companion d;
  final double t; // 0..1, boucle d'animation (0 = immobile)
  final bool headOnly;
  ShibaPainter(this.d, {this.t = 0, this.headOnly = false});

  static const _ink = C.ink;
  static const _tongue = Color(0xFFE9857F);

  @override
  void paint(Canvas canvas, Size s) {
    if (headOnly) canvas.clipRect(Offset.zero & s);
    canvas.save();
    // Repère de 100 × 100 ; pour les avatars on recadre sur la tête.
    if (headOnly) {
      final k = s.width / 66;
      canvas.scale(k, k);
      canvas.translate(-17, -2);
    } else {
      canvas.scale(s.width / 100, s.height / 100);
    }

    final fur = Paint()..color = d.fur;
    final cream = Paint()..color = d.cream;
    final dark = Paint()..color = d.dark;
    final ink = Paint()..color = _ink;

    if (!headOnly) {
      // ombre au sol
      canvas.drawOval(Rect.fromCenter(center: const Offset(50, 96), width: 70, height: 7),
          Paint()..color = const Color(0x22174D39));
      // queue (remue légèrement), derrière le corps
      final wag = t == 0 ? 0.0 : math.sin(t * 4 * math.pi) * 0.16;
      canvas.save();
      canvas.translate(72, 84);
      canvas.rotate(wag);
      canvas.translate(-72, -84);
      canvas.drawPath(
          Path()
            ..moveTo(72, 86)
            ..cubicTo(96, 88, 99, 60, 84, 52),
          Paint()
            ..color = d.fur
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = 12);
      canvas.drawCircle(const Offset(84, 52), 5.4, cream);
      canvas.restore();
      // corps + poitrail
      canvas.drawOval(Rect.fromCenter(center: const Offset(50, 77), width: 58, height: 44), fur);
      canvas.drawOval(Rect.fromCenter(center: const Offset(50, 82), width: 32, height: 34), cream);
      // pattes avant
      for (final x in [41.0, 59.0]) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(x - 6, 80, 12, 16), const Radius.circular(6)), cream);
        canvas.drawOval(Rect.fromCenter(center: Offset(x, 95.5), width: 15, height: 7), cream);
        canvas.drawLine(Offset(x - 1.6, 94), Offset(x - 1.6, 97), dark..strokeWidth = 0.9);
        canvas.drawLine(Offset(x + 1.6, 94), Offset(x + 1.6, 97), dark..strokeWidth = 0.9);
      }
    }

    // foulard (sous le menton)
    canvas.drawPath(
        Path()
          ..moveTo(31, 60)
          ..lineTo(69, 60)
          ..quadraticBezierTo(62, 72, 50, 87)
          ..quadraticBezierTo(38, 72, 31, 60)
          ..close(),
        Paint()..color = C.green);
    canvas.drawCircle(const Offset(50, 72), 2.6, Paint()..color = const Color(0xFFF2C14E));

    // oreilles
    for (final mirror in [false, true]) {
      canvas.save();
      if (mirror) {
        canvas.translate(100, 0);
        canvas.scale(-1, 1);
      }
      canvas.drawPath(_earOuter, fur);
      canvas.drawPath(_earInner, dark);
      canvas.restore();
    }
    // tête large + joues crème
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 42), width: 64, height: 50), fur);
    canvas.drawCircle(const Offset(35, 51), 12.5, cream);
    canvas.drawCircle(const Offset(65, 51), 12.5, cream);
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 54), width: 32, height: 24), cream);
    // « sourcils » crème des shibas
    canvas.drawOval(Rect.fromCenter(center: const Offset(39, 33), width: 7, height: 4.6), cream);
    canvas.drawOval(Rect.fromCenter(center: const Offset(61, 33), width: 7, height: 4.6), cream);

    // yeux (clignement bref sur le cycle)
    final blink = t > 0.92 && t < 0.98;
    for (final x in [40.0, 60.0]) {
      if (blink) {
        canvas.drawLine(Offset(x - 3, 41), Offset(x + 3, 41),
            Paint()..color = _ink..strokeWidth = 1.6..strokeCap = StrokeCap.round);
      } else {
        canvas.drawCircle(Offset(x, 41), 3, ink);
        canvas.drawCircle(Offset(x + 1, 40), 0.95, Paint()..color = Colors.white);
      }
    }
    // museau, bouche, langue
    canvas.drawPath(
        Path()
          ..moveTo(46, 48)
          ..quadraticBezierTo(50, 47, 54, 48)
          ..quadraticBezierTo(53, 53, 50, 53)
          ..quadraticBezierTo(47, 53, 46, 48)
          ..close(),
        ink);
    canvas.drawOval(Rect.fromCenter(center: const Offset(50, 60.5), width: 6.4, height: 7.5), Paint()..color = _tongue);
    final mouth = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.5;
    canvas.drawLine(const Offset(50, 53), const Offset(50, 57), mouth);
    canvas.drawPath(
        Path()
          ..moveTo(50, 57)
          ..quadraticBezierTo(46, 60.5, 42.5, 57),
        mouth);
    canvas.drawPath(
        Path()
          ..moveTo(50, 57)
          ..quadraticBezierTo(54, 60.5, 57.5, 57),
        mouth);
    canvas.restore();
  }

  // Oreille droite (la gauche est son reflet).
  static final _earOuter = Path()
    ..moveTo(58, 20)
    ..quadraticBezierTo(69, 0, 78, 2)
    ..quadraticBezierTo(87, 16, 82, 38)
    ..quadraticBezierTo(70, 31, 58, 20)
    ..close();
  static final _earInner = Path()
    ..moveTo(64, 21)
    ..quadraticBezierTo(70, 9, 75, 10)
    ..quadraticBezierTo(79, 19, 77, 30)
    ..quadraticBezierTo(70, 27, 64, 21)
    ..close();

  @override
  bool shouldRepaint(ShibaPainter o) => o.d != d || o.t != t || o.headOnly != headOnly;
}
