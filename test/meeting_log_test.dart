import 'package:projet/state.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/services/backend.dart';
import 'package:projet/services/demo_backend.dart';
import 'package:projet/services/location_service.dart';
import 'package:projet/services/meeting_log.dart';
import 'package:projet/services/nearby_service.dart';
import 'package:projet/services/plan_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Server extends DemoBackend {
  List<NearbyDog> near = const [];
  int? lastRadius;

  @override
  Future<List<NearbyDog>> pingNearby(
      {required double lat, required double lng, required String dog, required String companion, int radius = 50}) async {
    lastRadius = radius;
    return near;
  }
}

MeetingEntry _e(String companion, DateTime at, {String dog = 'Ani'}) =>
    MeetingEntry(dog: dog, companion: companion, place: 'Ouakam', at: at);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('badges', () {
    final today = DateTime(2026, 5, 10, 15);

    test('carnet vide : aucun badge', () {
      expect(badgesFor(const [], today).where((b) => b.earned), isEmpty);
    });

    test('première rencontre, puis 10 rencontres', () {
      var log = [_e('Luna', today)];
      expect(badgesFor(log, today).where((b) => b.earned).map((b) => b.id), ['first']);
      log = [for (var i = 0; i < 10; i++) _e('Luna', today.subtract(Duration(minutes: i)))];
      expect(badgesFor(log, today).where((b) => b.earned).map((b) => b.id), containsAll(['first', 'ten']));
      expect(badgesFor(log, today).firstWhere((b) => b.id == 'fifty').earned, isFalse);
    });

    test('série de jours : compte aujourd’hui ou hier, s’arrête au premier jour sans rencontre', () {
      final log = [
        _e('Luna', DateTime(2026, 5, 10, 9)),
        _e('Luna', DateTime(2026, 5, 9, 18)),
        _e('Luna', DateTime(2026, 5, 8, 8)),
        _e('Luna', DateTime(2026, 5, 6, 8)), // le 7 manque : la série s'arrête avant
      ];
      expect(meetingStreak(log, today), 3);
      expect(meetingStreak(log, DateTime(2026, 5, 11, 10)), 3); // rien aujourd'hui, mais hier : la série tient
      expect(meetingStreak(log, DateTime(2026, 5, 12, 10)), 0); // deux jours sans rencontre : perdue
      expect(badgesFor(log, today).firstWhere((b) => b.id == 'streak3').earned, isTrue);
      expect(badgesFor(log, today).firstWhere((b) => b.id == 'streak7').earned, isFalse);
    });

    test('« toute la meute » demande tous les compagnons', () {
      final names = [for (final c in companions) c.name];
      final five = [for (final n in names.take(companions.length - 1)) _e(n, today)];
      expect(badgesFor(five, today).firstWhere((b) => b.id == 'pack').earned, isFalse);
      expect(badgesFor([...five, _e(names.last, today)], today).firstWhere((b) => b.id == 'pack').earned, isTrue);
    });
  });

  group('carnet', () {
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      meetingLog.reset();
    });

    test('se souvient des rencontres après un redémarrage, la plus récente en premier', () async {
      await meetingLog.record(dog: 'Ani', companion: 'Luna', place: 'Ouakam', at: DateTime(2026, 1, 1));
      await meetingLog.record(dog: 'Zed', companion: 'Oscar', place: '', at: DateTime(2026, 1, 2));
      meetingLog.reset();
      await meetingLog.init();
      expect(meetingLog.entries.map((e) => e.dog), ['Zed', 'Ani']);
    });

    test('une rencontre notée avant la fin du chargement n’écrase pas l’historique', () async {
      await meetingLog.record(dog: 'Ani', companion: 'Luna', place: 'Ouakam', at: DateTime(2026, 1, 1));
      meetingLog.reset(); // redémarrage de l'appli : le carnet n'est pas encore relu

      // Le mode rencontre croise un chien tout de suite, pendant que le chargement est en cours.
      final loading = meetingLog.init();
      await meetingLog.record(dog: 'Zed', companion: 'Oscar', place: '', at: DateTime(2026, 1, 2));
      await loading;

      expect(meetingLog.entries.map((e) => e.dog), ['Zed', 'Ani']);
      meetingLog.reset();
      await meetingLog.init();
      expect(meetingLog.entries.map((e) => e.dog), ['Zed', 'Ani']); // et c'est bien enregistré sur le téléphone
    });

    test('un carnet abîmé ne fait pas planter l’appli', () async {
      SharedPreferences.setMockInitialValues({'meeting_log_v1': 'pas du json'});
      await meetingLog.init();
      expect(meetingLog.entries, isEmpty);
    });

    test('le carnet est limité à ${MeetingLog.maxEntries} rencontres', () async {
      for (var i = 0; i < MeetingLog.maxEntries + 5; i++) {
        await meetingLog.record(dog: 'd$i', companion: 'Milo', place: '', at: DateTime(2026, 1, 1).add(Duration(minutes: i)));
      }
      expect(meetingLog.entries, hasLength(MeetingLog.maxEntries));
      expect(meetingLog.entries.first.dog, 'd${MeetingLog.maxEntries + 4}');
    });
  });

  group('rayon et rencontres', () {
    late _Server server;
    late Backend previous;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      meetingLog.reset();
      previous = backend;
      backend = server = _Server();
      await server.signIn(email: 'a@b.fr', password: 'x');
      userLocation.real = true;
      userLocation.point = (lat: 14.69, lng: -17.44);
      userLocation.accuracy = null;
      nearby.reset();
      nearby.enabled = true;
      planService.setForTest();
      await nearby.setRadius(50);
    });
    tearDown(() async {
      backend = previous;
      nearby.enabled = false;
      planService.setForTest();
      await nearby.setRadius(50);
    });

    test('gratuit : toujours 50 m, même si un autre rayon est mémorisé', () async {
      await nearby.setRadius(100);
      expect(nearby.chosenRadius, 100);
      expect(nearby.radius, 50);
      await nearby.tick();
      expect(server.lastRadius, 50);
    });

    test('Woof+ : le rayon choisi est envoyé au serveur', () async {
      planService.setForTest(plus: true);
      await nearby.setRadius(25);
      await nearby.tick();
      expect(server.lastRadius, 25);
      await nearby.setRadius(100);
      expect(nearby.radius, 100);
    });

    test('un rayon non proposé est refusé', () async {
      await nearby.setRadius(500);
      expect(nearby.chosenRadius, 50);
    });

    test('chaque chien croisé est noté dans le carnet, même sans Woof+', () async {
      server.near = const [NearbyDog('r1', 'Ani', 'Luna')];
      await nearby.tick();
      await Future<void>.delayed(Duration.zero);
      expect(meetingLog.entries.map((e) => e.dog), ['Ani']);
    });

    test('la phrase de rencontre annonce le bon rayon', () {
      final text = meetingMessage(mine: 'Milo', other: 'Ani', pick: 1, radius: 100);
      expect(text, contains('100 m'));
      expect(text.contains('{'), isFalse);
    });
  });
}
