import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/services/backend.dart';
import 'package:projet/services/demo_backend.dart';
import 'package:projet/services/meeting_log.dart';
import 'package:projet/services/plan_service.dart';
import 'package:projet/services/session.dart';
import 'package:projet/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Serveur factice dont l'envoi au carnet du compte peut tomber en panne (pas de réseau).
class _Server extends DemoBackend {
  bool offline = false;

  @override
  Future<void> logInteraction(JournalRow row) async {
    if (offline) throw const BackendFailure('hors ligne');
    await super.logInteraction(row);
  }

  @override
  Future<List<JournalRow>> loadJournal() async {
    if (offline) throw const BackendFailure('hors ligne');
    return super.loadJournal();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _Server server;
  late Backend previous;

  Future<void> met(String dog, int day, {String kind = 'meeting'}) =>
      meetingLog.record(dog: dog, companion: 'Luna', place: 'Ouakam', at: DateTime(2026, 3, day), kind: kind);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    previous = backend;
    backend = server = _Server();
    await server.signIn(email: 'a@b.fr', password: 'x');
    planService.setForTest();
    meetingLog.reset();
    appState.reset();
  });
  tearDown(() {
    backend = previous;
    planService.setForTest();
    meetingLog.reset();
    appState.reset();
  });

  test('chaque interaction est notée : chien croisé, os envoyé, os reçu', () async {
    await met('Ani', 1);
    await met('Ani', 2, kind: 'bone_sent');
    await met('Ani', 3, kind: 'bone_received');

    expect(meetingLog.entries.map((e) => e.kind), ['bone_received', 'bone_sent', 'meeting']);
    expect((await server.loadJournal()).map((r) => r.kind), ['bone_received', 'bone_sent', 'meeting']);
  });

  test('les os ne comptent pas comme des rencontres dans les chiffres et les badges', () async {
    await met('Ani', 1);
    await met('Ani', 2, kind: 'bone_sent');
    await met('Zed', 3, kind: 'bone_received');

    final today = DateTime(2026, 3, 3);
    expect(statsFor(meetingLog.entries, today).total, 1);
    expect(statsFor(meetingLog.entries, today).distinctDogs, 1);
    expect(badgesFor(meetingLog.entries, today).firstWhere((b) => b.id == 'friends').value, 1);
  });

  test('la déconnexion n’efface pas le carnet : il revient à la reconnexion, os compris', () async {
    await met('Ani', 1);
    await met('Ani', 2, kind: 'bone_sent');

    expect(await endSession(), isTrue);
    expect(meetingLog.entries, isEmpty); // plus rien sur le téléphone…

    await server.signIn(email: 'a@b.fr', password: 'x');
    await meetingLog.sync();
    expect(meetingLog.entries.map((e) => e.kind), ['bone_sent', 'meeting']); // …mais tout est sur le compte
  });

  test('changer de chien ne touche pas au carnet', () async {
    await met('Ani', 1);
    await met('Zed', 2);

    appState.select(1);
    appState.select(2);
    await meetingLog.sync();

    expect(meetingLog.entries.map((e) => e.dog), ['Zed', 'Ani']);
  });

  test('une réinstallation (téléphone vide) retrouve tout le carnet du compte', () async {
    await met('Ani', 1);
    await met('Zed', 2, kind: 'bone_received');

    SharedPreferences.setMockInitialValues({}); // l'appli est réinstallée : plus rien sur le téléphone
    meetingLog.reset();
    await meetingLog.sync();

    expect(meetingLog.entries.map((e) => e.dog), ['Zed', 'Ani']);
  });

  test('sans réseau : la ligne reste sur le téléphone, puis part sur le compte au retour du réseau', () async {
    server.offline = true;
    await met('Ani', 1);
    expect(meetingLog.entries, hasLength(1));

    server.offline = false;
    expect(await server.loadJournal(), isEmpty);
    await meetingLog.sync();
    expect((await server.loadJournal()).map((r) => r.name), ['Ani']);
  });

  test('un carnet d’avant les comptes est envoyé sur le compte à la première connexion', () async {
    SharedPreferences.setMockInitialValues({
      'meeting_log_v1': jsonEncode([
        {'d': 'Vieux', 'c': 'Milo', 'p': 'Médina', 't': DateTime(2026, 1, 5).toIso8601String()},
      ]),
    });
    meetingLog.reset();
    await meetingLog.sync();

    expect(meetingLog.entries.map((e) => e.dog), ['Vieux']);
    expect((await server.loadJournal()).map((r) => r.name), ['Vieux']);
  });

  test('la copie d’un autre compte sur ce téléphone n’est jamais mélangée avec celui qui se connecte', () async {
    SharedPreferences.setMockInitialValues({
      'meeting_owner_v1': 'quelqu-un-d-autre',
      'meeting_log_v1': jsonEncode([
        {'d': 'Secret', 'c': 'Milo', 'p': '', 't': DateTime(2026, 1, 5).toIso8601String(), 'k': 'meeting'},
      ]),
    });
    meetingLog.reset();
    await meetingLog.sync();

    expect(meetingLog.entries, isEmpty);
    expect(await server.loadJournal(), isEmpty); // et il n'a pas été envoyé sur le compte de l'autre
  });

  test('renvoyer deux fois la même ligne ne la double pas', () async {
    await met('Ani', 1);
    await meetingLog.sync();
    await meetingLog.sync();

    expect(meetingLog.entries, hasLength(1));
    expect(await server.loadJournal(), hasLength(1));
  });

  test('la suppression du compte efface le carnet du compte et celui du téléphone', () async {
    await met('Ani', 1);
    await deleteAccountAndData();

    expect(meetingLog.entries, isEmpty);
    await server.signIn(email: 'a@b.fr', password: 'x');
    expect(await server.loadJournal(), isEmpty);
  });
}
