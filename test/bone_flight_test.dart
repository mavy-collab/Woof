import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/services/navigation.dart';
import 'package:projet/state.dart';
import 'package:projet/theme.dart';
import 'package:projet/widgets/bone_flight.dart';
import 'test_utils.dart';

void main() {
  Future<void> open(WidgetTester t) async {
    setPhone(t);
    await loadFonts();
    await t.pumpWidget(MaterialApp(
      navigatorKey: navigatorKey,
      theme: buildTheme(),
      home: const Scaffold(body: Center(child: Text('carte'))),
    ));
  }

  testWidgets('l’os vole, puis le chien jubile avec sa phrase, puis la scène disparaît', (t) async {
    await open(t);
    showBoneFlight(dog: companions[1], message: 'Luna est ravie de son os !');
    await t.pump();

    // Pendant le vol : l’os est là, la phrase n’est pas encore lisible.
    await t.pump(const Duration(milliseconds: 800));
    expect(find.byType(BoneShape), findsOneWidget);

    // Arrivée : l’os disparaît et le chien jubile.
    await t.pump(const Duration(milliseconds: 1800));
    expect(find.byType(BoneShape), findsNothing);
    expect(find.text('Luna est ravie de son os !'), findsOneWidget);
    expect(find.byIcon(Icons.favorite), findsWidgets);

    // Fin : tout est retiré, l’écran d’en dessous est intact.
    await t.pump(boneFlightDuration);
    expect(find.byType(BoneFlight), findsNothing);
    expect(find.text('carte'), findsOneWidget);
  });

  testWidgets('la scène ne bloque pas les touches de l’écran en dessous', (t) async {
    var taps = 0;
    setPhone(t);
    await loadFonts();
    await t.pumpWidget(MaterialApp(
      navigatorKey: navigatorKey,
      theme: buildTheme(),
      home: Scaffold(body: Center(child: ElevatedButton(onPressed: () => taps++, child: const Text('appuyer')))),
    ));
    showBoneFlight(dog: companions[0], message: 'Wouf', incoming: true);
    await t.pump(const Duration(milliseconds: 500));
    await t.tap(find.text('appuyer'), warnIfMissed: false);
    expect(taps, 1);
    await t.pump(boneFlightDuration);
  });

  testWidgets('sans animations (réglage du téléphone), rien ne s’affiche', (t) async {
    setPhone(t);
    await loadFonts();
    await t.pumpWidget(MaterialApp(
      navigatorKey: navigatorKey,
      theme: buildTheme(),
      builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
      home: const Scaffold(body: Text('carte')),
    ));
    showBoneFlight(dog: companions[0], message: 'Wouf');
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(BoneFlight), findsNothing);
  });
}
