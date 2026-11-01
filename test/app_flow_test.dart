import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/main.dart';
import 'package:projet/screens/splash.dart';
import 'package:projet/services/backend.dart';
import 'package:projet/services/demo_backend.dart';
import 'package:projet/state.dart';
import 'test_utils.dart';

void main() {
  // Chaque test repart d'une session vide (sinon l'appli reconnecterait l'utilisateur précédent).
  setUp(() {
    backend = DemoBackend();
    appState.reset();
  });

  testWidgets('création de compte : entrée → présentation → compte → code → profil → autorisations → balade',
      (t) async {
    setPhone(t);
    await loadFonts();
    await t.pumpWidget(const WoofApp());
    expect(find.text('Suis-moi, je connais le chemin.'), findsOneWidget);
    await t.pump(SplashScreen.duration);
    await settle(t, 1500);

    // Présentation
    expect(find.text('Votre chemin,\nun compagnon.'), findsOneWidget);
    await t.tap(find.text('Créer un compte'));
    await settle(t);

    // Étape 1 : compte (le bouton reste inactif tant que tout n'est pas valide)
    expect(find.text('VOTRE COMPTE · 1 SUR 3'), findsOneWidget);
    await t.tap(find.text('Créer mon compte'));
    await settle(t, 300);
    expect(find.text('VOTRE COMPTE · 2 SUR 3'), findsNothing);
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'Camille');
    await t.enterText(fields.at(1), 'camille.martin@email.fr');
    await t.enterText(fields.at(2), 'court');
    await settle(t, 300);
    expect(find.textContaining('Encore 7 caractères'), findsOneWidget);
    await t.enterText(fields.at(2), 'unmotdepasse12');
    await t.tap(find.textContaining('J’accepte les', findRichText: true));
    await settle(t, 300);
    await t.tap(find.text('Créer mon compte'));
    await settle(t);

    // Étape 2 : code à 6 chiffres
    expect(find.text('VOTRE COMPTE · 2 SUR 3'), findsOneWidget);
    expect(find.text('camille.martin@email.fr'), findsOneWidget);
    await t.enterText(find.byType(TextField), '4821');
    await settle(t, 300);
    expect(find.text('Encore 2 chiffres · le code expire dans 10 minutes.'), findsOneWidget);
    await t.enterText(find.byType(TextField), '482915');
    await settle(t, 300);
    await t.tap(find.text('Vérifier mon e-mail').last);
    await settle(t);

    // Étape 3 : profil (on change de compagnon préféré)
    expect(find.text('VOTRE COMPTE · 3 SUR 3'), findsOneWidget);
    await t.tap(find.text('La rêveuse'));
    await settle(t, 400);
    expect(appState.dog.name, 'Luna');
    expect(find.text('Continuer avec ce compagnon'), findsOneWidget);
    await t.tap(find.text('Continuer avec ce compagnon'));
    await settle(t);

    // Autorisations
    expect(find.text('Prêts pour\nle premier pas ?'), findsOneWidget);
    await t.tap(find.text('Continuer en mode carte'));
    await t.pump(const Duration(milliseconds: 900));
    await settle(t, 1500);

    // Début de balade : le compagnon choisi est conservé
    expect(find.text('Un nouveau flair\npour vos balades.'), findsOneWidget);
    expect(find.text("C'est parti avec votre compagnon"), findsOneWidget);
  });

  testWidgets('connexion et mot de passe oublié', (t) async {
    setPhone(t);
    await loadFonts();
    await t.pumpWidget(const WoofApp());
    await t.pump(SplashScreen.duration);
    await settle(t, 1500);

    await t.tap(find.text('Se connecter'));
    await settle(t);
    expect(find.text('Heureux de\nvous retrouver.'), findsOneWidget);

    // Mot de passe oublié → lien envoyé → retour
    await t.tap(find.text('Mot de passe oublié ?'));
    await settle(t);
    expect(find.text('On retrouve\nle bon chemin.'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'camille.martin@email.fr');
    await settle(t, 300);
    await t.tap(find.text('Recevoir le lien'));
    await settle(t, 300);
    expect(find.text('Lien envoyé · regardez votre boîte mail'), findsOneWidget);
    await t.tap(find.text('Revenir à la connexion'));
    await settle(t);

    // Connexion
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'camille.martin@email.fr');
    await t.enterText(fields.at(1), 'secret');
    await settle(t, 300);
    await t.tap(find.text('Se connecter').last);
    await settle(t, 1500);
    expect(find.text('Un nouveau flair\npour vos balades.'), findsOneWidget);
  });

  testWidgets('balade : compagnon → destination → itinéraire → guidage → carte → feu rouge → arrivée',
      (t) async {
    setPhone(t);
    await loadFonts();
    appState.select(0);
    await t.pumpWidget(const WoofApp());
    await t.pump(SplashScreen.duration);
    await settle(t, 1500);
    await t.tap(find.text('Se connecter'));
    await settle(t);
    final fields = find.byType(TextField);
    await t.enterText(fields.at(0), 'camille.martin@email.fr');
    await t.enterText(fields.at(1), 'secret');
    await settle(t, 300);
    await t.tap(find.text('Se connecter').last);
    await settle(t, 1500);

    // Le compagnon (Milo) est déjà là : on ne le change pas, on part.
    expect(find.text('Changer'), findsOneWidget);
    await t.tap(find.text("C'est parti avec votre compagnon"));
    await settle(t);

    // Destination (recherche filtrée)
    expect(find.text('Jardin du Luxembourg'), findsOneWidget);
    expect(find.text('Gare du Luxembourg'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'musée');
    await settle(t, 600);
    expect(find.text('Musée du Luxembourg'), findsOneWidget);
    expect(find.text('Jardin du Luxembourg'), findsNothing);
    await t.enterText(find.byType(TextField), 'zzz');
    await settle(t, 600);
    expect(find.textContaining('Aucun lieu trouvé'), findsOneWidget);
    await t.enterText(find.byType(TextField), 'jardin');
    await settle(t, 600);
    await t.tap(find.text("Voir l'itinéraire"));
    await settle(t);

    // Itinéraire
    expect(find.text('16 min'), findsOneWidget);
    await t.tap(find.text('Démarrer la démo avec votre compagnon'));
    await settle(t);

    // Guidage AR, puis carte, puis retour caméra
    expect(find.text('Tournez à droite'), findsOneWidget);
    await t.tap(find.byIcon(Icons.map_outlined));
    await settle(t);
    expect(find.text('Revenir à la caméra'), findsOneWidget);
    await t.tap(find.text('Revenir à la caméra'));
    await settle(t);

    // Feu rouge pendant le trajet, puis arrivée (la simulation avance seule)
    await t.pump(const Duration(seconds: 12));
    expect(find.text('Feu rouge, on attend'), findsOneWidget);
    await t.pump(const Duration(seconds: 6));
    expect(find.text('Tournez à droite'), findsNothing);
    await t.pump(const Duration(seconds: 14));
    await settle(t, 1500);

    // Arrivée, puis nouvelle balade : retour au choix du compagnon
    expect(find.text('Vous voilà arrivé !'), findsOneWidget);
    await t.tap(find.text('Une nouvelle balade'));
    await settle(t);
    expect(find.text('Un nouveau flair\npour vos balades.'), findsOneWidget);
  });
}
