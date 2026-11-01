import 'package:flutter/material.dart';
import '../services/directions_service.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/dog.dart';
import 'route_preview.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: switch (_tab) {
            0 => const HomeTab(),
            1 => const _Placeholder('Trajets', 'Ton historique de trajets apparaîtra ici.'),
            2 => const _Placeholder('Mon chien', 'Change de compagnon et de vitesse ici.'),
            _ => const _Placeholder('Profil', 'Ton compte et tes réglages.'),
          },
        ),
        bottomNavigationBar: NavigationBar(
          backgroundColor: Colors.white,
          indicatorColor: Colors.transparent,
          selectedIndex: _tab,
          onDestinationSelected: (i) => setState(() => _tab = i),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home_outlined, color: C.navy, size: 30), label: 'Accueil'),
            NavigationDestination(icon: Icon(Icons.schedule), label: 'Trajets'),
            NavigationDestination(icon: Icon(Icons.pets), label: 'Mon chien'),
            NavigationDestination(icon: Icon(Icons.person_outline), label: 'Profil'),
          ],
        ),
      );
}

class _Placeholder extends StatelessWidget {
  final String title, text;
  const _Placeholder(this.title, this.text);
  @override
  Widget build(BuildContext context) => Center(
      child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(title, style: titleStyle),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center, style: bodyGrey),
          ])));
}

class HomeTab extends StatelessWidget {
  const HomeTab({super.key});

  static const _favorites = [
    (Place('Maison', '[Ton adresse]'), '12 min'),
    (Place('Travail', '[Adresse du travail]'), '25 min'),
    (Place('Musée du Louvre', 'Rue de Rivoli, Paris'), '11 min'),
  ];

  void _open(BuildContext context, Place p) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => RoutePreviewScreen(destination: p)));

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: appState,
        builder: (_, _) => ListView(padding: const EdgeInsets.all(24), children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Bonjour ${appState.userName}', style: bodyGrey),
                const Text('Où va-t-on ?', style: titleStyle),
              ]),
            ),
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(color: C.orange, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: const Dog(color: Colors.white, dark: C.navy, size: 36),
            ),
          ]),
          const SizedBox(height: 20),
          // TODO: remplacer par l'autocomplétion Places (directions.search)
          InkWell(
            onTap: () => _open(context, _favorites[2].$1),
            borderRadius: BorderRadius.circular(22),
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: card(radius: 22),
              child: const Row(children: [
                Icon(Icons.search, color: C.navy),
                SizedBox(width: 16),
                Text('Rechercher une adresse, un lieu…', style: bodyGrey),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          // TODO: remplacer par GoogleMap / flutter_map
          ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: SizedBox(height: 200, child: CustomPaint(painter: MapPainter(), child: Stack(children: [
              Positioned(
                left: 14,
                bottom: 14,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
                  child: const Text('Tu es ici', style: TextStyle(color: C.navy)),
                ),
              ),
            ]))),
          ),
          const SizedBox(height: 24),
          const Text('Favoris',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: C.navy)),
          const SizedBox(height: 12),
          for (final (p, t) in _favorites)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: InkWell(
                onTap: () => _open(context, p),
                borderRadius: BorderRadius.circular(22),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: card(radius: 22),
                  child: Row(children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(color: C.blueSoft, borderRadius: BorderRadius.circular(16)),
                      child: const Icon(Icons.location_on_outlined, color: C.blue),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(p.name,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.navy)),
                        Text(p.address, style: const TextStyle(color: C.grey, fontSize: 15)),
                      ]),
                    ),
                    Text(t, style: const TextStyle(color: C.grey, fontSize: 16)),
                  ]),
                ),
              ),
            ),
        ]),
      );
}

/// Fausse carte (îlots, parcs, eau, rues) en attendant l'API Maps.
class MapPainter extends CustomPainter {
  final bool showRoute;
  const MapPainter({this.showRoute = false});

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFE9ECE4));

    RRect block(double l, double t, double bw, double bh) => RRect.fromRectAndRadius(
        Rect.fromLTWH(w * l, h * t, w * bw, h * bh), const Radius.circular(10));

    // îlots de bâtiments
    final building = Paint()..color = const Color(0xFFDDE1E8);
    for (final b in [
      block(0.03, 0.04, 0.17, 0.2),
      block(0.3, 0.04, 0.16, 0.18),
      block(0.03, 0.36, 0.17, 0.22),
      block(0.3, 0.36, 0.16, 0.22),
      block(0.8, 0.36, 0.17, 0.22),
      block(0.03, 0.78, 0.17, 0.18),
      block(0.55, 0.78, 0.2, 0.18),
    ]) {
      canvas.drawRRect(b, building);
    }
    // parcs + eau
    canvas.drawRRect(block(0.55, 0.04, 0.2, 0.2), Paint()..color = const Color(0xFFCFE3C4));
    canvas.drawRRect(block(0.8, 0.78, 0.17, 0.18), Paint()..color = const Color(0xFFBBD7EE));
    final tree = Paint()..color = const Color(0xFFB4D2A6);
    for (final o in [const Offset(0.6, 0.1), const Offset(0.68, 0.16), const Offset(0.64, 0.2)]) {
      canvas.drawCircle(Offset(w * o.dx, h * o.dy), 7, tree);
    }

    // rues : liseré gris puis centre blanc
    final casing = Paint()
      ..color = const Color(0xFFCDD3DD)
      ..strokeWidth = 22
      ..strokeCap = StrokeCap.round;
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 18
      ..strokeCap = StrokeCap.round;
    void street(Offset a, Offset b) {
      canvas.drawLine(a, b, casing);
      canvas.drawLine(a, b, road);
    }

    for (final y in [0.3, 0.7]) {
      street(Offset(0, h * y), Offset(w, h * y));
    }
    for (final x in [0.25, 0.75]) {
      street(Offset(w * x, 0), Offset(w * x, h));
    }
    street(Offset(0, h * 0.05), Offset(w, h * 0.95));

    if (showRoute) {
      final path = Path()
        ..moveTo(w * 0.5, h)
        ..lineTo(w * 0.5, h * 0.55)
        ..lineTo(w * 0.82, h * 0.55)
        ..lineTo(w * 0.82, h * 0.2);
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round;
      canvas.drawPath(path, stroke..color = C.blue.withValues(alpha: 0.18)..strokeWidth = 20);
      canvas.drawPath(path, stroke..color = Colors.white..strokeWidth = 13);
      canvas.drawPath(path, stroke..color = C.blue..strokeWidth = 8);
      // marqueur d'arrivée
      final end = Offset(w * 0.82, h * 0.2);
      canvas.drawCircle(end.translate(0, 4), 22, Paint()..color = const Color(0x33000000));
      canvas.drawCircle(end, 22, Paint()..color = C.navy);
      canvas.drawPath(
          Path()
            ..moveTo(end.dx - 8, end.dy)
            ..lineTo(end.dx - 2, end.dy + 7)
            ..lineTo(end.dx + 9, end.dy - 6),
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round);
    } else {
      final c = Offset(w * 0.47, h * 0.5);
      canvas.drawCircle(c, 34, Paint()..color = C.blue.withValues(alpha: 0.16));
      canvas.drawCircle(c, 17, Paint()..color = const Color(0x33000000));
      canvas.drawCircle(c, 16, Paint()..color = Colors.white);
      canvas.drawCircle(c, 10, Paint()..color = C.blue);
    }
  }

  @override
  bool shouldRepaint(MapPainter o) => o.showRoute != showRoute;
}
