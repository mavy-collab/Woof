import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/main.dart';
import 'package:projet/screens/login.dart';
import 'package:projet/screens/splash.dart';
import 'package:projet/screens/signup.dart';
import 'package:projet/screens/verify.dart';
import 'package:projet/services/backend.dart';
import 'package:projet/services/demo_backend.dart';
import 'package:projet/services/directions_service.dart';
import 'package:projet/state.dart';
import 'package:projet/theme.dart';
import 'test_utils.dart';

/// Faux serveur dont on pilote les réponses.
class FakeBackend extends DemoBackend {
  BackendFailure? signInError, verifyError;
  bool needsCode = true;
  Profile? stored;
  final saved = <Profile>[];

  @override
  Future<bool> signUp({required String email, required String password, required String firstName}) async => needsCode;

  @override
  Future<void> signIn({required String email, required String password}) async {
    if (signInError != null) throw signInError!;
    await super.signIn(email: email, password: password);
  }

  @override
  Future<void> verifySignupCode({required String email, required String code}) async {
    if (verifyError != null) throw verifyError!;
  }

  @override
  Future<Profile?> loadProfile() async => stored;

  @override
  Future<void> saveProfile(Profile profile) async => saved.add(profile);
}

Future<void> pumpScreen(WidgetTester t, Widget screen) async {
  setPhone(t);
  await loadFonts();
  await t.pumpWidget(MaterialApp(theme: buildTheme(), home: screen));
  await settle(t, 800);
}

