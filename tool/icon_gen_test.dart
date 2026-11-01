// Génère l'icône de l'appli : le chien de l'appli posé sur une carte.
//   assets/icon/icon.png             icône complète (carte + chien)
//   assets/icon/icon_background.png  carte seule, pour l'icône adaptative d'Android
//   assets/icon/icon_foreground.png  chien seul sur fond transparent, dans les 66 % centraux
// Lancer : flutter test tool/icon_gen_test.dart --update-goldens, puis : dart run flutter_launcher_icons
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/state.dart';
import 'package:projet/theme.dart';
import 'package:projet/widgets/dog.dart';

/// Une carte de ville stylisée (îlots, parc, étang, trajet), sur toute la surface.
class _IconMap extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    // Rues : fond clair ; îlots : un peu plus foncés.
    canvas.drawRect(Offset.zero & s, Paint()..color = const Color(0xFFF7F5EC));
    RRect block(double l, double t, double r, double b) =>
        RRect.fromRectAndRadius(Rect.fromLTRB(w * l, h * t, w * r, h * b), Radius.circular(w * 0.03));
    final blockPaint = Paint()..color = C.mapBlock;
    const cols = [(-0.05, 0.27), (0.31, 0.60), (0.64, 1.05)];
    const rows = [(-0.05, 0.26), (0.32, 0.58), (0.64, 1.05)];
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        if (r == 2 && c == 0) continue; // le parc
        canvas.drawRRect(block(cols[c].$1, rows[r].$1, cols[c].$2, rows[r].$2), blockPaint);
      }
    }
    // Parc, étang et arbres.
    canvas.drawRRect(block(-0.05, 0.64, 0.27, 1.05), Paint()..color = C.park);
    canvas.drawOval(Rect.fromCenter(center: Offset(w * 0.13, h * 0.86), width: w * 0.13, height: h * 0.07), Paint()..color = C.pond);
    final tree = Paint()..color = const Color(0xFFB7D19B);
    for (final p in const [Offset(.07, .72), Offset(.20, .74), Offset(.21, .95), Offset(.06, .97)]) {
      canvas.drawCircle(Offset(w * p.dx, h * p.dy), w * 0.026, tree);
    }
    // Le trajet : liseré blanc, puis trait vert, qui monte vers la destination.
    final route = Path()
      ..moveTo(w * 0.62, h * 1.02)
      ..lineTo(w * 0.62, h * 0.61)
      ..lineTo(w * 0.29, h * 0.61)
      ..lineTo(w * 0.29, h * 0.29)
      ..lineTo(w * 0.80, h * 0.29)
      ..lineTo(w * 0.80, h * 0.06);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(route, stroke..color = Colors.white..strokeWidth = w * 0.062);
    canvas.drawPath(route, stroke..color = C.green..strokeWidth = w * 0.04);
    // Destination : un repère vert avec son drapeau.
    canvas.drawCircle(Offset(w * 0.80, h * 0.11), w * 0.045, Paint()..color = C.green);
    canvas.drawCircle(Offset(w * 0.80, h * 0.11), w * 0.017, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_IconMap o) => false;
}

/// Identifiant ASCII de chaque compagnon, pour les noms de fichiers et d'alias Android (IconMilo, IconReglisse…).
/// Doit rester identique dans lib/services/launcher_icon.dart et AndroidManifest.xml.
const iconIds = {
  'Milo': 'milo',
  'Luna': 'luna',
  'Oscar': 'oscar',
  'Nougat': 'nougat',
  'Réglisse': 'reglisse',
  'Cannelle': 'cannelle',
};

void main() {
  /// Rend [child] dans un carré de [px] pixels et l'enregistre à [path] (relatif à ce fichier).
  Future<void> render(WidgetTester t, String path, Widget child, {int px = 1024}) async {
    t.view.physicalSize = Size(px.toDouble(), px.toDouble());
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Center(child: RepaintBoundary(key: key, child: SizedBox.square(dimension: px.toDouble(), child: child))),
    ));
    await expectLater(find.byKey(key), matchesGoldenFile(path));
  }

  Widget map(int px) => CustomPaint(painter: _IconMap(), size: Size.square(px.toDouble()));

  // Le Shiba assis de l'appli, avec son foulard, un peu plus bas que le centre pour laisser voir le trajet.
  // [size] est donné pour une image de 1024 px et se met à l'échelle de [px].
  Widget dog(Companion c, double size, int px) =>
      Align(alignment: const Alignment(0, 0.12), child: Dog(c, size: size * px / 1024));

  testWidgets('icône complète', (t) => render(t, '../assets/icon/icon.png', Stack(children: [Positioned.fill(child: map(1024)), Positioned.fill(child: dog(companions.first, 720, 1024))])));

  // Pour Android adaptatif : fond (carte) et premier plan (chien) séparés ; le chien tient dans les 66 % centraux (l'outil d'icônes le réduit encore de 16 %).
  testWidgets('fond adaptatif', (t) => render(t, '../assets/icon/icon_background.png', map(1024)));
  testWidgets('premier plan adaptatif', (t) => render(t, '../assets/icon/icon_foreground.png', dog(companions.first, 760, 1024)));

  // Icônes alternatives des abonnés Woof+ : le chien choisi remplace Milo sur l'icône de l'appli.
  // Premier plan 432 px (adaptatif, Android 8+) et icône complète 192 px (Android 7).
  const res = '../android/app/src/main/res';
  for (final c in companions) {
    final id = iconIds[c.name]!;
    testWidgets('icône alternative : ${c.name}', (t) async {
      await render(t, '$res/drawable-nodpi/ic_dog_${id}_foreground.png', dog(c, 760, 432), px: 432);
      await render(t, '$res/mipmap-xxxhdpi/ic_dog_$id.png',
          Stack(children: [Positioned.fill(child: map(192)), Positioned.fill(child: dog(c, 720, 192))]), px: 192);
    });
  }
}
