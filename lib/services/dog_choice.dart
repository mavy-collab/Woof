import 'backend.dart';
import '../state.dart';

/// Enregistre le compagnon choisi dans le profil, pour qu'il soit retrouvé à la prochaine ouverture de l'appli.
/// Sans compte (mode démo) ou hors connexion, le choix reste valable jusqu'à la fermeture de l'appli.
Future<void> saveDogChoice(Companion dog) async {
  if (backend.currentUser == null) return;
  try {
    await backend.saveProfile(appState.toProfile());
  } catch (_) {
    // Hors connexion ou compagnon réservé aux abonnés : le serveur garde l'ancien choix.
  }
}
