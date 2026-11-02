import 'alerts.dart';
import 'backend.dart';
import 'chat_service.dart';
import 'group_walks.dart';
import 'meeting_log.dart';
import 'nearby_service.dart';
import 'plan_service.dart';
import '../state.dart';

/// Ferme la session de l'utilisateur sur ce téléphone. Renvoie `true` si c'est fait.
///
/// Le mode rencontre est coupé d'abord (la position est retirée du serveur), puis le compte est fermé, puis tout ce
/// qui appartient à l'utilisateur est oublié sur ce téléphone : profil, offre Woof+ et carnet de rencontres.
/// Les vidéos de balade déjà enregistrées restent sur le téléphone jusqu'à leur envoi.
Future<bool> endSession() async {
  try {
    await nearby.setEnabled(false);
  } catch (_) {}
  await meetingLog.sync(); // envoie sur le compte ce qui n'y est pas encore, avant d'oublier la copie du téléphone
  try {
    await backend.signOut();
  } on BackendFailure {
    // Sans réseau, la session locale est parfois quand même fermée : on vérifie ci-dessous.
  }
  if (backend.currentUser != null) return false;
  await _forgetLocalData();
  return true;
}

/// Supprime définitivement le compte (serveur) puis oublie tout sur ce téléphone.
/// Lève [BackendFailure] si le serveur n'a pas pu le faire : rien n'est alors effacé et le compte reste intact.
Future<void> deleteAccountAndData() async {
  try {
    await nearby.setEnabled(false);
  } catch (_) {}
  await backend.deleteAccount();
  await _forgetLocalData();
}

Future<void> _forgetLocalData() async {
  appState.reset();
  await planService.clear();
  await meetingLog.clear();
  groupWalks.clear();
  chats.clear();
  await alerts.clear();
}
