import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:shared_preferences/shared_preferences.dart';
import 'backend.dart';
import 'location_service.dart';

/// Allures proposées : identifiant envoyé au serveur → libellé.
const walkPaces = {
  'tranquille': 'Tranquille',
  'normale': 'Normale',
  'soutenue': 'Soutenue',
};

const _weekdays = ['lun.', 'mar.', 'mer.', 'jeu.', 'ven.', 'sam.', 'dim.'];

String _two(int n) => n.toString().padLeft(2, '0');

/// « 18 h 30 », « 7 h ».
String walkClock(DateTime d) {
  final l = d.toLocal();
  return l.minute == 0 ? '${l.hour} h' : '${l.hour} h ${_two(l.minute)}';
}

/// « Aujourd'hui à 18 h 30 », « Demain à 7 h », « sam. 12/04 à 7 h ».
String walkWhen(DateTime at, DateTime now) {
  final l = at.toLocal();
  final days = DateTime(l.year, l.month, l.day).difference(DateTime(now.year, now.month, now.day)).inDays;
  final day = days == 0
      ? 'Aujourd’hui'
      : days == 1
          ? 'Demain'
          : '${_weekdays[l.weekday - 1]} ${_two(l.day)}/${_two(l.month)}';
  return '$day à ${walkClock(l)}';
}

/// « à 350 m », « à 2,4 km ».
String walkDistance(int meters) {
  if (meters < 1000) return 'à ${(meters / 10).round() * 10} m';
  return 'à ${(meters / 1000).toStringAsFixed(1).replaceAll('.', ',')} km';
}

/// Les balades en groupe près de l'utilisateur. La position sert à interroger le serveur : elle n'y est pas gardée.
class GroupWalks extends ChangeNotifier {
  static const _radiusKey = 'walk_radius_km_v1';

  /// Rayons proposés, en kilomètres.
  static const radii = [1, 2, 5, 10];

  int radiusKm = 5;
  List<GroupWalk> walks = const [];
  bool loading = false;

  /// Message à afficher à la place de la liste (position absente, réseau coupé…).
  String? error;
  int _request = 0;

  static const _alertsKey = 'walk_alerts_v1';
  static const _seenKey = 'walk_seen_v1';
  static const pollEvery = Duration(seconds: 45);
  static const _maxSeen = 120;

  /// Prévenir (appli ouverte) quand une nouvelle balade est proposée dans le rayon choisi.
  bool alerts = true;

  final _seen = <String>{};
  final _fresh = StreamController<List<GroupWalk>>.broadcast();
  Timer? _timer;
  AppLifecycleListener? _life;
  bool _polling = false;

  /// Les nouvelles balades près de moi, à annoncer par une bannière.
  Stream<List<GroupWalk>> get fresh => _fresh.stream;

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getInt(_radiusKey);
      if (saved != null && radii.contains(saved)) radiusKm = saved;
      alerts = prefs.getBool(_alertsKey) ?? true;
      _seen
        ..clear()
        ..addAll(prefs.getStringList(_seenKey) ?? const []);
    } catch (_) {}
    notifyListeners();
  }

  Future<void> setAlerts(bool value) async {
    if (value == alerts) return;
    alerts = value;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setBool(_alertsKey, value);
    } catch (_) {}
  }

  /// À appeler au démarrage : surveille les nouvelles balades tant que l'appli est à l'écran.
  /// Comme pour le mode rencontre, rien ne tourne quand l'appli est en arrière-plan.
  void startWatching() {
    _life ??= AppLifecycleListener(onResume: _begin, onInactive: _end);
    _begin();
  }

  void _begin() {
    if (_timer != null) return;
    _timer = Timer.periodic(pollEvery, (_) => poll());
    Timer(const Duration(seconds: 5), poll);
  }

  void _end() {
    _timer?.cancel();
    _timer = null;
  }

  /// Une vérification : annonce les balades qu'on n'a pas encore vues (hors les miennes et les bouclées).
  Future<void> poll() async {
    if (!alerts || _polling || backend.currentUser == null || !userLocation.real) return;
    _polling = true;
    try {
      final r = await backend.nearbyWalks(lat: userLocation.point.lat, lng: userLocation.point.lng, km: radiusKm);
      walks = r;
      error = null;
      final news = [for (final w in r) if (!w.mine && !w.closed && !_seen.contains(w.id)) w];
      if (r.isNotEmpty) {
        _seen.addAll(r.map((w) => w.id));
        while (_seen.length > _maxSeen) {
          _seen.remove(_seen.first);
        }
        try {
          await (await SharedPreferences.getInstance()).setStringList(_seenKey, _seen.toList());
        } catch (_) {}
      }
      notifyListeners();
      if (news.isNotEmpty) _fresh.add(news);
    } on BackendFailure {
      // Réseau coupé : on réessaiera au prochain passage.
    } finally {
      _polling = false;
    }
  }

  Future<void> setRadius(int km) async {
    if (!radii.contains(km) || km == radiusKm) return;
    radiusKm = km;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setInt(_radiusKey, km);
    } catch (_) {}
    await refresh();
  }

  /// Recharge la liste autour de la position actuelle.
  Future<void> refresh() async {
    if (backend.currentUser == null) {
      walks = const [];
      error = 'Les balades du quartier demandent un compte.';
      notifyListeners();
      return;
    }
    if (!userLocation.real) {
      walks = const [];
      error = 'Activez la localisation pour voir les balades près de vous.';
      notifyListeners();
      return;
    }
    final id = ++_request; // ignore les réponses arrivées dans le désordre
    loading = true;
    notifyListeners();
    try {
      final r = await backend.nearbyWalks(lat: userLocation.point.lat, lng: userLocation.point.lng, km: radiusKm);
      if (id != _request) return;
      walks = r;
      error = null;
    } on BackendFailure catch (e) {
      if (id != _request) return;
      error = e.message;
    } finally {
      if (id == _request) {
        loading = false;
        notifyListeners();
      }
    }
  }

  /// Actions : elles rechargent la liste, et laissent passer l'erreur à l'écran qui les a lancées.
  Future<void> create({
    required String title,
    required String place,
    required double lat,
    required double lng,
    required DateTime startsAt,
    required int maxPeople,
    required String pace,
  }) async {
    await backend.createWalk(
        title: title, place: place, lat: lat, lng: lng, startsAt: startsAt, maxPeople: maxPeople, pace: pace);
    await refresh();
  }

  Future<bool> join(GroupWalk w) async {
    final ok = await backend.joinWalk(w.id);
    await refresh();
    return ok;
  }

  Future<void> leave(GroupWalk w) async {
    await backend.leaveWalk(w.id);
    await refresh();
  }

  Future<void> cancel(GroupWalk w) async {
    await backend.cancelWalk(w.id);
    await refresh();
  }

  Future<void> report(GroupWalk w, String reason) async {
    await backend.reportWalk(w.id, reason);
    await refresh();
  }

  Future<void> blockOrganizer(GroupWalk w) async {
    await backend.blockOrganizer(w.id);
    await refresh();
  }

  /// Oublie la liste (déconnexion, tests).
  void clear() {
    _seen.clear();
    SharedPreferences.getInstance().then((p) => p.remove(_seenKey)).catchError((Object _) => false);
    walks = const [];
    error = null;
    loading = false;
    radiusKm = 5;
    _request++;
    notifyListeners();
  }
}

final GroupWalks groupWalks = GroupWalks();
