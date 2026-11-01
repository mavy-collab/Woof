import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'directions_service.dart';
import 'location_service.dart';
import 'motion_service.dart';
import 'route_math.dart';

/// Suivi d'une balade. Deux modes :
/// - simulé (démo) : avancée, feu rouge et arrivée sont joués par un minuteur ;
/// - [live] : tout vient de la vraie position GPS sur le tracé réel (pas de feu rouge :
///   la détection des feux par IA n'est pas encore branchée, voir [VisionService]).
class TripSim extends ChangeNotifier {
  final Place place;

  /// Mode GPS réel : exige un tracé ([Place.route]) et une position réelle.
  final bool live;

  /// Le guidage simulé démarre après 550 m déjà parcourus, comme sur la maquette.
  double progress;
  bool paused = false, redLight = false, arrived = false, _redDone = false;
  int _redTicks = 0;
  Timer? _timer;

  /// Mode live : écart (degrés, + = droite) entre la direction de marche et le chemin à suivre.
  double relAngle = 0;

  /// Mode live : distance restante en mètres et écart par rapport au tracé.
  double _metersLeftLive = 0, offRoute = 0;

  static const _tick = Duration(milliseconds: 250);
  static const _step = 0.0062; // ~22 s pour finir le trajet
  static const _redAt = 0.72;

  /// À moins de cette distance de la destination, on est arrivé.
  static const arrivalRadius = 20.0;

  /// Distance à laquelle le chien marche devant l'utilisateur.
  static const dogLead = 10.0;

  bool _liveMoving = false;
  Timer? _pulse;

  /// L'utilisateur marche-t-il ? Le chien ne marche que dans ce cas. En démo : tant que la balade avance.
  bool get moving => live ? _liveMoving : (!paused && !redLight && !arrived);

  TripSim(this.place, {this.live = false}) : progress = live ? 0 : 550 / place.meters {
    if (live && place.route != null) {
      userLocation.addListener(_onGps);
      // Le GPS n'envoie rien à l'arrêt, et les pas se comptent en continu : on vérifie 2 à 3 fois par seconde.
      _pulse = Timer.periodic(const Duration(milliseconds: 400), (_) => _refreshMoving());
      _onGps();
    } else {
      _timer = Timer.periodic(_tick, (_) => _onTick());
    }
  }

  /// Faut-il suivre le GPS pour ce lieu ? Oui si le tracé et la position sont réels.
  static bool canGoLive(Place place) => userLocation.real && (place.route?.points.length ?? 0) >= 2;

  int get totalMeters => live ? place.route!.meters : place.meters;
  int get doneMeters => live ? (totalMeters - metersLeft).clamp(0, totalMeters) : (totalMeters * progress).round();
  int get metersLeft => live ? _metersLeftLive.round() : totalMeters - doneMeters;
  int get minutesLeft => (metersLeft / 72).round().clamp(arrived ? 0 : 1, 99);

  /// -1 = à gauche, 0 = tout droit, 1 = à droite.
  int get turnDir => live ? (relAngle > 25 ? 1 : (relAngle < -25 ? -1 : 0)) : (_redDone ? 0 : 1);
  bool get turnRight => turnDir == 1;

  String get distanceLabel => live ? 'Encore $metersLeft m' : (_redDone ? 'Dans 120 m' : 'Dans 80 m');
  String get turnLabel => live
      ? switch (turnDir) { 1 => 'Tournez à droite', -1 => 'Tournez à gauche', _ => 'Continuez tout droit' }
      : (_redDone ? 'Continuez tout droit' : 'Tournez à droite');

  /// Position du chien : devant l'utilisateur, sur le tracé.
  GeoPoint? get dogPoint {
    final r = place.route;
    if (!live || r == null) return null;
    final along = projectOnRoute(r.points, userLocation.point).along;
    return pointAtDistance(r.points, along + dogLead);
  }

  void togglePause() {
    paused = !paused;
    notifyListeners();
  }

  void _refreshMoving() {
    // Les pas (accéléromètre) réagissent en moins d'une seconde ; sans capteur, on se rabat sur le GPS.
    final sensed = userMotion.available ? userMotion.walking : userLocation.isMoving;
    final now = sensed && !paused && !arrived;
    if (now != _liveMoving) {
      _liveMoving = now;
      notifyListeners();
    }
  }

  void _onGps() {
    _refreshMoving();
    if (paused || arrived) return;
    final pts = place.route!.points;
    final me = userLocation.point;
    final pos = projectOnRoute(pts, me);
    final total = routeLength(pts);
    offRoute = pos.offRoute;
    _metersLeftLive = (total - pos.along).clamp(0.0, double.infinity);
    progress = total == 0 ? 1 : (pos.along / total).clamp(0.0, 1.0);

    // Direction à suivre : vers le point du tracé où se tient le chien.
    final target = pointAtDistance(pts, pos.along + dogLead);
    final course = userLocation.heading;
    relAngle = course == null ? 0 : angleDiff(bearingDeg(me, target), course);

    if (distanceM(me, pts.last) <= arrivalRadius) arrived = true;
    notifyListeners();
  }

  void _onTick() {
    if (paused || arrived) return;
    if (redLight) {
      if (--_redTicks <= 0) {
        redLight = false;
        _redDone = true;
        HapticFeedback.heavyImpact(); // le téléphone vibre quand le feu passe au vert
      }
    } else {
      progress = (progress + _step).clamp(0.0, 1.0);
      if (!_redDone && progress >= _redAt) {
        redLight = true;
        _redTicks = 20; // 5 s
      }
      if (progress >= 1) arrived = true;
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulse?.cancel();
    userLocation.removeListener(_onGps);
    super.dispose();
  }
}
