import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/main.dart';
import 'package:projet/screens/splash.dart';

void main() {
  testWidgets('parcours onboarding -> inscription', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(const WoufApp());
    expect(find.text('Wouf'), findsOneWidget);
    await t.pump(SplashScreen.duration);
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Créer un compte'), findsOneWidget);
    await t.tap(find.text("Créer un compte"), warnIfMissed: true);
    await t.pump(const Duration(seconds: 2));
    await t.pump(const Duration(seconds: 1));
    expect(find.text('Crée ton compte'), findsOneWidget);
  });
}
