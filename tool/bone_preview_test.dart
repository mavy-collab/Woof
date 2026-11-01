// Captures de la scène « os qui plane » dans tool/goldens/. Lancer : flutter test tool/bone_preview_test.dart --update-goldens
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/screens/destination.dart';
import 'package:projet/services/navigation.dart';
import 'package:projet/state.dart';
import 'package:projet/theme.dart';
import 'package:projet/widgets/bone_flight.dart';

void main() {
  testWidgets('os qui plane', (t) async {
    t.view.physicalSize = const Size(618, 1372);
    t.view.devicePixelRatio = 1.5;
    addTearDown(t.view.reset);
    final f = FontLoader('DMSans')..addFont(rootBundle.load('assets/fonts/DMSans.ttf'));
    await f.load();
    final icons = FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    await t.pumpWidget(MaterialApp(
        navigatorKey: navigatorKey, theme: buildTheme(), debugShowCheckedModeBanner: false, home: const DestinationScreen()));
    await t.pump(const Duration(milliseconds: 1500));
    showBoneFlight(dog: companions[1], message: 'Luna est ravie de son os !');
    await t.pump();
    await t.pump(const Duration(milliseconds: 1200));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/os_vol.png'));
    await t.pump(const Duration(milliseconds: 1500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/os_joie.png'));
    await t.pump(boneFlightDuration);
    await t.pumpWidget(const SizedBox());
  });
}
