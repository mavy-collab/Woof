import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../state.dart';
import 'backend.dart';
import 'location_service.dart';
import 'meeting_log.dart';
import 'plan_service.dart';

/// Phrases rigolotes quand deux chiens se croisent. `{moi}` = mon chien, `{autre}` = le chien croisé.
const meetingLines = [
  '{autre} a flairé {moi} de loin : un copain est tout près !',
  'Wouf ! {autre} est dans le coin, à moins de {rayon} m.',
  '{moi} dresse l’oreille : {autre} approche !',
  '{autre} remue la queue à moins de {rayon} m de {moi}.',
  'Les truffes de {moi} et de {autre} se cherchent… ils ne sont pas loin !',
  '{moi} a croisé l’odeur de {autre}. Rendez-vous au prochain coin de rue ?',
];

/// Remplit une phrase avec les deux noms. [pick] choisit la phrase (tiré au hasard dans l'appli).
String meetingMessage({required String mine, required String other, required int pick, int radius = 50}) =>
    meetingLines[pick.abs() % meetingLines.length]
        .replaceAll('{moi}', mine)
        .replaceAll('{autre}', other)
        .replaceAll('{rayon}', '$radius');

/// « Mode rencontre » : prévient quand l'utilisateur croise un autre utilisateur à moins de 50 m.
///
/// - Facultatif : désactivé tant que l'utilisateur ne l'a pas accepté (consentement demandé).
/// - L'appli annonce sa position au serveur toutes les [interval] secondes, SEULEMENT pendant qu'elle est
///   ouverte à l'écran. Elle la retire dès qu'elle passe en arrière-plan ou que le mode est coupé.
/// - Ni la position ni l'identité de l'autre personne ne sont jamais transmises : seulement le prénom et la couleur du chien.
/// - Un même chien ne prévient qu'une fois par [cooldown].
class NearbyService extends ChangeNotifier {
  static const interval = Duration(seconds: 12);
  static const cooldown = Duration(minutes: 30);

  /// Au-delà de cette imprécision GPS (en mètres), on n'annonce pas sa position : avec un rayon de 50 m,
  /// une mesure floue prévient à tort ou manque quelqu'un.
  static const maxAccuracy = 40.0;
  static const _enabledKey = 'nearby_enabled_v1';
  static const _consentKey = 'nearby_consent_v2';
  static const _radiusKey = 'nearby_radius_v1';

  /// Rayons proposés. 50 m pour tout le monde ; 25 m et 100 m sont réservés à Woof+ (le serveur le vérifie aussi).
  static const radii = [25, 50, 100];
  static const freeRadius = 50;

  /// Rayon choisi (mémorisé). Les non-abonnés restent à [freeRadius], quel que soit ce réglage.
  int chosenRadius = freeRadius;

  /// Rayon réellement utilisé.
  int get radius => planService.isPlus && radii.contains(chosenRadius) ? chosenRadius : freeRadius;

  bool enabled = false;

  /// Ce qui s'est passé à la dernière vérification, pour l'écran : heure, chiens trouvés, et le problème éventuel.
  DateTime? lastCheck;
  int lastFound = 0;
  String? problem;

  void _note(String? message) {
    if (message == problem) return;
    problem = message;
    notifyListeners();
  }
  Timer? _timer;
  AppLifecycleListener? _life;
  bool _busy = false;
  final _seen = <String, DateTime>{};
  final _events = StreamController<NearbyDog>.broadcast();
  final _bones = StreamController<NearbyDog>.broadcast();

  /// Horloge (remplaçable dans les tests).
  @visibleForTesting
  DateTime Function() now = DateTime.now;

  /// Chaque fois qu'un nouveau chien est croisé.
  Stream<NearbyDog> get meetings => _events.stream;

  /// Chaque fois qu'un chien croisé vous envoie un os.
  Stream<NearbyDog> get bones => _bones.stream;

  /// Envoie un os à [other] (croisé à l'instant), avec un petit message facultatif [note] qui ouvre la discussion.
  /// `false` : il est parti ou a déjà reçu un os de vous.
  Future<bool> sendBone(NearbyDog other, {String note = ''}) async {
    try {
      final sent = await backend.sendBone(other.ref, note: note);
      if (sent) {
        unawaited(meetingLog.record(
            dog: other.name, companion: other.companion, place: userLocation.localityLabel ?? '', at: now(), kind: 'bone_sent'));
      }
      return sent;
    } on BackendFailure {
      return false;
    }
  }

