import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Charge les vraies polices (sinon le texte de test est trop large et déborde).
Future<void> loadFonts() async {
  final text = FontLoader('DMSans')..addFont(rootBundle.load('assets/fonts/DMSans.ttf'));
  await text.load();
  final icons = FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
}

/// Deux pas : le 1er construit la nouvelle page, le 2e joue la transition.
Future<void> settle(WidgetTester t, [int ms = 1200]) async {
  await t.pump(const Duration(milliseconds: 50));
  await t.pump(Duration(milliseconds: ms));
}

/// Écran de Pixel 7.
void setPhone(WidgetTester t) {
  t.view.physicalSize = const Size(1080, 2400);
  t.view.devicePixelRatio = 2.625;
  addTearDown(t.view.reset);
}