void main() {
  late FakeBackend fake;
  final original = backend;

  setUp(() {
    fake = FakeBackend();
    backend = fake;
    appState.reset();
  });
  tearDown(() => backend = original);

  test('mode démo : tout code accepté, session et profil gardés en mémoire', () async {
    final demo = DemoBackend();
    expect(demo.currentUser, isNull);
    expect(await demo.signUp(email: 'a@b.fr', password: 'x' * 12, firstName: 'Léa'), isTrue);
    await demo.verifySignupCode(email: 'a@b.fr', code: '123456');
    expect(demo.currentUser?.email, 'a@b.fr');
    await demo.saveProfile(const Profile(firstName: 'Léa', companion: 'Luna', avatarIsInitial: true, cameraEnabled: false));
    expect((await demo.loadProfile())?.companion, 'Luna');
    await demo.signOut();
    expect(demo.currentUser, isNull);
    expect(await demo.loadProfile(), isNull);
  });

  test('le profil s’applique à l’état de l’appli (compagnon, prénom, avatar, caméra)', () {
    appState.applyProfile(const Profile(firstName: 'Léa', companion: 'Oscar', avatarIsInitial: false, cameraEnabled: true));
    expect(appState.dog.name, 'Oscar');
    expect(appState.userName, 'Léa');
    expect(appState.avatarIsInitial, isFalse);
    expect(appState.cameraEnabled, isTrue);
    final back = appState.toProfile();
    expect(back.companion, 'Oscar');
    expect(back.firstName, 'Léa');
    // un compagnon inconnu ne casse rien
    appState.applyProfile(const Profile(firstName: 'Zoé', companion: 'Inconnu', avatarIsInitial: true, cameraEnabled: false));
    expect(appState.dog.name, 'Oscar');
  });

  test('lieu : durée et distance déduites de la distance', () {
    const p = Place('Jardin', 'Paris', 1.2, PlaceKind.park, '');
    expect(p.minutes, 16);
    expect(p.meters, 1200);
  });

  testWidgets('connexion refusée : le message du serveur s’affiche et on reste sur l’écran', (t) async {
    fake.signInError = const BackendFailure('E-mail ou mot de passe incorrect.');
    await pumpScreen(t, const LoginScreen());
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'camille.martin@email.fr');
    await t.enterText(fields.at(1), 'mauvais');
    await settle(t, 300);
    await t.tap(find.text('Se connecter').last);
    await settle(t, 300);
    expect(find.text('E-mail ou mot de passe incorrect.'), findsOneWidget);
    expect(find.text('Heureux de\nvous retrouver.'), findsOneWidget);
  });

  testWidgets('connexion réussie : le profil enregistré est retrouvé (compagnon préféré)', (t) async {
    fake.stored = const Profile(firstName: 'Léa', companion: 'Oscar', avatarIsInitial: true, cameraEnabled: false);
    await pumpScreen(t, const LoginScreen());
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'lea@email.fr');
    await t.enterText(fields.at(1), 'secret');
    await settle(t, 300);
    await t.tap(find.text('Se connecter').last);
    await settle(t, 1500);
    expect(appState.dog.name, 'Oscar');
    expect(find.text("C'est parti avec votre compagnon"), findsOneWidget);
  });

  testWidgets('code invalide : message d’erreur sous les cases, effacé dès qu’on retape', (t) async {
    fake.verifyError = const BackendFailure('Ce code a expiré ou n’est pas valide. Demandez-en un nouveau.');
    appState.update(() => appState.email = 'lea@email.fr');
    await pumpScreen(t, const VerifyScreen());
    await t.enterText(find.byType(TextField), '123456');
    await settle(t, 300);
    await t.tap(find.text('Vérifier mon e-mail').last);
    await settle(t, 300);
    expect(find.text('Ce code a expiré ou n’est pas valide. Demandez-en un nouveau.'), findsOneWidget);
    await t.enterText(find.byType(TextField), '12345');
    await settle(t, 300);
    expect(find.text('Ce code a expiré ou n’est pas valide. Demandez-en un nouveau.'), findsNothing);
  });

  testWidgets('inscription sans confirmation e-mail : on passe directement au profil', (t) async {
    fake.needsCode = false;
    await pumpScreen(t, const SignUpScreen());
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'Léa');
    await t.enterText(fields.at(1), 'lea@email.fr');
    await t.enterText(fields.at(2), 'unmotdepasse12');
    await t.tap(find.textContaining('J’accepte les', findRichText: true));
    await settle(t, 300);
    await t.tap(find.text('Créer mon compte'));
    await settle(t);
    expect(find.text('VOTRE COMPTE · 3 SUR 3'), findsOneWidget);
    expect(appState.userName, 'Léa');
    expect(appState.email, 'lea@email.fr');
  });

  testWidgets('session existante : l’appli reconnecte et retrouve le compagnon préféré', (t) async {
    setPhone(t);
    await loadFonts();
    fake.stored = const Profile(firstName: 'Léa', companion: 'Luna', avatarIsInitial: true, cameraEnabled: false);
    await fake.signIn(email: 'lea@email.fr', password: 'secret'); // session déjà ouverte
    await t.pumpWidget(const WoofApp());
    await t.pump(SplashScreen.duration);
    await settle(t, 1500);
    expect(find.text("C'est parti avec votre compagnon"), findsOneWidget); // directement le choix du compagnon
    expect(find.text('Votre chemin,\nun compagnon.'), findsNothing); // pas la présentation
  });

  testWidgets('sans session : l’appli affiche la présentation', (t) async {
    setPhone(t);
    await loadFonts();
    await t.pumpWidget(const WoofApp());
    await t.pump(SplashScreen.duration);
    await settle(t, 1500);
    expect(find.text('Votre chemin,\nun compagnon.'), findsOneWidget);
  });

  testWidgets('le profil est enregistré avec le compagnon choisi', (t) async {
    await pumpScreen(t, const SignUpScreen());
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'Léa');
    await t.enterText(fields.at(1), 'lea@email.fr');
    await t.enterText(fields.at(2), 'unmotdepasse12');
    await t.tap(find.textContaining('J’accepte les', findRichText: true));
    await settle(t, 300);
    await t.tap(find.text('Créer mon compte'));
    await settle(t);
    await t.enterText(find.byType(TextField), '482915');
    await settle(t, 300);
    await t.tap(find.text('Vérifier mon e-mail').last);
    await settle(t);
    await t.tap(find.text('La rêveuse'));
    await settle(t, 400);
    await t.tap(find.text('Continuer avec ce compagnon'));
    await settle(t);
    expect(fake.saved.single.companion, 'Luna');
    expect(fake.saved.single.firstName, 'Léa');
  });
}
