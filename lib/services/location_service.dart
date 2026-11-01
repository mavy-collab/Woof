import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

typedef GeoPoint = ({double lat, double lng});

/// Point de départ utilisé quand la position réelle n'est pas disponible (Odéon, Paris).
const GeoPoint defaultStart = (lat: 48.8506, lng: 2.3387);

/// Position GPS de l'utilisateur. [point] vaut [defaultStart] tant que [real] est faux.
class UserLocation extends ChangeNotifier {
  GeoPoint point = defaultStart;
  bool real = false;

  /// Direction de marche en degrés (0 = nord) : dernier cap fiable du GPS, connu seulement
  /// quand l'utilisateur s'est déplacé. `null` tant qu'il n'a pas marché.
  double? heading;

  /// Nom lisible de l'endroit où se trouve l'utilisateur (« Colobane, Dakar »), quand il est connu.
  String? localityLabel;

  void setLocality(String? label) {
    if (label == localityLabel) return;
    localityLabel = label;
    notifyListeners();
  }

  /// Précision de la dernière mesure GPS, en mètres (plus c'est petit, mieux c'est). `null` si inconnue.
  double? accuracy;

  DateTime? _lastMove;

  /// L'utilisateur est-il en train de marcher ? Vrai pendant quelques secondes après chaque
  /// mouvement détecté (le GPS n'envoie rien quand on ne bouge pas).
  bool get isMoving => _lastMove != null && DateTime.now().difference(_lastMove!) < const Duration(seconds: 5);

  /// Raison lisible si la position n'a pas pu être lue.
  String? problem;

  /// Une lecture de la position est en cours.
  bool locating = false;

  /// La localisation est coupée sur le téléphone, ou refusée pour de bon : seul un tour dans les réglages
  /// du téléphone peut la rendre (le bouton de l'appli y emmène).
  bool needsSettings = false;

  /// Ouvre les réglages utiles : ceux de la localisation si elle est coupée, ceux de l'appli si elle est bloquée.
  Future<void> openSettings() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        await Geolocator.openLocationSettings();
      } else {
        await Geolocator.openAppSettings();
      }
    } catch (_) {}
  }

  StreamSubscription<Position>? _sub;

  void _set(Position p) {
    point = (lat: p.latitude, lng: p.longitude);
    accuracy = p.accuracy;
    real = true;
    problem = null;
    // Le cap du GPS n'a de sens qu'en mouvement (à l'arrêt il est aléatoire).
    if (p.speed > 0.8 && p.heading >= 0) heading = p.heading;
    if (p.speed > 0.5) _lastMove = DateTime.now();
    notifyListeners();
  }

  /// Demande l'autorisation au besoin, puis lit la position actuelle.
  Future<void> refresh() => _inflight ??= _refresh().whenComplete(() => _inflight = null);

  Future<void>? _inflight; // une seule lecture à la fois : les appels simultanés attendent la même

  Future<void> _refresh() async {
    locating = true;
    needsSettings = false;
    notifyListeners();
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        return _fail('La localisation est désactivée sur ce téléphone.', settings: true);
      }
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied) return _fail('Localisation refusée.', refused: true);
      if (perm == LocationPermission.deniedForever) {
        return _fail('Localisation bloquée : autorisez-la dans les réglages du téléphone.', settings: true);
      }
      _set(await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, timeLimit: Duration(seconds: 15))));
    } catch (_) {
      _fail('Position introuvable pour le moment.');
    } finally {
      locating = false;
      notifyListeners();
    }
  }

  void _fail(String message, {bool settings = false, bool refused = false}) {
    problem = message;
    needsSettings = settings;
    if (settings || refused) real = false; // localisation coupée ou retirée : l'ancienne position ne doit plus servir
    notifyListeners();
  }

  int _trackers = 0;

  /// Suit la position en continu. Plusieurs parties peuvent la demander en même temps (la balade, le mode
  /// rencontre) : le suivi ne s'arrête que quand la dernière a appelé [stopTracking].
  void startTracking() {
    _trackers++;
    if (_sub != null) return;
    try {
      _sub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high, distanceFilter: 2),
      ).listen(_set, onError: (_) {});
    } catch (_) {
      // Sans autorisation ou sans service de localisation : on garde la dernière position connue.
    }
  }

  void stopTracking() {
    if (_trackers > 0) _trackers--;
    if (_trackers > 0) return;
    _sub?.cancel();
    _sub = null;
  }
}

final UserLocation userLocation = UserLocation();
