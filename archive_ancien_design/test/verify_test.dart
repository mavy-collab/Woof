import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/screens/verify.dart';
import 'package:projet/theme.dart';

void main() {
  testWidgets('écran de vérification : saisie du code', (t) async {
    t.view.physicalSize = const Size(1080, 2340);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
        theme: buildTheme(), home: const VerifyScreen(email: 'toi@exemple.com')));
    await t.pump(const Duration(seconds: 1));

    expect(find.text('Vérifie ton e-mail'), findsOneWidget);
    expect(find.text('toi@exemple.com'), findsOneWidget);
    expect(find.textContaining('dans 0:'), findsOneWidget);

    await t.enterText(find.byType(TextField), '482915');
    await t.pump(const Duration(seconds: 1));
    for (final d in '482915'.split('')) {
      expect(find.text(d), findsWidgets);
    }
  });
}
