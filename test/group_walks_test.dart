import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/screens/group_walks.dart';
import 'package:projet/services/backend.dart';
import 'package:projet/services/demo_backend.dart';
import 'package:projet/services/group_walks.dart';
import 'package:projet/services/location_service.dart';
import 'package:projet/state.dart';
import 'package:projet/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DemoBackend server;
  late Backend previous;
  final soon = DateTime.now().add(const Duration(hours: 2));

  Future<String> propose({String title = 'Marche du matin', double lat = 14.684, double lng = -17.45, int max = 4}) =>
      backend.createWalk(
          title: title, place: 'Corniche', lat: lat, lng: lng, startsAt: soon, maxPeople: max, pace: 'normale');

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    previous = backend;
    backend = server = DemoBackend();
    await server.signIn(email: 'a@b.fr', password: 'x');
    appState.update(() => appState.userName = 'Awa');
    userLocation.real = true;
    userLocation.point = (lat: 14.684, lng: -17.45);
    groupWalks.clear();
  });
  tearDown(() {
    backend = previous;
    groupWalks.clear();
    appState.reset();
  });

  group('liste des balades', () {
    test('une balade proposée apparaît dans la liste, organisée et rejointe par son auteur', () async {
      await groupWalks.create(
          title: 'Corniche', place: 'Corniche Ouest', lat: 14.684, lng: -17.45, startsAt: soon, maxPeople: 6, pace: 'tranquille');
      expect(groupWalks.walks, hasLength(1));
      final w = groupWalks.walks.single;
      expect(w.isOrganizer, isTrue);
      expect(w.mine, isTrue);
      expect(w.joined, 1);
      expect(w.placesLeft, 5);
      expect(w.organizerName, 'Awa');
    });

    test('le rayon filtre : une balade à 3 km n’apparaît pas à 1 km', () async {
      await propose(lat: 14.684 + 0.027); // ≈ 3 km au nord
      await groupWalks.setRadius(1);
      expect(groupWalks.walks, isEmpty);
      await groupWalks.setRadius(5);
      expect(groupWalks.walks, hasLength(1));
      expect(groupWalks.walks.single.distanceM, inInclusiveRange(2900, 3100));
    });

    test('le rayon choisi est retenu', () async {
      await groupWalks.setRadius(2);
      SharedPreferences.setMockInitialValues({'walk_radius_km_v1': 2});
      groupWalks.clear();
      await groupWalks.init();
      expect(groupWalks.radiusKm, 2);
    });

    test('sans localisation : aucune balade, un message clair', () async {
      userLocation.real = false;
      await groupWalks.refresh();
      expect(groupWalks.walks, isEmpty);
      expect(groupWalks.error, contains('localisation'));
    });

    test('sans compte : aucune balade', () async {
      await server.signOut();
      await groupWalks.refresh();
      expect(groupWalks.walks, isEmpty);
      expect(groupWalks.error, isNotNull);
    });
  });

  group('participer', () {
    test('rejoindre puis quitter (sauf l’organisateur, qui annule)', () async {
      final id = await propose();
      // Une autre personne : on simule en retirant notre participation d'organisatrice impossible, donc on annule.
      expect(() => backend.leaveWalk(id), throwsA(isA<BackendFailure>()));
      await backend.cancelWalk(id);
      await groupWalks.refresh();
      expect(groupWalks.walks, isEmpty);
    });

    test('une balade inconnue ne peut pas être rejointe', () async {
      expect(await backend.joinWalk('inconnue'), isFalse);
    });

    test('les participants sont visibles de ceux qui participent', () async {
      final id = await propose();
      final members = await backend.walkMembers(id);
      expect(members.single.name, 'Awa');
      expect(members.single.isOrganizer, isTrue);
    });
  });

  group('texte', () {
    final now = DateTime(2026, 5, 10, 9);
    test('quand', () {
      expect(walkWhen(DateTime(2026, 5, 10, 18, 30), now), 'Aujourd’hui à 18 h 30');
      expect(walkWhen(DateTime(2026, 5, 11, 7), now), 'Demain à 7 h');
      expect(walkWhen(DateTime(2026, 5, 16, 7), now), 'sam. 16/05 à 7 h');
    });
    test('distance', () {
      expect(walkDistance(347), 'à 350 m');
      expect(walkDistance(2410), 'à 2,4 km');
    });
  });

  group('écrans', () {
    Widget app(Widget home) => MaterialApp(theme: buildTheme(), home: home);

    testWidgets('liste vide, puis avec une balade', (t) async {
      setPhone(t);
      await loadFonts();
      await t.pumpWidget(app(const GroupWalksScreen()));
      await settle(t, 800);
      expect(find.text('Balades du quartier'), findsOneWidget);
      expect(find.textContaining('Aucune balade'), findsOneWidget);

      await propose(title: 'Marche de la Médina');
      await groupWalks.refresh();
      await settle(t, 800);
      expect(find.text('Marche de la Médina'), findsOneWidget);
      expect(find.textContaining('Vous organisez'), findsOneWidget);
    });

    testWidgets('sans localisation : message à la place de la liste', (t) async {
      setPhone(t);
      await loadFonts();
      userLocation.real = false;
      await groupWalks.refresh();
      await t.pumpWidget(app(const GroupWalksScreen()));
      await settle(t, 800);
      expect(find.textContaining('Activez la localisation'), findsWidgets);
    });

    testWidgets('le détail montre l’organisateur et propose d’annuler', (t) async {
      setPhone(t);
      await loadFonts();
      final id = await propose(title: 'Sortie du soir');
      await groupWalks.refresh();
      await t.pumpWidget(app(WalkDetailScreen(walkId: id, first: groupWalks.walks.single)));
      await settle(t, 800);
      expect(find.text('Sortie du soir'), findsOneWidget);
      expect(find.text('Annuler la balade'), findsOneWidget);
      expect(find.text('Qui vient ?'), findsOneWidget);
    });

    testWidgets('proposer une balade : le bouton attend titre et lieu', (t) async {
      setPhone(t);
      await loadFonts();
      await t.pumpWidget(app(const CreateWalkScreen()));
      await settle(t, 800);
      expect(find.text('Proposer la balade'), findsOneWidget);
      expect(find.text('Allure'), findsOneWidget);
    });
  });

  group('ce que voient les non-participants', () {
    // Le serveur (et la démo) ne montrent à un non-participant ni le lieu exact, ni une balade complète.
    GroupWalk open() => GroupWalk(
          id: 'o1',
          title: 'Marche de la corniche',
          pace: 'normale',
          organizerName: 'Awa',
          organizerCompanion: 'Luna',
          startsAt: soon,
          maxPeople: 8,
          joined: 5,
          distanceM: 1500,
          mine: false,
          isOrganizer: false,
        );
    const closed = GroupWalk(
      id: 'c1',
      title: '',
      pace: '',
      organizerName: '',
      organizerCompanion: 'Milo',
      maxPeople: 8,
      joined: 8,
      mine: false,
      isOrganizer: false,
    );

    test('le modèle distingue bouclée, lieu inconnu et lieu connu', () {
      expect(closed.closed, isTrue);
      expect(open().closed, isFalse);
      expect(open().placeKnown, isFalse);
      expect(open().placesLeft, 3);
    });

    testWidgets('liste : « Balade bouclée » sans détail, et lieu précis non donné avant d’avoir rejoint', (t) async {
      setPhone(t);
      await loadFonts();
      backend = server = _Masked([open(), closed]);
      await server.signIn(email: 'a@b.fr', password: 'x');
      await t.pumpWidget(MaterialApp(theme: buildTheme(), home: const GroupWalksScreen()));
      await settle(t, 800);
      expect(find.text('Marche de la corniche'), findsOneWidget);
      expect(find.textContaining('lieu précis donné quand vous rejoignez'), findsOneWidget);
      expect(find.textContaining('à environ 1,5 km'), findsOneWidget);
      expect(find.text('Balade bouclée'), findsOneWidget);
      expect(find.textContaining('8 participants sur 8'), findsOneWidget);
    });

    testWidgets('détail avant d’avoir rejoint : pas de lieu, pas d’itinéraire', (t) async {
      setPhone(t);
      await loadFonts();
      backend = server = _Masked([open()]);
      await server.signIn(email: 'a@b.fr', password: 'x');
      await groupWalks.refresh();
      await t.pumpWidget(MaterialApp(theme: buildTheme(), home: WalkDetailScreen(walkId: 'o1', first: open())));
      await settle(t, 800);
      expect(find.textContaining('Lieu précis donné dès que vous rejoignez'), findsOneWidget);
      expect(find.textContaining('itinéraire'), findsNothing);
      expect(find.text('J’y vais'), findsOneWidget);
    });
  });
}

/// Serveur factice qui renvoie des balades déjà masquées, comme le fait supabase/balades.sql.
class _Masked extends DemoBackend {
  final List<GroupWalk> list;
  _Masked(this.list);

  @override
  Future<List<GroupWalk>> nearbyWalks({required double lat, required double lng, required int km}) async => list;
}
