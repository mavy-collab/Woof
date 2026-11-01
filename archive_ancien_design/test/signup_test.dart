import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/screens/auth.dart';
import 'package:projet/theme.dart';

void main() {
  testWidgets('inscription : la case des conditions reste visible (Pixel 7, clavier ouvert)',
      (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 2.625;
    t.view.viewInsets = const FakeViewPadding(bottom: 800); // clavier ouvert
    addTearDown(t.view.reset);
    addTearDown(t.view.resetViewInsets);

    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: const SignUpScreen()));
    await t.pump(const Duration(seconds: 1));

    final terms = find.textContaining('conditions', findRichText: true);
    expect(terms, findsOneWidget);
    final box = t.getRect(terms);
    final screen = t.view.physicalSize / t.view.devicePixelRatio;
    expect(box.bottom, lessThanOrEqualTo(screen.height - 800 / 2.625));
    expect(box.top, greaterThan(0));

    // Cocher la case la rend active.
    await t.tap(terms, warnIfMissed: false);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byIcon(Icons.check), findsOneWidget);
  });
}
