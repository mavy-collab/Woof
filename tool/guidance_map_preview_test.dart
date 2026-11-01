// Capture du plan de guidage (sans fond de carte, hors ligne) : tool/goldens/guidance_map.png
// Lancer : flutter test tool/guidance_map_preview_test.dart --update-goldens
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/services/directions_service.dart';
import 'package:projet/services/trip_sim.dart';
import 'package:projet/state.dart';
import 'package:projet/theme.dart';
import 'package:projet/widgets/guidance_map.dart';

void main() {
  testWidgets('plan de guidage', (t) async {
    t.view.physicalSize = const Size(618, 1372);
    t.view.devicePixelRatio = 1.5;
    addTearDown(t.view.reset);
    final f = FontLoader('DMSans')..addFont(rootBundle.load('assets/fonts/DMSans.ttf'));
    await f.load();
    final icons = FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();

    // Un trajet en L d'environ 500 m, à Dakar.
    const route = WalkRoute([
      (lat: 14.6937, lng: -17.4441),
      (lat: 14.6937, lng: -17.4395),
      (lat: 14.6985, lng: -17.4395),
    ], 520, 400);
    final place = const Place('Ouakam', 'Dakar', 0.5, PlaceKind.place, '').withRoute(route);
    final sim = TripSim(place)
      ..paused = true
      ..progress = 0.3;
    // (libéré en fin de test)

    await t.pumpWidget(MaterialApp(
      theme: buildTheme(),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: GuidanceMap(place: place, sim: sim, companion: companions[0], showTiles: false)),
    ));
    await t.pump(const Duration(milliseconds: 600));
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/guidance_map.png'));
    sim.dispose();
  });
}
