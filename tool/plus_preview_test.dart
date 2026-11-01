// Capture de l'écran Woof+ : tool/goldens/woof_plus.png
// Lancer : flutter test tool/plus_preview_test.dart --update-goldens
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/screens/woof_plus.dart';
import 'package:projet/theme.dart';

void main() {
  testWidgets('écran Woof+', (t) async {
    t.view.physicalSize = const Size(618, 1372);
    t.view.devicePixelRatio = 1.5;
    addTearDown(t.view.reset);
    final f = FontLoader('DMSans')..addFont(rootBundle.load('assets/fonts/DMSans.ttf'));
    await f.load();
    final icons = FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    await t.pumpWidget(MaterialApp(theme: buildTheme(), debugShowCheckedModeBanner: false, home: const WoofPlusScreen()));
    await t.pump(const Duration(milliseconds: 800));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/woof_plus.png'));
  });
}
