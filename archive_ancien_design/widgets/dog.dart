import 'dart:math' as math;
import 'package:flutter/material.dart';

const _ink = Color(0xFF12223D);
const _collar = Color(0xFF2F6FED);

/// Chien statique, de profil (marche) ou assis de face.
class Dog extends StatelessWidget {
  final Color color, dark;
  final double size;
  final bool sitting;
  const Dog(
      {super.key,
      required this.color,
      required this.dark,
      this.size = 100,
      this.sitting = false});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size * (sitting ? 1.0 : 0.7),
        child: CustomPaint(
            painter: sitting ? SitPainter(color, dark) : SidePainter(color, dark, 0)),
      );
}

/// Chien de profil qui marche : pattes en alternance, corps qui rebondit, queue qui remue.
class WalkingDog extends StatefulWidget {
  final Color color, dark;
  final double size;
  final Duration step;
  const WalkingDog(
      {super.key,
      required this.color,
      required this.dark,
      this.size = 160,
      this.step = const Duration(milliseconds: 700)});
  @override
  State<WalkingDog> createState() => _WalkingDogState();
}

class _WalkingDogState extends State<WalkingDog> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: widget.step)..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: widget.size,
        height: widget.size * 0.7,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, _) => CustomPaint(
              painter: SidePainter(widget.color, widget.dark, _c.value * 2 * math.pi)),
        ),
      );
}

class SidePainter extends CustomPainter {
  final Color c, d;
  final double phase; // radians ; 0 = immobile
  SidePainter(this.c, this.d, this.phase);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final walking = phase != 0;
    final bob = walking ? -h * 0.015 * (1 + math.cos(phase * 2)) : 0.0;
    final swing = walking ? math.sin(phase) * 0.45 : 0.0;
    final fill = Paint()..color = c;
    final shade = Paint()..color = d;
    final navy = Paint()..color = _ink;

    void leg(double x, double angle, Paint p) {
      canvas.save();
      canvas.translate(w * (x + 0.03), h * 0.66 + bob);
      canvas.rotate(angle);
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(-w * 0.03, 0, w * 0.06, h * 0.34), Radius.circular(w * 0.03)),
          p);
      canvas.restore();
    }

    // tail (wag)
    final wag = walking ? math.sin(phase * 2) * 0.08 : 0.0;
    canvas.drawPath(
        Path()
          ..moveTo(w * 0.27, h * (0.58 + wag) + bob)
          ..quadraticBezierTo(w * 0.07, h * (0.48 + wag), w * (0.1 + wag), h * 0.22 + bob),
        Paint()
          ..color = d
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w * 0.05);

    // far legs (darker), then body, then near legs
    leg(0.34, -swing, shade);
    leg(0.66, swing, shade);
    canvas.save();
    canvas.translate(0, bob);
    canvas.drawOval(Rect.fromLTWH(w * 0.2, h * 0.37, w * 0.6, h * 0.4), fill);
    canvas.restore();
    leg(0.26, swing, fill);
    leg(0.6, -swing, fill);

    canvas.save();
    canvas.translate(0, bob);
    // head, muzzle
    canvas.drawCircle(Offset(w * 0.76, h * 0.3), w * 0.145, fill);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.82, h * 0.3, w * 0.14, h * 0.15), Radius.circular(w * 0.07)),
        fill);
    // floppy ear
    canvas.drawPath(
        Path()
          ..moveTo(w * 0.7, h * 0.17)
          ..quadraticBezierTo(w * 0.6, h * 0.25, w * 0.67, h * 0.47)
          ..quadraticBezierTo(w * 0.76, h * 0.42, w * 0.75, h * 0.2)
          ..close(),
        shade);
    // eye + highlight, nose
    canvas.drawCircle(Offset(w * 0.81, h * 0.27), w * 0.02, navy);
    canvas.drawCircle(Offset(w * 0.815, h * 0.262), w * 0.006, Paint()..color = Colors.white);
    canvas.drawOval(Rect.fromLTWH(w * 0.93, h * 0.3, w * 0.05, h * 0.05), navy);
    // collar + tag
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.56, h * 0.36, w * 0.1, h * 0.1).shift(Offset.zero), const Radius.circular(6)),
        Paint()..color = _collar);
    canvas.drawCircle(Offset(w * 0.61, h * 0.5), w * 0.016, Paint()..color = const Color(0xFFFFC857));
    canvas.restore();
  }

  @override
  bool shouldRepaint(SidePainter o) => o.c != c || o.d != d || o.phase != phase;
}

class SitPainter extends CustomPainter {
  final Color c, d;
  SitPainter(this.c, this.d);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final fill = Paint()..color = c;
    final shade = Paint()..color = d;
    final navy = Paint()..color = _ink;
    // tail
    canvas.drawPath(
        Path()
          ..moveTo(w * 0.22, h * 0.9)
          ..quadraticBezierTo(w * 0.04, h * 0.78, w * 0.12, h * 0.58),
        Paint()
          ..color = d
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = w * 0.055);
    // haunches + chest
    canvas.drawOval(Rect.fromLTWH(w * 0.14, h * 0.66, w * 0.72, h * 0.34), fill);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.33, h * 0.38, w * 0.34, h * 0.56), Radius.circular(w * 0.12)),
        fill);
    // front legs
    for (final x in [0.36, 0.55]) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(w * x, h * 0.62, w * 0.09, h * 0.35), Radius.circular(w * 0.045)),
          shade..color = d.withValues(alpha: 0.55));
    }
    // head
    canvas.drawCircle(Offset(w * 0.5, h * 0.25), w * 0.2, fill);
    for (final dx in [0.27, 0.63]) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(w * dx, h * 0.1, w * 0.1, h * 0.32), Radius.circular(w * 0.05)),
          Paint()..color = d);
    }
    // muzzle, nose, mouth
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.5, h * 0.31), width: w * 0.18, height: h * 0.13),
        Paint()..color = const Color(0xFFFFC48C));
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.5, h * 0.28), width: w * 0.06, height: h * 0.04), navy);
    canvas.drawPath(
        Path()
          ..moveTo(w * 0.46, h * 0.325)
          ..quadraticBezierTo(w * 0.5, h * 0.36, w * 0.54, h * 0.325),
        Paint()
          ..color = _ink
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 2);
    // eyes
    for (final dx in [0.41, 0.59]) {
      canvas.drawCircle(Offset(w * dx, h * 0.22), w * 0.02, navy);
      canvas.drawCircle(Offset(w * dx + 1.5, h * 0.213), w * 0.006, Paint()..color = Colors.white);
    }
    // collar + tag
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(w * 0.35, h * 0.43, w * 0.3, h * 0.05), const Radius.circular(8)),
        Paint()..color = _collar);
    canvas.drawCircle(Offset(w * 0.5, h * 0.5), w * 0.02, Paint()..color = const Color(0xFFFFC857));
  }

  @override
  bool shouldRepaint(SitPainter o) => o.c != c || o.d != d;
}
