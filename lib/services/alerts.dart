import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'chat_service.dart';
import 'meeting_log.dart';

/// Le nombre de notifications à montrer dans la bulle rouge : messages non lus + os reçus que l'on n'a pas encore
/// vus dans « Mes rencontres ». Rien n'est envoyé nulle part : c'est un calcul sur ce que le téléphone sait déjà.
class Alerts extends ChangeNotifier {
  static const _key = 'alerts_seen_v1';

  /// Horloge (remplaçable dans les tests).
  @visibleForTesting
  DateTime Function() now = DateTime.now;

  /// Les os reçus avant cet instant sont considérés comme vus.
  DateTime? _seen;

  Alerts() {
    chats.addListener(notifyListeners);
    meetingLog.addListener(notifyListeners);
  }

  int get unreadMessages => chats.unread;

  int get newBones {
    final seen = _seen;
    if (seen == null) return 0;
    return meetingLog.entries.where((e) => e.kind == 'bone_received' && e.at.isAfter(seen)).length;
  }

  int get total => unreadMessages + newBones;

  /// À appeler au démarrage. Au tout premier lancement, l'historique existant n'est pas compté comme « nouveau ».
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      _seen = raw == null ? null : DateTime.tryParse(raw);
      if (_seen == null) await _markSeen();
    } catch (_) {
      _seen ??= now();
    }
    notifyListeners();
  }

  /// L'utilisateur a ouvert « Mes rencontres » : les os reçus jusqu'ici sont vus.
  Future<void> markBonesSeen() => _markSeen();

  Future<void> _markSeen() async {
    _seen = now();
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, _seen!.toIso8601String());
    } catch (_) {}
  }

  /// Déconnexion : le compte suivant ne doit pas hériter d'un historique « non vu ».
  Future<void> clear() => _markSeen();
}

final alerts = Alerts();
