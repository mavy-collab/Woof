import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/new_password.dart';
import 'screens/splash.dart';
import 'services/alerts.dart';
import 'services/backend.dart';
import 'services/chat_service.dart';
import 'services/dog_choice.dart';
import 'services/group_walks.dart';
import 'services/launcher_icon.dart';
import 'services/meeting_log.dart';
import 'services/navigation.dart';
import 'services/nearby_service.dart';
import 'services/plan_service.dart';
import 'state.dart';
import 'widgets/meeting_banner.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  appState.onChosen = saveDogChoice;
  try {
    await backend.init(); // session éventuelle restaurée depuis le téléphone
    await meetingLog.init(); // le carnet d'abord : le mode rencontre y écrit dès son démarrage
    await alerts.init(); // la bulle rouge des notifications
    unawaited(meetingLog.sync()); // le rattrape avec celui du compte (sans attendre le réseau)
    unawaited(chats.refresh()); // messages non lus, pour le badge
    await planService.init(); // dernière offre connue : « Woof+ » s'affiche tout de suite, sans attendre le serveur
    // Mode rencontre : relit le réglage, et affiche une notification quand un chien est croisé.
    await nearby.init();
    // Woof+ : l'icône de l'appli prend le chien choisi (appliqué quand l'appli passe en arrière-plan).
    await launcherIcon.init();
    await groupWalks.init();
    groupWalks.startWatching();
    groupWalks.fresh.listen(showWalksBanner);
    nearby.meetings.listen(showMeetingBanner);
    nearby.bones.listen(showBoneBanner);
    // Retour par le lien « mot de passe oublié » : on ouvre l'écran du nouveau mot de passe.
    backend.passwordRecovery.listen((_) {
      navigatorKey.currentState?.push(MaterialPageRoute(builder: (_) => const NewPasswordScreen()));
    });
  } catch (e) {
    // Ne jamais rester bloqué sur l'écran de lancement : l'appli s'ouvre, les écrans de compte
    // afficheront alors une erreur lisible au lieu d'un écran figé.
    debugPrint('Initialisation du backend impossible : $e');
  }
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // Plein écran : l'appli passe derrière la barre d'état et la barre de navigation.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
    statusBarIconBrightness: Brightness.dark,
    systemNavigationBarIconBrightness: Brightness.dark,
  ));
  runApp(const WoofApp());
}

class WoofApp extends StatelessWidget {
  const WoofApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        navigatorKey: navigatorKey,
        scaffoldMessengerKey: messengerKey,
        title: 'Woof',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: const SplashScreen(),
      );
}
