import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config.dart';
import '../state.dart';
import 'backend.dart';

/// Erreur lisible liée à l'abonnement.
class PlanFailure implements Exception {
  final String message;
  const PlanFailure(this.message);
  @override
  String toString() => message;
}

/// Ce que l'utilisateur a le droit de faire : offre gratuite ou Woof+.
///
/// Les limites sont appliquées par le SERVEUR (voir supabase/woof_plus.sql) ; ce service sert à les annoncer à
/// l'utilisateur avant qu'il les atteigne, et à ouvrir l'écran Woof+ au bon moment.
class PlanService extends ChangeNotifier {
  /// Vidéo gratuite par mois, en secondes (10 minutes). À garder identique dans woof_plus.sql.
  static const freeVideoSeconds = 600;

  /// Le paiement n'est pas encore branché : il faut un compte développeur Google Play et un produit d'abonnement.
  static const billingReady = false;

  bool _plus = false;
  bool _loaded = false;
  int _videoUsed = 0;

  /// `true` quand l'offre a été lue (serveur ou test). Tant qu'elle est inconnue, on ne retire rien à l'utilisateur
  /// (par exemple l'icône Woof+), pour ne pas faire de faux retour à l'offre gratuite hors connexion.
  bool get loaded => _loaded;
  DateTime? plusUntil;

  bool get isPlus => Config.plusPreview || _plus;

  /// Secondes de vidéo déjà sauvegardées en ligne ce mois-ci.
  int get videoSecondsUsed => _videoUsed;

  /// Secondes de vidéo qu'il reste à filmer ce mois-ci. [pendingLocalSeconds] : vidéo déjà filmée mais pas encore
  /// envoyée en ligne (elle compte aussi). Sans limite avec Woof+.
  int videoSecondsLeft({int pendingLocalSeconds = 0}) =>
      isPlus ? 1 << 30 : (freeVideoSeconds - _videoUsed - pendingLocalSeconds).clamp(0, freeVideoSeconds);

  static const _plusKey = 'plan_plus_v1';
  static const _untilKey = 'plan_plus_until_v1';

  /// Relit la dernière offre connue sur ce téléphone, pour que « Woof+ » s'affiche dès l'ouverture, sans attendre
  /// le serveur. Elle ne donne aucun droit : les limites sont appliquées par le serveur, et la vraie offre
  /// la remplace dès qu'elle est lue. À appeler après la restauration de la session.
  Future<void> init() async {
    try {
      if (backend.currentUser == null) return;
      final prefs = await SharedPreferences.getInstance();
      final until = prefs.getInt(_untilKey) ?? 0;
      final stillValid = until == 0 || DateTime.fromMillisecondsSinceEpoch(until).isAfter(DateTime.now());
      _plus = (prefs.getBool(_plusKey) ?? false) && stillValid;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> _remember() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_plusKey, _plus);
      await prefs.setInt(_untilKey, plusUntil?.millisecondsSinceEpoch ?? 0);
    } catch (_) {}
  }

  /// Oublie l'offre (déconnexion).
  Future<void> clear() async {
    _apply(const PlanInfo());
  }

  /// Relit l'offre sur le serveur. Sans compte ou hors connexion, on garde l'offre gratuite.
  Future<void> refresh() async {
    if (backend.currentUser == null) {
      _apply(const PlanInfo());
      return;
    }
    try {
      _apply(await backend.loadPlan());
    } on BackendFailure {
      // Hors connexion : on garde ce qu'on savait.
    }
  }

  void _apply(PlanInfo info) {
    _plus = info.plus;
    _loaded = true;
    plusUntil = info.plusUntil;
    _videoUsed = info.videoSecondsUsed;
    _remember();
    // Un abonnement terminé : si le compagnon choisi est réservé aux abonnés, on revient à Milo.
    if (!isPlus && appState.dog.premium) appState.select(0);
    notifyListeners();
  }

  /// Lance l'achat de Woof+. Le paiement n'est pas encore branché.
  Future<void> purchase() async {
    if (!billingReady) {
      throw const PlanFailure('Le paiement n’est pas encore ouvert. Woof+ arrive bientôt !');
    }
  }

  /// Fixe l'état à la main (tests).
  @visibleForTesting
  void setForTest({bool plus = false, int videoUsed = 0}) {
    _plus = plus;
    _loaded = true;
    _videoUsed = videoUsed;
    notifyListeners();
  }
}

final PlanService planService = PlanService();
