import 'package:flutter/material.dart';
import '../theme.dart';

/// Carte illustrée (en attendant l'API Maps) : îlots, parc, tracé vert, repères.
/// [progress] (0 → 1) place l'utilisateur le long de l'itinéraire.
class MapArt extends StatelessWidget {
  final double progress;
  final String youLabel;
  const MapArt({super.key, this.progress = 0, this.youLabel = 'Vous êtes ici'});

  // Tracé en fractions de la carte (largeur, hauteur).
  static const _route = [Offset(.25, .27), Offset(.25, .63), Offset(.58, .63), Offset(.58, .90), Offset(.70, .90)];

  static Offset pointAt(double p) {
    final lens = [for (var i = 0; i < _route.length - 1; i++) (_route[i + 1] - _route[i]).distance];
    var d = p.clamp(0.0, 1.0) * lens.reduce((a, b) => a + b);
    for (var i = 0; i < lens.length; i++) {
      if (d <= lens[i]) return Offset.lerp(_route[i], _route[i + 1], d / lens[i])!;
      d -= lens[i];
    }
    return _route.last;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final w = box.maxWidth, h = box.maxHeight;
        Widget at(Offset f, Widget child) => Positioned(
            left: f.dx * w,
            top: f.dy * h,
            child: FractionalTranslation(translation: const Offset(-.5, -.5), child: child));

        const label = TextStyle(fontSize: 11, color: Color(0xFF8A9186), height: 1.1);
        Widget place(IconData icon, String text) => Column(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 15, color: const Color(0xFF8A9186)),
              Text(text, textAlign: TextAlign.center, style: label),
            ]);

        final you = pointAt(progress);
        return Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fill(child: CustomPaint(painter: _MapPainter(progress))),
          at(const Offset(.62, .12), const Text('ODÉON', style: TextStyle(fontSize: 10.5, letterSpacing: 1, color: Color(0xFF8A9186)))),
          at(const Offset(.42, .22), const Text('Rue de Vaugirard', style: label)),
          at(const Offset(.42, .44), place(Icons.theater_comedy_outlined, "Théâtre de\nl'Odéon")),
          at(const Offset(.77, .44), place(Icons.local_cafe_outlined, 'Café')),
          at(const Offset(.42, .705), const Text('Rue de Médicis', style: label)),
          // vous
          at(you, _YouDot()),
          at(you + const Offset(-.1, .085), _Bubble(youLabel)),
          // destination
          at(const Offset(.70, .90), Container(
            width: 44,
            height: 44,
            decoration: const BoxDecoration(color: C.green, shape: BoxShape.circle, boxShadow: [
              BoxShadow(color: Color(0x33174D39), blurRadius: 8, offset: Offset(0, 3))
            ]),
            child: const Icon(Icons.flag_outlined, color: Colors.white, size: 24),
          )),
          at(const Offset(.72, .78), const _Bubble('Votre destination')),
          Positioned(
            left: 12,
            bottom: 8,
            child: Text('Carte illustrative • non destinée à la navigation',
                style: TextStyle(fontSize: 10, color: const Color(0xFF8A9186).withValues(alpha: 0.9))),
          ),
        ]);
      });
}

class _Bubble extends StatelessWidget {
  final String text;
  const _Bubble(this.text);
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [BoxShadow(color: Color(0x22174D39), blurRadius: 8, offset: Offset(0, 2))]),
        child: Text(text, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: C.ink)),
      );
}

class _YouDot extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
        width: 52,
        height: 52,
        decoration: BoxDecoration(color: C.green.withValues(alpha: 0.16), shape: BoxShape.circle),
        alignment: Alignment.center,
        child: Container(
          width: 26,
          height: 26,
          decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Container(width: 16, height: 16, decoration: const BoxDecoration(color: C.green, shape: BoxShape.circle)),
        ),
      );
}

class _MapPainter extends CustomPainter {
  final double progress;
  _MapPainter(this.progress);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    canvas.drawRect(Offset.zero & s, Paint()..color = C.mapBg);

    RRect box(double l, double t, double r, double b) => RRect.fromRectAndRadius(
        Rect.fromLTRB(w * l, h * t, w * r, h * b), const Radius.circular(8));
    final block = Paint()..color = C.mapBlock;
    const cols = [(.04, .22), (.29, .55), (.61, .93)];
    const rows = [(.02, .23), (.31, .58), (.67, .91)];
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        if (r == 2 && c == 2) continue; // parc
        canvas.drawRRect(box(cols[c].$1, rows[r].$1, cols[c].$2, rows[r].$2), block);
      }
    }
    // parc, étang, arbres
    canvas.drawRRect(box(.61, .67, 1.2, 1.2), Paint()..color = C.park);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * .83, h * .83), width: w * .11, height: h * .08),
        Paint()..color = C.pond);
    final tree = Paint()..color = const Color(0xFFBBD2A3);
    for (final p in const [Offset(.74, .74), Offset(.92, .74), Offset(.94, .88), Offset(.78, .97)]) {
      canvas.drawCircle(Offset(w * p.dx, h * p.dy), 6, tree);
    }

    // tracé : liseré blanc puis trait vert
    final pts = [for (final p in MapArt._route) Offset(p.dx * w, p.dy * h)];
    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (final p in pts.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, stroke..color = Colors.white..strokeWidth = 14);
    canvas.drawPath(path, stroke..color = C.green..strokeWidth = 8);
    // partie déjà parcourue : plus sombre
    if (progress > 0) {
      for (final m in path.computeMetrics()) {
        canvas.drawPath(m.extractPath(0, m.length * progress.clamp(0.0, 1.0)),
            stroke..color = C.deep..strokeWidth = 8);
      }
    }
  }

  @override
  bool shouldRepaint(_MapPainter o) => o.progress != progress;
}
