import 'package:shared_preferences/shared_preferences.dart';
import 'backend.dart';

/// Le chien fait partie de l'identité de l'utilisateur (voisins, balades, carnet) : on ne le change pas à la légère.
/// Après un changement, il faut attendre ce délai pour en refaire un. Le tout premier choix, à l'inscription, est libre.
const dogChangeCooldown = Duration(days: 7);

/// Une clé par compte : un autre compte sur le même téléphone n'hérite pas du délai.
String _key() => 'dog_changed_at_v1_${backend.currentUser?.id ?? 'local'}';

/// Combien de temps encore avant de pouvoir changer de chien ; `null` si on peut le faire maintenant.
Future<Duration?> dogChangeWait(DateTime now) async {
  try {
    final ms = (await SharedPreferences.getInstance()).getInt(_key());
    if (ms == null) return null;
    final left = DateTime.fromMillisecondsSinceEpoch(ms).add(dogChangeCooldown).difference(now);
    return left > Duration.zero ? left : null;
  } catch (_) {
    return null;
  }
}

/// À appeler quand l'utilisateur vient de changer de chien.
Future<void> markDogChanged(DateTime now) async {
  try {
    await (await SharedPreferences.getInstance()).setInt(_key(), now.millisecondsSinceEpoch);
  } catch (_) {}
}

/// « 3 jours », « 1 jour », « 5 heures » : pour le message d'attente.
String dogChangeWaitText(Duration d) {
  if (d.inHours >= 24) {
    final days = (d.inHours / 24).ceil();
    return '$days jour${days > 1 ? 's' : ''}';
  }
  final h = d.inHours < 1 ? 1 : d.inHours;
  return '$h heure${h > 1 ? 's' : ''}';
}
