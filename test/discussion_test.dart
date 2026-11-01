import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/screens/chats.dart';
import 'package:projet/services/backend.dart';
import 'package:projet/services/chat_service.dart';
import 'package:projet/services/demo_backend.dart';
import 'package:projet/services/meeting_log.dart';
import 'package:projet/services/nearby_service.dart';
import 'package:projet/services/plan_service.dart';
import 'package:projet/services/session.dart';
import 'package:projet/theme.dart';
import 'package:projet/widgets/meeting_banner.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late DemoBackend server;
  late Backend previous;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    previous = backend;
    backend = server = DemoBackend();
    await server.signIn(email: 'a@b.fr', password: 'x');
    planService.setForTest();
    meetingLog.reset();
    chats.clear();
  });
  tearDown(() {
    backend = previous;
    planService.setForTest();
    meetingLog.reset();
    chats.clear();
  });

  group('règles de la discussion', () {
    test('un message arrive, se lit, et la liste compte les non lus', () async {
      final id = server.openChat('Awa', 'Luna');
      server.receive(id, 'Bonjour !');

      await chats.refresh();
      expect(chats.list.single.name, 'Awa');
      expect(chats.list.single.lastBody, 'Bonjour !');
      expect(chats.unread, 1);

      final read = await server.messages(id);
      expect(read.single.mine, isFalse);
      await chats.refresh();
      expect(chats.unread, 0);
    });

    test('on peut répondre, mais pas écrire plus de 3 fois d’affilée sans réponse', () async {
      final id = server.openChat('Awa', 'Luna');
      await server.sendMessage(id, 'un');
      await server.sendMessage(id, 'deux');
      await server.sendMessage(id, 'trois');
      await expectLater(server.sendMessage(id, 'quatre'), throwsA(isA<BackendFailure>()));

      server.receive(id, 'Salut !'); // elle répond : on peut de nouveau écrire
      await server.sendMessage(id, 'quatre');
      expect((await server.messages(id)).length, 5);
    });

    test('un message vide ou trop long est refusé', () async {
      final id = server.openChat('Awa', 'Luna');
      await expectLater(server.sendMessage(id, '   '), throwsA(isA<BackendFailure>()));
      await expectLater(server.sendMessage(id, 'a' * (chatMaxLength + 1)), throwsA(isA<BackendFailure>()));
    });

    test('bloquer fait disparaître la discussion de la liste', () async {
      final id = server.openChat('Awa', 'Luna');
      await server.blockConversation(id);

      await chats.refresh();
      expect(chats.list, isEmpty);
      await expectLater(server.sendMessage(id, 'toujours là ?'), throwsA(isA<BackendFailure>()));
    });

    test('signaler envoie le signalement avec le motif, et bloque', () async {
      final id = server.openChat('Awa', 'Luna');
      await server.reportConversation(id, 'Spam ou publicité');

      expect(server.reports, ['$id|Spam ou publicité']);
      await chats.refresh();
      expect(chats.list, isEmpty);
    });

    test('la déconnexion oublie les discussions sur le téléphone', () async {
      server.receive(server.openChat('Awa', 'Luna'), 'Coucou');
      await chats.refresh();
      expect(chats.list, isNotEmpty);

      expect(await endSession(), isTrue);
      expect(chats.list, isEmpty);
      expect(chats.loaded, isFalse);
    });

    test('la suppression du compte efface les discussions', () async {
      server.openChat('Awa', 'Luna');
      await deleteAccountAndData();
      await server.signIn(email: 'a@b.fr', password: 'x');
      expect(await server.conversations(), isEmpty);
    });
  });

  group('écrans', () {
    Widget app(Widget home) => MaterialApp(theme: buildTheme(), home: home);

    testWidgets('la liste affiche la discussion et son dernier message', (t) async {
      setPhone(t);
      final id = server.openChat('Awa', 'Luna');
      server.receive(id, 'Merci pour l’os !');

      await t.pumpWidget(app(const ChatsScreen()));
      await settle(t);

      expect(find.text('Awa'), findsOneWidget);
      expect(find.text('Merci pour l’os !'), findsOneWidget);
      expect(find.text('1'), findsOneWidget); // non lu
      // Le nom du modèle de chien n’est affiché nulle part.
      expect(find.text('Luna'), findsNothing);
    });

    testWidgets('on écrit un message, il apparaît dans le fil', (t) async {
      setPhone(t);
      final id = server.openChat('Awa', 'Luna');
      server.receive(id, 'Bonjour !');
      await chats.refresh();

      await t.pumpWidget(app(ChatScreen(chats.list.single)));
      await settle(t);
      expect(find.text('Bonjour !'), findsOneWidget);

      await t.enterText(find.byType(TextField), 'Salut Awa');
      await t.tap(find.byTooltip('Envoyer'));
      await settle(t);

      expect(find.text('Salut Awa'), findsOneWidget);
      expect(find.text('Bonjour !'), findsOneWidget);
    });

    testWidgets('une discussion coupée par l’autre ne propose plus d’écrire', (t) async {
      setPhone(t);
      final gone = Conversation(id: 'x', name: 'Awa', companion: 'Luna', lastAt: DateTime(2026, 1, 1), unavailable: true);
      server.openChat('Awa', 'Luna');

      await t.pumpWidget(app(ChatScreen(gone)));
      await t.pump();

      expect(find.text('Cette conversation n’est plus disponible.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
    });

    testWidgets('l’os s’accompagne d’un petit mot facultatif', (t) async {
      setPhone(t);
      String? result = 'pas encore';
      await t.pumpWidget(app(Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await showDialog<String>(context: context, builder: (_) => const BoneNoteDialog(name: 'Awa')),
          child: const Text('ouvrir'),
        ),
      )));
      await t.tap(find.text('ouvrir'));
      await settle(t);
      expect(find.text('Un os pour Awa'), findsOneWidget);

      await t.enterText(find.byType(TextField), '  Beau chien !  ');
      await t.tap(find.text('Envoyer l’os'));
      await settle(t);
      expect(result, 'Beau chien !');

      await t.tap(find.text('ouvrir'));
      await settle(t);
      await t.tap(find.text('Envoyer l’os')); // sans mot
      await settle(t);
      expect(result, '');

      await t.tap(find.text('ouvrir'));
      await settle(t);
      await t.tap(find.text('Annuler'));
      await settle(t);
      expect(result, isNull);
    });
  });

  test('le petit mot de l’os part avec l’os', () async {
    final seen = <String>[];
    backend = _Spy(seen);
    await backend.signIn(email: 'a@b.fr', password: 'x');
    expect(await nearby.sendBone(const NearbyDog('r1', 'Awa', 'Luna'), note: 'Beau chien !'), isTrue);
    expect(seen, ['r1|Beau chien !']);
  });
}

class _Spy extends DemoBackend {
  final List<String> seen;
  _Spy(this.seen);

  @override
  Future<bool> sendBone(String ref, {String note = ''}) async {
    seen.add('$ref|$note');
    return true;
  }
}
