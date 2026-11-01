import '../config.dart';
import '../state.dart';
import 'demo_backend.dart';
import 'directions_service.dart';
import 'supabase_backend.dart';

/// Utilisateur connecté.
class AppUser {
  final String id, email;
  const AppUser(this.id, this.email);
}

/// Un autre chien croisé à moins de 50 m. On ne connaît ni son maître ni sa position : seulement son nom,
/// sa couleur (le compagnon choisi) et un identifiant jetable (valable un jour) pour ne pas prévenir en boucle.
/// Une ligne du carnet de rencontres gardé sur le compte (voir supabase/carnet.sql).
/// [kind] : `meeting` (chien croisé), `bone_sent` (os envoyé) ou `bone_received` (os reçu).
class JournalRow {
  final String kind, name, companion, place;
  final DateTime at;
  const JournalRow({required this.kind, required this.name, required this.companion, required this.place, required this.at});
}

class NearbyDog {
  final String ref, name, companion;
  const NearbyDog(this.ref, this.name, this.companion);
}

/// Une discussion avec une personne à qui l'on a envoyé un os, ou dont on en a reçu un. Voir supabase/messages.sql.
/// [unavailable] : l'autre personne a coupé la conversation (on ne peut plus lui écrire).
class Conversation {
  final String id, name, companion;
  final String? lastBody;
  final DateTime lastAt;
  final int unread;
  final bool unavailable;
  const Conversation({
    required this.id,
    required this.name,
    required this.companion,
    required this.lastAt,
    this.lastBody,
    this.unread = 0,
    this.unavailable = false,
  });
}

/// Un message d'une discussion. [mine] : c'est moi qui l'ai écrit.
class ChatMessage {
  final int id;
  final bool mine;
  final String body;
  final DateTime at;
  const ChatMessage({required this.id, required this.mine, required this.body, required this.at});
}

/// Longueur maximale d'un message de discussion (la même que sur le serveur).
const chatMaxLength = 500;

/// Une balade en groupe proposée près de chez vous. Voir supabase/balades.sql.
///
/// Le serveur masque ce que les non-participants n'ont pas à connaître : une balade complète n'est plus qu'une
/// « balade bouclée » ([closed]) ; avant d'avoir rejoint, le lieu exact est inconnu ([place], [lat], [lng] vides)
/// et la distance est arrondie.
class GroupWalk {
  final String id, title, pace, organizerName, organizerCompanion;
  final String? place;
  final double? lat, lng;
  final DateTime? startsAt;
  final int maxPeople, joined;
  final int? distanceM;

  /// J'y participe, et c'est moi qui l'organise.
  final bool mine, isOrganizer;
  const GroupWalk({
    required this.id,
    required this.title,
    required this.pace,
    required this.organizerName,
    required this.organizerCompanion,
    required this.maxPeople,
    required this.joined,
    required this.mine,
    required this.isOrganizer,
    this.place,
    this.lat,
    this.lng,
    this.startsAt,
    this.distanceM,
  });

  /// Complète et je n'y participe pas : on n'en voit rien d'autre.
  bool get closed => startsAt == null;

  /// Le lieu exact est connu (je participe).
  bool get placeKnown => place != null && lat != null && lng != null;

  bool get full => joined >= maxPeople;
  int get placesLeft => (maxPeople - joined).clamp(0, maxPeople);
}

/// Un participant à une balade (visible seulement par les participants).
class WalkMember {
  final String name, companion;
  final bool isOrganizer;
  const WalkMember(this.name, this.companion, this.isOrganizer);
}

/// L'offre de l'utilisateur (gratuite ou Woof+) et sa consommation de vidéo ce mois-ci.
class PlanInfo {
  final bool plus;
  final DateTime? plusUntil;
  final int videoSecondsUsed; // secondes de vidéo déjà sauvegardées en ligne ce mois-ci
  const PlanInfo({this.plus = false, this.plusUntil, this.videoSecondsUsed = 0});
}

/// Erreur lisible par l'utilisateur (message déjà en français).
class BackendFailure implements Exception {
  final String message;
  const BackendFailure(this.message);
  @override
  String toString() => message;
}

/// Tout ce que l'application demande à la base de données et au compte utilisateur.
abstract class Backend {
  Future<void> init();
  AppUser? get currentUser;

