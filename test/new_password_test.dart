import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/screens/new_password.dart';
import 'package:projet/services/backend.dart';
import 'package:projet/services/demo_backend.dart';
import 'package:projet/theme.dart';
import 'test_utils.dart';

class _RecordingBackend extends DemoBackend {
  final passwords = <String>[];
  BackendFailure? error;

  @override
  Future<void> setNewPassword(String password) async {
    if (error != null) throw error!;
    passwords.add(password);
  }
}

Future<void> _open(WidgetTester t) async {
  setPhone(t);
  await loadFonts();
  await t.pumpWidget(MaterialApp(theme: buildTheme(), home: const NewPasswordScreen()));
  await settle(t, 800);
}

void main() {
  late _RecordingBackend fake;
  late Backend previous;

  setUp(() {
    previous = backend;
    backend = fake = _RecordingBackend();
  });
  tearDown(() => backend = previous);

  testWidgets('le bouton reste inactif tant que le mot de passe est court ou différent', (t) async {
    await _open(t);
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'court');
    await t.enterText(fields.at(1), 'court');
    await settle(t, 300);
    await t.tap(find.text('Enregistrer'));
    await settle(t, 300);
    expect(fake.passwords, isEmpty);

    await t.enterText(fields.at(0), 'un-mot-de-passe-solide');
    await t.enterText(fields.at(1), 'un-autre-mot-de-passe');
    await settle(t, 300);
    await t.tap(find.text('Enregistrer'));
    await settle(t, 300);
    expect(fake.passwords, isEmpty);
  });

  testWidgets('un mot de passe valide est enregistré puis on revient à l’accueil', (t) async {
    await _open(t);
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'un-mot-de-passe-solide');
    await t.enterText(fields.at(1), 'un-mot-de-passe-solide');
    await settle(t, 300);
    await t.tap(find.text('Enregistrer'));
    await settle(t, 1500);
    expect(fake.passwords, ['un-mot-de-passe-solide']);
    expect(find.text('Un nouveau flair\npour vos balades.'), findsOneWidget);
  });

  testWidgets('une erreur du serveur est affichée et on reste sur l’écran', (t) async {
    fake.error = const BackendFailure('Le lien a expiré.');
    await _open(t);
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'un-mot-de-passe-solide');
    await t.enterText(fields.at(1), 'un-mot-de-passe-solide');
    await settle(t, 300);
    await t.tap(find.text('Enregistrer'));
    await settle(t, 500);
    expect(find.text('Le lien a expiré.'), findsOneWidget);
    expect(find.text('Nouveau mot de passe'), findsWidgets);
  });
}
