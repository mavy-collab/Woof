import 'package:flutter/foundation.dart';
import 'backend.dart';

/// Les discussions (ouvertes par un os) : la liste, et le nombre de messages non lus pour le badge.
/// Rien n'est gardé sur le téléphone : tout vient du serveur, et on l'oublie à la déconnexion.
class ChatService extends ChangeNotifier {
  List<Conversation> list = const [];
  bool loaded = false;

  int get unread => list.fold(0, (n, c) => n + c.unread);

  /// Relit la liste. Sans réseau ou sans compte : on garde ce qu'on avait, sans bruit.
  Future<void> refresh() async {
    if (backend.currentUser == null) return;
    try {
      list = await backend.conversations();
      loaded = true;
      notifyListeners();
    } on BackendFailure {
      // La prochaine fois.
    }
  }

  /// Déconnexion ou suppression du compte.
  void clear() {
    list = const [];
    loaded = false;
    notifyListeners();
  }
}

final chats = ChatService();
