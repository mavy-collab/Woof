import 'package:flutter/material.dart';
import '../theme.dart';

/// Rue en perspective (placeholder du flux caméra).
class StreetScene extends StatelessWidget {
  const StreetScene({super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _StreetPainter());
}

void _sky(Canvas canvas, Size s) {
  canvas.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF9DBBDA), Color(0xFFD6E4F0)])
            .createShader(Offset.zero & s));
  canvas.drawCircle(Offset(s.width * 0.78, s.height * 0.12), 38,
      Paint()..color = const Color(0x66FFFFFF)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));
}

void _windows(Canvas canvas, Rect area, {int cols = 3, int rows = 4}) {
  final p = Paint()..color = const Color(0xFF7D8FA6);
  final cw = area.width / (cols * 2 - 1), ch = area.height / (rows * 2 - 1);
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(area.left + c * cw * 2, area.top + r * ch * 2, cw, ch), const Radius.circular(3)),
          p);
    }
  }
}

void _vignette(Canvas canvas, Size s) {
  canvas.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = RadialGradient(
                center: const Alignment(0, 0.1),
                radius: 1.1,
                colors: [Colors.transparent, Colors.black.withValues(alpha: 0.22)])
            .createShader(Offset.zero & s));
}

class _StreetPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    _sky(canvas, s);
    // immeubles latéraux
    canvas.drawPath(
        Path()..moveTo(0, h * 0.12)..lineTo(w * 0.38, h * 0.36)..lineTo(w * 0.38, h * 0.46)..lineTo(0, h * 0.5)..close(),
        Paint()..color = const Color(0xFF9A8774));
    canvas.drawPath(
        Path()..moveTo(w, h * 0.08)..lineTo(w * 0.62, h * 0.36)..lineTo(w * 0.62, h * 0.46)..lineTo(w, h * 0.5)..close(),
        Paint()..color = const Color(0xFFCDBDA7));
    _windows(canvas, Rect.fromLTWH(w * 0.04, h * 0.27, w * 0.24, h * 0.14), rows: 3);
    _windows(canvas, Rect.fromLTWH(w * 0.72, h * 0.24, w * 0.22, h * 0.16), rows: 3);
    // sol : trottoirs puis chaussée piétonne
    canvas.drawRect(Rect.fromLTWH(0, h * 0.46, w, h * 0.54), Paint()..color = const Color(0xFFA9ABB1));
    final vx = w * 0.5, vy = h * 0.42;
    canvas.drawPath(
        Path()..moveTo(vx - 36, vy + h * 0.04)..lineTo(vx + 36, vy + h * 0.04)..lineTo(w * 0.88, h)..lineTo(w * 0.12, h)..close(),
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFD2D0CA), Color(0xFFC0BEB7)])
              .createShader(Offset.zero & s));
    for (final left in [true, false]) {
      canvas.drawPath(
          Path()
            ..moveTo(left ? 0 : w, h * 0.7)
            ..lineTo(left ? w * 0.1 : w * 0.9, h)
            ..lineTo(left ? 0 : w, h)
            ..close(),
          Paint()..color = const Color(0xFF8A9871));
    }
    // points de guidage lumineux
    for (var i = 0; i < 6; i++) {
      final t = i / 5;
      final c = Offset(w * (0.55 - 0.05 * t), h * (0.47 + 0.4 * t * t + 0.1 * t));
      final r = 5 + 8 * t;
      canvas.drawCircle(c, r * 2, Paint()..color = C.lime.withValues(alpha: 0.2));
      canvas.drawCircle(c, r, Paint()..color = C.lime);
      canvas.drawCircle(c.translate(-r * 0.25, -r * 0.25), r * 0.3, Paint()..color = Colors.white.withValues(alpha: 0.6));
    }
    _vignette(canvas, s);
  }

  @override
  bool shouldRepaint(_) => false;
}

class CrossingScene extends StatelessWidget {
  const CrossingScene({super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _CrossingPainter());
}

class _CrossingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    _sky(canvas, s);
    canvas.drawRect(Rect.fromLTWH(0, h * 0.21, w, h * 0.27), Paint()..color = const Color(0xFFBBAA96));
    _windows(canvas, Rect.fromLTWH(w * 0.07, h * 0.27, w * 0.6, h * 0.12), cols: 4, rows: 2);
    canvas.drawRect(Rect.fromLTWH(0, h * 0.47, w, h * 0.24), Paint()..color = const Color(0xFF6E7178));
    canvas.drawRect(Rect.fromLTWH(0, h * 0.71, w, h * 0.29), Paint()..color = const Color(0xFFC9C8C3));
    final stripe = Paint()..color = const Color(0xFFF2F2EE);
    for (var i = 0; i < 4; i++) {
      final y = h * (0.485 + i * 0.045);
      final inset = w * (0.24 - i * 0.04);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(inset, y, w - 2 * inset, h * 0.03), const Radius.circular(3)),
          stripe);
    }
    // feu rouge avec halo
    canvas.drawRect(Rect.fromLTWH(w * 0.82, h * 0.3, w * 0.04, h * 0.25), Paint()..color = const Color(0xFF3D414B));
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.78, h * 0.29 - 20, w * 0.09, h * 0.1), const Radius.circular(10)),
        Paint()..color = const Color(0xFF22252C));
    final red = Offset(w * 0.825, h * 0.29 + 8);
    canvas.drawCircle(red, 26, Paint()..color = const Color(0x55E5484D)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
    canvas.drawCircle(red, 14, Paint()..color = const Color(0xFFE5484D));
    canvas.drawCircle(Offset(w * 0.825, h * 0.29 + 44), 14, Paint()..color = const Color(0xFF3D414B));
    _vignette(canvas, s);
  }

  @override
  bool shouldRepaint(_) => false;
}
