import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/directions_service.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';
import 'home.dart';

class ArrivalScreen extends StatefulWidget {
  final WalkRoute route;
  const ArrivalScreen({super.key, required this.route});
  @override
  State<ArrivalScreen> createState() => _ArrivalScreenState();
}

class _ArrivalScreenState extends State<ArrivalScreen> {
  int _stars = 4;
  bool _fav = false;

  @override
  Widget build(BuildContext context) {
    final b = appState.breed;
    final r = widget.route;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const Spacer(),
            Container(
              width: 230,
              height: 230,
              decoration: const BoxDecoration(color: C.peach, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: Stack(alignment: Alignment.center, children: [
                const _Confetti(),
                Dog(color: Color(b.color), dark: Color(b.dark), size: 140, sitting: true),
              ]),
            ),
            const SizedBox(height: 28),
            const Text('Tu es arrivé !', style: titleStyle),
            const SizedBox(height: 10),
            Text('${r.destination.name} · ${appState.dogName} est fier de toi.', style: bodyGrey),
            const SizedBox(height: 24),
            Row(children: [
              StatTile('${r.minutes} min', 'durée', center: true),
              const SizedBox(width: 10),
              StatTile('${r.meters} m', 'parcourus', center: true),
              const SizedBox(width: 10),
              // TODO: nombre de pas réel via le podomètre
              const StatTile('1 120', 'pas', center: true),
            ]),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(24)),
              child: Column(children: [
                const Text("Comment s'est passé le trajet ?",
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: C.navy)),
                const SizedBox(height: 12),
                Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                  for (var i = 1; i <= 5; i++)
                    GestureDetector(
                      onTap: () => setState(() => _stars = i),
                      child: Icon(Icons.star_rounded, size: 44, color: i <= _stars ? C.orange : C.border),
                    ),
                ]),
              ]),
            ),
            const Spacer(),
            PrimaryButton('Terminer',
                onTap: () => Navigator.pushAndRemoveUntil(
                    context, MaterialPageRoute(builder: (_) => const MainShell()), (_) => false)),
            TextButton(
              onPressed: () => setState(() => _fav = !_fav),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Text(_fav ? 'Ajouté aux favoris ✓' : 'Ajouter aux favoris',
                    style: const TextStyle(color: C.navy, fontSize: 17)),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Confettis qui flottent doucement autour du chien.
class _Confetti extends StatefulWidget {
  const _Confetti();
  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (_, _) => CustomPaint(painter: _ConfettiPainter(_c.value), size: const Size(230, 230)),
      );
}

class _ConfettiPainter extends CustomPainter {
  final double t;
  _ConfettiPainter(this.t);

  // (x, y, taille, couleur, phase, carré ?)
  static const _pieces = [
    (0.14, 0.18, 9.0, C.blue, 0.0, false),
    (0.82, 0.14, 10.0, C.orange, 0.2, true),
    (0.1, 0.72, 10.0, C.blue, 0.4, true),
    (0.86, 0.7, 8.0, C.navy, 0.6, false),
    (0.5, 0.06, 7.0, C.orange, 0.8, false),
    (0.92, 0.42, 7.0, C.blue, 0.1, true),
    (0.05, 0.45, 7.0, C.orange, 0.5, false),
  ];

  @override
  void paint(Canvas canvas, Size s) {
    for (final (x, y, size, color, phase, square) in _pieces) {
      final a = (t + phase) * 2 * math.pi;
      final c = Offset(s.width * x + math.sin(a) * 5, s.height * y + math.cos(a) * 7);
      final p = Paint()..color = color;
      if (square) {
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(a);
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromCenter(center: Offset.zero, width: size, height: size), const Radius.circular(2)),
            p);
        canvas.restore();
      } else {
        canvas.drawCircle(c, size / 2, p);
      }
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter o) => o.t != t;
}
