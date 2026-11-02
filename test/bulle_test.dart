import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/screens/meetings.dart';
import 'package:projet/services/alerts.dart';
import 'package:projet/services/backend.dart';
import 'package:projet/services/chat_service.dart';
import 'package:projet/services/demo_backend.dart';
import 'package:projet/services/meeting_log.dart';
import 'package:projet/services/plan_service.dart';
import 'package:projet/services/session.dart';
import 'package:projet/theme.dart';
import 'package:projet/widgets/count_badge.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DemoBackend server;
  late Backend previous;
  var clock = DateTime(2026, 5, 1, 12);

  Future<void> bone(int minutes, {String kind = 'bone_received'}) => meetingLog.record(
      dog: 'Awa', companion: 'Luna', place: '', at: clock.add(Duration(minutes: minutes)), kind: kind);

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    previous = backend;
    backend = server = DemoBackend();
    await server.signIn(email: 'a@b.fr', password: 'x');
    planService.setForTest();
    meetingLog.reset();
    chats.clear();
    clock = DateTime(2026, 5, 1, 12);
    alerts.now = () => clock;
    await alerts.init();
  });
  tearDown(() {
    backend = previous;
    alerts.now = DateTime.now;
    planService.setForTest();
    meetingLog.reset();
    chats.clear();
  });

  group('le nombre de notifications', () {
    test('rien au départ, et l’historique d’avant le premier lancement n’est pas compté', () async {
      expect(alerts.total, 0);
    });

    test('un os reçu, puis un message non lu, s’additionnent', () async {
      await bone(5);
      expect(alerts.total, 1);

      server.receive(server.openChat('Awa', 'Luna'), 'Coucou');
      await chats.refresh();
      expect(alerts.unreadMessages, 1);
      expect(alerts.total, 2);
    });

    test('un os envoyé ou une rencontre ne comptent pas', () async {
      await bone(5, kind: 'bone_sent');
      await bone(6, kind: 'meeting');
      expect(alerts.total, 0);
    });

    test('ouvrir « Mes rencontres » efface les os vus, pas les messages non lus', () async {
      await bone(5);
      await bone(6);
      server.receive(server.openChat('Awa', 'Luna'), 'Coucou');
      await chats.refresh();
      expect(alerts.total, 3);

      clock = clock.add(const Duration(minutes: 30));
      await alerts.markBonesSeen();
      expect(alerts.newBones, 0);
      expect(alerts.total, 1);

      await server.messages(chats.list.single.id); // lire la discussion
      await chats.refresh();
      expect(alerts.total, 0);
    });

    test('un os reçu après avoir tout vu est de nouveau compté', () async {
      clock = clock.add(const Duration(hours: 1));
      await alerts.markBonesSeen();
      await bone(90); // 13h30 : après le marqueur de 13h00
      expect(alerts.total, 1);
    });

    test('la déconnexion remet tout à zéro pour le compte suivant', () async {
      await bone(5);
      server.receive(server.openChat('Awa', 'Luna'), 'Coucou');
      await chats.refresh();
      expect(alerts.total, 2);

      clock = clock.add(const Duration(hours: 1));
      expect(await endSession(), isTrue);
      expect(alerts.total, 0);
    });
  });

  group('la bulle rouge', () {
    Widget app(Widget home) => MaterialApp(theme: buildTheme(), home: Scaffold(body: Center(child: home)));

    test('« 99+ » au-delà de 99', () {
      expect(badgeText(7), '7');
      expect(badgeText(99), '99');
      expect(badgeText(100), '99+');
    });

    testWidgets('rien à zéro, le nombre sinon', (t) async {
      setPhone(t);
      await t.pumpWidget(app(const CountBadge(count: 0, child: Icon(Icons.menu_book_outlined))));
      expect(find.text('0'), findsNothing);

      await t.pumpWidget(app(const CountBadge(count: 3, child: Icon(Icons.menu_book_outlined))));
      expect(find.text('3'), findsOneWidget);
      expect(find.bySemanticsLabel('3 notifications'), findsOneWidget);
    });

    testWidgets('la bulle suit le nombre de notifications, puis disparaît à l’ouverture de « Mes rencontres »', (t) async {
      setPhone(t);
      await t.pumpWidget(app(const AlertBadge(child: Icon(Icons.menu_book_outlined))));
      expect(find.text('1'), findsNothing);

      await bone(5);
      await t.pump();
      expect(find.text('1'), findsOneWidget);

      clock = clock.add(const Duration(hours: 1));
      await t.pumpWidget(app(const MeetingsScreen()));
      await settle(t);
      expect(alerts.newBones, 0);
    });
  });
}
