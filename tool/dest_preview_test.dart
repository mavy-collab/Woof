// Capture de l'écran de recherche (contrôle visuel) : tool/goldens/destination_new.png
// Lancer : flutter test tool/dest_preview_test.dart --update-goldens
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/screens/destination.dart';
import 'package:projet/services/location_service.dart';
import 'package:projet/state.dart';
import 'package:projet/theme.dart';

void main() {
  testWidgets('destination (nouvelle maquette)', (t) async {
    t.view.physicalSize = const Size(618, 1372);
    t.view.devicePixelRatio = 1.5;
    addTearDown(t.view.reset);
    final f = FontLoader('DMSans')..addFont(rootBundle.load('assets/fonts/DMSans.ttf'));
    await f.load();
    final icons = FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
    appState.update(() => appState.userName = 'Camille');
    userLocation.setLocality('Colobane, Dakar');
    await t.pumpWidget(MaterialApp(theme: buildTheme(), debugShowCheckedModeBanner: false, home: const DestinationScreen()));
    await t.pump(const Duration(milliseconds: 1800));
    await t.pump(const Duration(milliseconds: 100));
    await t.pump(const Duration(milliseconds: 1500));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/destination_new.png'));
  });
}
