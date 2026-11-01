import 'package:flutter_test/flutter_test.dart';
import 'package:projet/services/backend.dart';
import 'package:projet/services/demo_backend.dart';
import 'package:projet/services/meeting_log.dart';
import 'package:projet/services/nearby_service.dart';
import 'package:projet/services/plan_service.dart';
import 'package:projet/services/session.dart';
import 'package:projet/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Serveur factice dont la déconnexion peut échouer sans fermer la session.
class _Server extends DemoBackend {
  bool failSignOut = false;
  bool failDelete = false;
  int signOuts = 0;
  int deletions = 0;

  @override
  Future<void> deleteAccount() async {
    deletions++;
    if (failDelete) throw const BackendFailure('hors ligne');
    await super.deleteAccount();
  }

  @override
  Future<void> signOut() async {
    signOuts++;
    if (failSignOut) throw const BackendFailure('hors ligne');
    await super.signOut();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Server server;
  late Backend previous;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    previous = backend;
    backend = server = _Server();
    await server.signIn(email: 'a@b.fr', password: 'x');
    planService.setForTest();
    meetingLog.reset();
    appState.select(0);
  });
  tearDown(() {
    backend = previous;
    planService.setForTest();
    meetingLog.reset();
    appState.reset();
  });

  group('déconnexion', () {
    test('ferme la session et efface ce qui appartient à l’utilisateur sur ce téléphone', () async {
      planService.setForTest(plus: true);
      appState.update(() => appState.userName = 'Awa');
      appState.select(1);
      await meetingLog.record(dog: 'Ani', companion: 'Luna', place: 'Ouakam', at: DateTime(2026, 1, 1));

      expect(await endSession(), isTrue);

      expect(backend.currentUser, isNull);
      expect(appState.userName, isEmpty);
      expect(appState.selected, 0);
      expect(planService.isPlus, isFalse);
      expect(meetingLog.entries, isEmpty);
      meetingLog.reset();
      await meetingLog.init(); // rien n'a été laissé dans la mémoire du téléphone
      expect(meetingLog.entries, isEmpty);
    });

    test('le mode rencontre est coupé avant la déconnexion', () async {
      nearby.enabled = true;
      await endSession();
      expect(nearby.enabled, isFalse);
    });

    test('sans réseau : on reste connecté et rien n’est effacé', () async {
      server.failSignOut = true;
      planService.setForTest(plus: true);
      await meetingLog.record(dog: 'Ani', companion: 'Luna', place: '', at: DateTime(2026, 1, 1));

      expect(await endSession(), isFalse);

      expect(backend.currentUser, isNotNull);
      expect(planService.isPlus, isTrue);
      expect(meetingLog.entries, hasLength(1));
    });
  });

  group('suppression du compte', () {
    test('efface le compte sur le serveur et tout ce qui reste sur ce téléphone', () async {
      planService.setForTest(plus: true);
      appState.update(() => appState.userName = 'Awa');
      await meetingLog.record(dog: 'Ani', companion: 'Luna', place: 'Ouakam', at: DateTime(2026, 1, 1));

      await deleteAccountAndData();

      expect(server.deletions, 1);
      expect(backend.currentUser, isNull);
      expect(appState.userName, isEmpty);
      expect(planService.isPlus, isFalse);
      expect(meetingLog.entries, isEmpty);
    });

    test('le mode rencontre est coupé avant la suppression', () async {
      nearby.enabled = true;
      await deleteAccountAndData();
      expect(nearby.enabled, isFalse);
    });

    test('si le serveur échoue : le compte et les données du téléphone restent intacts', () async {
      server.failDelete = true;
      planService.setForTest(plus: true);
      appState.update(() => appState.userName = 'Awa');

      await expectLater(deleteAccountAndData(), throwsA(isA<BackendFailure>()));

      expect(backend.currentUser, isNotNull);
      expect(appState.userName, 'Awa');
      expect(planService.isPlus, isTrue);
    });
  });

  group('offre Woof+ retenue au démarrage', () {
    test('un abonné voit « Woof+ » dès l’ouverture, avant que le serveur ait répondu', () async {
      SharedPreferences.setMockInitialValues({'plan_plus_v1': true, 'plan_plus_until_v1': 0});
      planService.setForTest();
      await planService.init();
      expect(planService.isPlus, isTrue);
    });

    test('un abonnement échu n’est plus affiché', () async {
      final past = DateTime.now().subtract(const Duration(days: 1)).millisecondsSinceEpoch;
      SharedPreferences.setMockInitialValues({'plan_plus_v1': true, 'plan_plus_until_v1': past});
      planService.setForTest();
      await planService.init();
      expect(planService.isPlus, isFalse);
    });

    test('sans compte connecté, jamais de « Woof+ »', () async {
      SharedPreferences.setMockInitialValues({'plan_plus_v1': true, 'plan_plus_until_v1': 0});
      await server.signOut();
      planService.setForTest();
      await planService.init();
      expect(planService.isPlus, isFalse);
    });
  });

  group('statistiques du carnet', () {
    final today = DateTime(2026, 5, 10, 15);
    MeetingEntry e(String dog, String companion, DateTime at, {String place = 'Ouakam'}) =>
        MeetingEntry(dog: dog, companion: companion, place: place, at: at);

    test('totaux, copains différents, quartier favori, dernière rencontre', () {
      final log = [
        e('Ani', 'Luna', DateTime(2026, 5, 10, 9)),
        e('ani', 'Luna', DateTime(2026, 5, 10, 12)), // même chien, majuscule différente
        e('Zed', 'Oscar', DateTime(2026, 5, 8, 18), place: 'Yoff'),
        e('Kim', 'Milo', DateTime(2026, 5, 7, 8), place: 'Ouakam'),
      ];
      final s = statsFor(log, today);
      expect(s.total, 4);
      expect(s.distinctDogs, 3);
      expect(s.topPlace, 'Ouakam');
      expect(s.latest!.dog, 'ani');
      expect(s.perCompanion['Luna'], 2);
    });

    test('la semaine : le dernier jour est aujourd’hui, au-delà de 7 jours on ne compte pas', () {
      final log = [
        e('A', 'Luna', DateTime(2026, 5, 10, 9)),
        e('B', 'Luna', DateTime(2026, 5, 10, 10)),
        e('C', 'Luna', DateTime(2026, 5, 4, 10)), // il y a 6 jours : premier jour de la semaine
        e('D', 'Luna', DateTime(2026, 5, 3, 10)), // il y a 7 jours : trop vieux
      ];
      expect(statsFor(log, today).lastWeek, [1, 0, 0, 0, 0, 0, 2]);
    });

    test('carnet vide', () {
      final s = statsFor(const [], today);
      expect(s.total, 0);
      expect(s.latest, isNull);
      expect(s.topPlace, isEmpty);
      expect(s.lastWeek, everyElement(0));
    });

    test('les badges avancent : 4 copains sur 5, pas encore gagné', () {
      final log = [for (var i = 0; i < 4; i++) e('Chien$i', 'Luna', today.subtract(Duration(minutes: i)))];
      final b = badgesFor(log, today).firstWhere((b) => b.id == 'friends');
      expect(b.value, 4);
      expect(b.goal, 5);
      expect(b.earned, isFalse);
      expect(b.progress, closeTo(0.8, 0.001));
    });
  });
}
