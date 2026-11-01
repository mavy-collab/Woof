import 'package:shared_preferences/shared_preferences.dart';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/screens/concept.dart';
import 'package:projet/screens/woof_plus.dart';
import 'package:projet/services/backend.dart';
import 'package:projet/services/capture_service.dart';
import 'package:projet/services/demo_backend.dart';
import 'package:projet/services/plan_service.dart';
import 'package:projet/state.dart';
import 'package:projet/widgets/common.dart';
import 'package:projet/theme.dart';
import 'test_utils.dart';

class _Server extends DemoBackend {
  PlanInfo plan = const PlanInfo();
  bool offline = false;

  @override
  Future<PlanInfo> loadPlan() async {
    if (offline) throw const BackendFailure('hors ligne');
    return plan;
  }
}

void main() {
  late _Server server;
  late Backend previous;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    previous = backend;
    backend = server = _Server();
    await server.signIn(email: 'a@b.fr', password: 'x');
    planService.setForTest();
    appState.select(0);
  });
  tearDown(() {
    backend = previous;
    planService.setForTest();
    appState.select(0);
  });

  group('minutes de vidéo gratuites', () {
    test('10 minutes par mois avec l’offre gratuite', () {
      expect(PlanService.freeVideoSeconds, 600);
      expect(planService.videoSecondsLeft(), 600);
    });

    test('ce qui est déjà en ligne et ce qui est filmé mais pas encore envoyé comptent tous les deux', () {
      planService.setForTest(videoUsed: 240);
      expect(planService.videoSecondsLeft(), 360);
      expect(planService.videoSecondsLeft(pendingLocalSeconds: 100), 260);
      expect(planService.videoSecondsLeft(pendingLocalSeconds: 5000), 0); // jamais négatif
    });

    test('Woof+ : aucune limite', () {
      planService.setForTest(plus: true, videoUsed: 99999);
      expect(planService.videoSecondsLeft(), greaterThan(1000000));
    });

    test('on ne compte que le vidéo du mois en cours, et pas celle déjà envoyée', () {
      final now = DateTime(2026, 10, 24, 12);
      final dir = CaptureTrip('11111111-2222-4333-8444-555555555555', 'X', now, Directory.systemTemp);
      dir.segments
        ..add(VideoSegment('seg_0000.mp4', DateTime(2026, 10, 3), durationMs: 30000)) // ce mois-ci, pas envoyé : compte
        ..add(VideoSegment('seg_0001.mp4', DateTime(2026, 10, 3), durationMs: 30000, uploaded: true)) // déjà en ligne
        ..add(VideoSegment('seg_0002.mp4', DateTime(2026, 9, 28), durationMs: 30000)) // mois précédent
        ..add(VideoSegment('seg_0003.mp4', DateTime(2026, 10, 20), durationMs: 12500)); // ce mois-ci : compte
      expect(CaptureService.monthSeconds([dir], now), 42); // 30 s + 12,5 s, arrondi vers le bas
    });
  });

  group('l’offre vient du serveur', () {
    test('un compte Woof+ est reconnu', () async {
      server.plan = PlanInfo(plus: true, plusUntil: DateTime(2027, 1, 1), videoSecondsUsed: 120);
      await planService.refresh();
      expect(planService.isPlus, isTrue);
      expect(planService.videoSecondsUsed, 120);
      expect(planService.plusUntil, DateTime(2027, 1, 1));
    });

    test('sans compte connecté, on est en offre gratuite', () async {
      server.plan = const PlanInfo(plus: true);
      await planService.refresh();
      expect(planService.isPlus, isTrue);
      await server.signOut();
      await planService.refresh();
      expect(planService.isPlus, isFalse);
    });

    test('hors connexion, on garde ce qu’on savait', () async {
      server.plan = const PlanInfo(plus: true);
      await planService.refresh();
      server.offline = true;
      await planService.refresh();
      expect(planService.isPlus, isTrue);
    });

    test('un abonnement qui se termine ramène à Milo si le compagnon était réservé', () async {
      server.plan = const PlanInfo(plus: true);
      await planService.refresh();
      appState.select(companions.indexWhere((c) => c.name == 'Réglisse'));
      expect(appState.dog.premium, isTrue);
      server.plan = const PlanInfo(); // abonnement terminé
      await planService.refresh();
      expect(appState.dog.name, 'Milo');
    });

    test('le paiement n’est pas encore ouvert : un message clair, pas de plantage', () async {
      expect(() => planService.purchase(), throwsA(isA<PlanFailure>()));
    });
  });

  group('le logo', () {
    Color colorOf(WidgetTester t, String text) => t.widget<Text>(find.text(text)).style!.color!;

    Future<void> show(WidgetTester t, Widget logo) async {
      await t.pumpWidget(MaterialApp(home: Scaffold(body: Center(child: logo))));
    }

    testWidgets('gratuit : « Woof » dans la couleur habituelle', (t) async {
      await show(t, const WoofLogo(size: 34));
      expect(find.text('Woof'), findsOneWidget);
      expect(find.text('Woof+'), findsNothing);
      expect(colorOf(t, 'Woof'), C.green);
    });

    testWidgets('Woof+ : « Woof+ » en rouge', (t) async {
      planService.setForTest(plus: true);
      await show(t, const WoofLogo(size: 34));
      expect(find.text('Woof+'), findsOneWidget);
      expect(colorOf(t, 'Woof+'), C.plus);
    });

    testWidgets('Woof+ sur fond sombre : un rouge plus clair, pour rester lisible', (t) async {
      planService.setForTest(plus: true);
      await show(t, const WoofLogo(size: 62, color: C.cream));
      expect(colorOf(t, 'Woof+'), C.plusOnDark);
    });

    testWidgets('le logo change tout seul quand l’abonnement s’active', (t) async {
      await show(t, const WoofLogo(size: 34));
      expect(find.text('Woof'), findsOneWidget);
      planService.setForTest(plus: true);
      await t.pump();
      expect(find.text('Woof+'), findsOneWidget);
    });
  });

  group('écrans', () {
    Future<void> openConcept(WidgetTester t) async {
      setPhone(t);
      await loadFonts();
      await t.pumpWidget(MaterialApp(theme: buildTheme(), home: const ConceptScreen()));
      await settle(t, 800);
    }

    /// Le parcours voulu pour changer de chien : « Changer », confirmer, puis choisir dans la liste.
    Future<void> openPicker(WidgetTester t) async {
      await openConcept(t);
      await t.tap(find.text('Changer'));
      await settle(t, 400);
      await t.tap(find.text('Choisir un autre'));
      await settle(t, 600);
      expect(find.text('Choisissez votre compagnon'), findsOneWidget);
    }

    testWidgets('le chien ne se change pas d’un geste : la liste n’est pas affichée d’emblée', (t) async {
      await openConcept(t);
      expect(find.text('Le gourmand'), findsNothing);
      expect(find.text('Changer'), findsOneWidget);
    });

    testWidgets('gratuit : toucher un compagnon réservé ouvre Woof+, sans le choisir', (t) async {
      await openPicker(t);
      await t.tap(find.text('Le gourmand'));
      await settle(t, 800);
      expect(find.text('47 compagnons en plus'), findsOneWidget);
      expect(appState.dog.name, 'Milo');
    });

    testWidgets('Woof+ : le compagnon réservé se choisit, puis un nouveau changement est refusé pendant 7 jours', (t) async {
      planService.setForTest(plus: true);
      await openPicker(t);
      await t.tap(find.text('Le gourmand'));
      await settle(t, 600);
      expect(appState.dog.name, 'Nougat');
      expect(find.text('47 compagnons en plus'), findsNothing);

      await t.tap(find.text('Changer'));
      await settle(t, 400);
      expect(find.text('Pas tout de suite'), findsOneWidget);
      expect(find.textContaining('7 jours'), findsOneWidget);
      expect(find.text('Choisir un autre'), findsNothing);
    });

    testWidgets('l’écran Woof+ annonce les avantages, et le paiement « bientôt disponible »', (t) async {
      setPhone(t);
      await loadFonts();
      await t.pumpWidget(MaterialApp(theme: buildTheme(), home: const WoofPlusScreen()));
      await settle(t, 800);
      expect(find.text('Vidéos sans limite'), findsNothing);
      expect(find.text('47 compagnons en plus'), findsOneWidget);
      expect(find.text('Bientôt disponible'), findsWidgets);
      expect(find.text('Vous êtes Woof+'), findsNothing);
    });

    testWidgets('l’écran Woof+ confirme à un abonné qu’il l’est', (t) async {
      planService.setForTest(plus: true);
      setPhone(t);
      await loadFonts();
      await t.pumpWidget(MaterialApp(theme: buildTheme(), home: const WoofPlusScreen()));
      await settle(t, 800);
      expect(find.text('Vous êtes Woof+'), findsOneWidget);
      expect(find.text('Merci de soutenir Woof !'), findsOneWidget);
    });
  });
}