  /// Crée le compte. Renvoie `true` si un code de vérification a été envoyé par e-mail.
  Future<bool> signUp({required String email, required String password, required String firstName});
  Future<void> verifySignupCode({required String email, required String code});
  Future<void> resendSignupCode(String email);
  Future<void> signIn({required String email, required String password});
  Future<void> sendPasswordReset(String email);

  /// Émet un événement quand l'utilisateur revient par le lien « mot de passe oublié ».
  Stream<void> get passwordRecovery;

  /// Enregistre le nouveau mot de passe (après le retour par le lien de réinitialisation).
  Future<void> setNewPassword(String password);
  Future<void> signOut();

  /// Supprime définitivement le compte et toutes ses données côté serveur. Voir supabase/suppression.sql.
  Future<void> deleteAccount();

  /// Annonce ma position (mode rencontre) et renvoie les chiens à moins de 50 m. Voir supabase/proximite.sql.
  Future<List<NearbyDog>> pingNearby({required double lat, required double lng, required String dog, required String companion, int radius = 50});

  /// Envoie un os au chien croisé désigné par [ref]. `false` : il n’est plus à portée ou en a déjà reçu un de vous
  /// récemment. [note] : un petit message facultatif, qui ouvre la discussion. Voir supabase/os.sql et messages.sql.
  Future<bool> sendBone(String ref, {String note = ''});

  /// Os reçus depuis le dernier appel (nom et race du chien qui les envoie ; `ref` est vide).
  Future<List<NearbyDog>> takeBones();

  // --- Discussions (supabase/messages.sql) : elles ne s'ouvrent que par un os ---

  /// Mes discussions, la plus récente d'abord (sans celles que j'ai bloquées).
  Future<List<Conversation>> conversations();

  /// Les derniers messages d'une discussion, du plus ancien au plus récent. Les marque comme lus.
  Future<List<ChatMessage>> messages(String conversationId);

  /// Écrit dans une discussion. Lève [BackendFailure] avec une explication si c'est refusé (trop de messages
  /// sans réponse, discussion coupée…).
  Future<void> sendMessage(String conversationId, String body);

  /// Coupe la discussion pour de bon, des deux côtés ; elle disparaît de ma liste.
  Future<void> blockConversation(String conversationId);

  /// Signale la personne (la discussion est conservée pour examen) et la bloque.
  Future<void> reportConversation(String conversationId, String reason);

  // --- Balades du quartier (supabase/balades.sql) ---

  /// Propose une balade en groupe ; renvoie son identifiant.
  Future<String> createWalk({
    required String title,
    required String place,
    required double lat,
    required double lng,
    required DateTime startsAt,
    required int maxPeople,
    required String pace,
  });

  /// Les balades à moins de [km] kilomètres de la position donnée (qui n'est pas enregistrée).
  Future<List<GroupWalk>> nearbyWalks({required double lat, required double lng, required int km});

  /// `false` : complète, annulée, passée ou introuvable.
  Future<bool> joinWalk(String id);
  Future<void> leaveWalk(String id);
  Future<void> cancelWalk(String id);
  Future<List<WalkMember>> walkMembers(String id);
  Future<void> reportWalk(String id, String reason);
  Future<void> blockOrganizer(String id);

  /// Retire ma position du serveur (mode rencontre coupé, appli en arrière-plan).
  Future<void> stopPresence();

  /// Carnet de rencontres du compte : ajoute une ligne (renvoyer la même ne la double pas) et relit les plus récentes.
  /// Il n'existe volontairement aucune modification ni suppression.
  Future<void> logInteraction(JournalRow row);
  Future<List<JournalRow>> loadJournal();

  /// Offre actuelle de l'utilisateur et consommation de vidéo du mois. Voir supabase/woof_plus.sql.
  Future<PlanInfo> loadPlan();

  Future<Profile?> loadProfile();
  Future<void> saveProfile(Profile profile);
  Future<void> addFavorite(Place place);
  Future<void> saveTrip(Place place, {required int minutes, required int meters});
}

/// Supabase si les clés sont configurées, sinon mode démo.
/// (non final : les tests peuvent le remplacer)
Backend backend = Config.hasBackend ? SupabaseBackend() : DemoBackend();
