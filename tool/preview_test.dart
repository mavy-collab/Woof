// Génère des captures des écrans dans tool/goldens/ (outil de contrôle visuel).
// Lancer : flutter test tool/preview_test.dart --update-goldens
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/screens/arrival.dart';
import 'package:projet/screens/concept.dart';
import 'package:projet/screens/destination.dart';
import 'package:projet/screens/forgot.dart';
import 'package:projet/screens/guidance.dart';
import 'package:projet/screens/itinerary.dart';
import 'package:projet/screens/login.dart';
import 'package:projet/screens/permissions.dart';
import 'package:projet/screens/profile.dart';
import 'package:projet/screens/signup.dart';
import 'package:projet/screens/splash.dart';
import 'package:projet/screens/trip_map.dart';
import 'package:projet/screens/verify.dart';
import 'package:projet/screens/welcome.dart';
import 'package:projet/services/directions_service.dart';
import 'package:projet/services/trip_sim.dart';
import 'package:projet/state.dart';
import 'package:projet/theme.dart';

Future<void> shot(WidgetTester t, String name, Widget screen,
    {int ms = 1500, Future<void> Function()? act}) async {
  t.view.physicalSize = const Size(618, 1372); // 412 × 915 dp à 1,5
  t.view.devicePixelRatio = 1.5;
  addTearDown(t.view.reset);
  final f = FontLoader('DMSans')..addFont(rootBundle.load('assets/fonts/DMSans.ttf'));
  await f.load();
  final icons = FontLoader('MaterialIcons')..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
  await t.pumpWidget(MaterialApp(theme: buildTheme(), debugShowCheckedModeBanner: false, home: screen));
  await t.pump(Duration(milliseconds: ms));
  if (act != null) await act();
  await t.pump(const Duration(milliseconds: 600));
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('goldens/$name.png'));
  await t.pumpWidget(const SizedBox());
}

void main() {
  const place = Place('Jardin du Luxembourg', 'Entrée Médicis · 75006 Paris', 1.2, PlaceKind.park,
      "Une pause au vert ? Je vous guide jusqu'à l'entrée Médicis du jardin.");
  setUp(() => appState.update(() {
        appState.userName = 'Camille';
        appState.email = 'camille.martin@email.fr';
      }));

  testWidgets('splash', (t) => shot(t, 'splash', const SplashScreen(), ms: 2500));
  testWidgets('welcome', (t) => shot(t, 'welcome', const WelcomeScreen()));
  testWidgets('signup', (t) => shot(t, 'signup', const SignUpScreen(), act: () async {
        final f = find.byType(TextField);
        await t.enterText(f.at(1), 'camille.martin@email.fr');
        await t.enterText(f.at(2), 'unmotdepasse12');
        await t.pump(const Duration(milliseconds: 300));
      }));
  testWidgets('verify', (t) => shot(t, 'verify', const VerifyScreen(), act: () async {
        await t.enterText(find.byType(TextField), '4821');
        await t.pump(const Duration(milliseconds: 300));
      }));
  testWidgets('login', (t) => shot(t, 'login', const LoginScreen(), act: () async {
        await t.enterText(find.byType(TextField).at(1), 'secret');
        await t.pump(const Duration(milliseconds: 300));
      }));
  testWidgets('forgot', (t) => shot(t, 'forgot', const ForgotScreen()));
  testWidgets('profile', (t) => shot(t, 'profile', const ProfileScreen()));
  testWidgets('permissions', (t) => shot(t, 'permissions', const PermissionsScreen()));
  testWidgets('concept', (t) => shot(t, 'concept', const ConceptScreen()));
  testWidgets('destination', (t) => shot(t, 'destination', const DestinationScreen()));
  testWidgets('itinerary', (t) => shot(t, 'itinerary', const ItineraryScreen(place: place)));
  testWidgets('guidance', (t) => shot(t, 'guidance', const GuidanceScreen(place: place), ms: 800));
  testWidgets('trip_map', (t) async {
    final sim = TripSim(place)..paused = true;

    await shot(t, 'trip_map', TripMapScreen(sim: sim, place: place));
    sim.dispose();
  });
  testWidgets('arrival', (t) => shot(t, 'arrival', const ArrivalScreen(place: place)));
}