  /// À appeler au démarrage de l'appli : relit le réglage et relance si le mode était activé.
  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      enabled = prefs.getBool(_enabledKey) ?? false;
      chosenRadius = prefs.getInt(_radiusKey) ?? freeRadius;
    } catch (_) {
      enabled = false;
    }
    if (enabled) _start();
    notifyListeners();
  }

  Future<bool> hasConsent() async {
    try {
      return (await SharedPreferences.getInstance()).getBool(_consentKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> giveConsent() async {
    try {
      await (await SharedPreferences.getInstance()).setBool(_consentKey, true);
    } catch (_) {}
  }

  Future<void> setRadius(int meters) async {
    if (!radii.contains(meters) || meters == chosenRadius) return;
    chosenRadius = meters;
    try {
      await (await SharedPreferences.getInstance()).setInt(_radiusKey, meters);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setEnabled(bool value) async {
    if (value == enabled) return;
    enabled = value;
    if (!value) {
      lastCheck = null;
      lastFound = 0;
      problem = null;
    }
    try {
      await (await SharedPreferences.getInstance()).setBool(_enabledKey, value);
    } catch (_) {}
    if (value) {
      _start();
    } else {
      await _stop();
    }
    notifyListeners();
  }

  void _start() {
    if (_timer != null) return;
    userLocation.startTracking();
    _timer = Timer.periodic(interval, (_) => tick());
    // Quand l'appli passe en arrière-plan : on retire sa position du serveur et on arrête de la suivre.
    _life ??= AppLifecycleListener(
      onInactive: _suspend,
      onResume: () {
        if (enabled) _start();
      },
    );
    tick();
  }

  void _suspend() {
    if (_timer == null) return;
    _timer?.cancel();
    _timer = null;
    userLocation.stopTracking();
    backend.stopPresence().catchError((Object _) {});
  }

  Future<void> _stop() async {
    _suspend();
    _life?.dispose();
    _life = null;
    try {
      await backend.stopPresence();
    } catch (_) {}
  }

  /// Oublie les chiens déjà annoncés (tests).
  @visibleForTesting
  void reset() {
    _seen.clear();
    _busy = false;
  }

  /// Une annonce de position, et les éventuelles rencontres qui en résultent.
  @visibleForTesting
  Future<void> tick() async {
    if (!enabled || _busy || backend.currentUser == null) return;
    if (!userLocation.real) {
      _note('Position introuvable : activez la localisation du téléphone.');
      return;
    }
    final accuracy = userLocation.accuracy ?? 0;
    if (accuracy > maxAccuracy) {
      _note('Position trop imprécise (±${accuracy.round()} m). Attendez un meilleur signal GPS.');
      return;
    }
    _busy = true;
    try {
      final dog = appState.dog;
      final near = await backend.pingNearby(
        lat: userLocation.point.lat,
        lng: userLocation.point.lng,
        dog: myName,
        companion: dog.name,
        radius: radius,
      );
      final t = now();
      lastCheck = t;
      lastFound = near.length;
      problem = null;
      notifyListeners();
      _seen.removeWhere((_, at) => t.difference(at) > cooldown);
      for (final d in near) {
        if (_seen.containsKey(d.ref)) continue; // déjà prévenu récemment pour ce chien
        _seen[d.ref] = t;
        unawaited(meetingLog.record(dog: d.name, companion: d.companion, place: userLocation.localityLabel ?? '', at: t));
        _events.add(d);
      }
      // Les os reçus depuis le dernier battement.
      try {
        for (final b in await backend.takeBones()) {
          unawaited(meetingLog.record(
              dog: b.name, companion: b.companion, place: userLocation.localityLabel ?? '', at: now(), kind: 'bone_received'));
          _bones.add(b);
        }
      } on BackendFailure {
        // Pas grave : on les reprendra au prochain battement.
      }
    } on BackendFailure catch (e) {
      // Réseau coupé ou serveur indisponible : on réessaiera au prochain battement, en le disant à l'écran.
      _note(e.message);
    } finally {
      _busy = false;
    }
  }

  /// Le nom montré aux autres : votre prénom (à défaut, le nom de votre chien). 30 caractères au plus.
  String get myName {
    final n = appState.userName.trim();
    final s = n.isEmpty ? appState.dog.name : n;
    return s.length > 30 ? s.substring(0, 30) : s;
  }

  /// Phrase rigolote à afficher pour [other], avec mon chien du moment.
  String messageFor(NearbyDog other) =>
      meetingMessage(mine: myName, other: other.name, pick: math.Random().nextInt(1000), radius: radius);
}

final NearbyService nearby = NearbyService();
