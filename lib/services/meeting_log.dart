import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../state.dart';
import 'backend.dart';

/// Types d'interaction du carnet : un chien croisé, un os envoyé, un os reçu.
const journalKinds = ['meeting', 'bone_sent', 'bone_received'];

/// Une ligne du carnet : quelle interaction, avec quel chien, quand, et dans quel quartier (jamais le point exact).
class MeetingEntry {
  final String dog, companion, place, kind;
  final DateTime at;
  const MeetingEntry(
      {required this.dog, required this.companion, required this.place, required this.at, this.kind = 'meeting'});

  /// Un chien croisé (les os n'entrent ni dans les statistiques ni dans les badges de rencontres).
  bool get isMeeting => kind == 'meeting';

  /// Identifie la ligne (même interaction, à la seconde près) pour fusionner le téléphone et le compte sans doublon.
  String get key => '$kind|${dog.toLowerCase()}|$companion|${at.toUtc().millisecondsSinceEpoch ~/ 1000}';

  Map<String, dynamic> toJson() => {'d': dog, 'c': companion, 'p': place, 't': at.toIso8601String(), 'k': kind};

  static MeetingEntry? fromJson(Object? j) {
    if (j is! Map) return null;
    final at = DateTime.tryParse('${j['t']}');
    if (at == null || j['d'] is! String || j['c'] is! String) return null;
    final kind = j['k'] is String && journalKinds.contains(j['k']) ? j['k'] as String : 'meeting';
    return MeetingEntry(dog: j['d'] as String, companion: j['c'] as String, place: '${j['p'] ?? ''}', at: at, kind: kind);
  }

  JournalRow toRow() => JournalRow(kind: kind, name: dog, companion: companion, place: place, at: at);
}

/// Un badge du carnet.
class MeetingBadge {
  final String id, title, hint;

  /// Avancement : [value] sur [goal] (par exemple 3 rencontres sur 10).
  final int value, goal;
  const MeetingBadge(this.id, this.title, this.hint, this.value, this.goal);

  bool get earned => value >= goal;
  double get progress => goal == 0 ? 1 : (value / goal).clamp(0.0, 1.0);
}

/// Chiffres du carnet, pour l'écran « Mes rencontres ».
class MeetingStats {
  final int total, distinctDogs, streak;

  /// Rencontres par compagnon (Milo, Luna…).
  final Map<String, int> perCompanion;

  /// Rencontres des 7 derniers jours : le dernier élément est aujourd'hui.
  final List<int> lastWeek;

  /// Quartier où l'on croise le plus de chiens (vide s'il n'y en a pas).
  final String topPlace;
  final MeetingEntry? latest;
  const MeetingStats(
      {required this.total,
      required this.distinctDogs,
      required this.streak,
      required this.perCompanion,
      required this.lastWeek,
      required this.topPlace,
      required this.latest});
}

MeetingStats statsFor(List<MeetingEntry> log, DateTime today) {
  log = [for (final e in log) if (e.isMeeting) e];
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  final perCompanion = <String, int>{};
  final places = <String, int>{};
  final week = List<int>.filled(7, 0);
  final t0 = day(today);
  for (final e in log) {
    perCompanion[e.companion] = (perCompanion[e.companion] ?? 0) + 1;
    if (e.place.isNotEmpty) places[e.place] = (places[e.place] ?? 0) + 1;
    final ago = t0.difference(day(e.at.toLocal())).inDays;
    if (ago >= 0 && ago < 7) week[6 - ago]++;
  }
  final top = places.entries.isEmpty ? '' : (places.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
  return MeetingStats(
    total: log.length,
    distinctDogs: {for (final e in log) '${e.dog.toLowerCase()}|${e.companion}'}.length,
    streak: meetingStreak(log, today),
    perCompanion: perCompanion,
    lastWeek: week,
    topPlace: top,
    latest: log.isEmpty ? null : (log.toList()..sort((a, b) => b.at.compareTo(a.at))).first,
  );
}

/// Jours d'affilée (jusqu'à aujourd'hui ou hier) où au moins un chien a été croisé.
int meetingStreak(List<MeetingEntry> log, DateTime today) {
  log = [for (final e in log) if (e.isMeeting) e];
  DateTime day(DateTime d) => DateTime(d.year, d.month, d.day);
  final days = {for (final e in log) day(e.at.toLocal())};
  var cursor = day(today);
  if (!days.contains(cursor)) cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  var n = 0;
  while (days.contains(cursor)) {
    n++;
    cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
  }
  return n;
}

/// Les badges, calculés à partir du carnet.
List<MeetingBadge> badgesFor(List<MeetingEntry> log, DateTime today) {
  log = [for (final e in log) if (e.isMeeting) e];
  final kinds = {for (final e in log) e.companion};
  final streak = meetingStreak(log, today);
  final friends = {for (final e in log) '${e.dog.toLowerCase()}|${e.companion}'}.length;
  final quarters = {for (final e in log) if (e.place.isNotEmpty) e.place}.length;
  final pack = companions.where((c) => kinds.contains(c.name)).length;
  return [
    MeetingBadge('first', 'Première truffe', 'Croisez votre premier chien', log.length, 1),
    MeetingBadge('ten', 'Sociable', 'Faites 10 rencontres', log.length, 10),
    MeetingBadge('fifty', 'Roi du quartier', 'Faites 50 rencontres', log.length, 50),
    MeetingBadge('friends', 'Cinq copains', 'Croisez 5 chiens différents', friends, 5),
    MeetingBadge('explorer', 'Explorateur', 'Croisez des chiens dans 3 quartiers', quarters, 3),
    MeetingBadge('streak3', 'Trois jours de suite', 'Croisez un chien 3 jours d’affilée', streak, 3),
    MeetingBadge('streak7', 'Une semaine de balades', 'Croisez un chien 7 jours d’affilée', streak, 7),
    MeetingBadge('pack', 'Toute la meute', 'Croisez les ${companions.length} races de compagnons', pack, companions.length),
  ];
}

/// Le carnet de rencontres : chaque interaction avec un autre utilisateur (chien croisé, os envoyé, os reçu).
///
/// Il est rattaché au COMPTE (voir supabase/carnet.sql) et l'utilisateur ne peut ni le modifier ni l'effacer :
/// changer de chien, se déconnecter ou réinstaller l'appli ne le change pas. Le téléphone en garde une copie pour
/// l'afficher tout de suite et hors connexion ; [sync] la fusionne avec celle du compte, dans les deux sens.
/// Il est rempli pour tout le monde ; seuls les abonnés Woof+ le consultent en entier.
class MeetingLog extends ChangeNotifier {
  static const _key = 'meeting_log_v1';
  static const _ownerKey = 'meeting_owner_v1';
  static const maxEntries = 1000;

  List<MeetingEntry> _entries = const [];

  /// Le compte à qui appartient la copie du téléphone (vide : copie d'avant les comptes, rattachée au premier qui se connecte).
  String? _owner;

  /// Du plus récent au plus ancien.
  List<MeetingEntry> get entries => _entries;

  Future<void>? _loading;

  /// Lit la copie enregistrée sur le téléphone. Une seule lecture à la fois : une rencontre notée pendant le
  /// chargement attend qu'il soit fini, au lieu de repartir d'un carnet vide et d'écraser l'historique.
  Future<void> init() => _loading ??= _load();

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _owner = prefs.getString(_ownerKey);
      final raw = prefs.getString(_key);
      if (raw != null) {
        _entries = [
          for (final j in jsonDecode(raw) as List) ?MeetingEntry.fromJson(j),
        ]..sort((a, b) => b.at.compareTo(a.at));
      }
    } catch (_) {
      _entries = const [];
    }
    notifyListeners();
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode([for (final e in _entries) e.toJson()]));
      final owner = _owner;
      if (owner != null) await prefs.setString(_ownerKey, owner);
    } catch (_) {}
  }

  Future<void> record({
    required String dog,
    required String companion,
    required String place,
    required DateTime at,
    String kind = 'meeting',
  }) async {
    await init();
    final entry = MeetingEntry(dog: dog, companion: companion, place: place, at: at, kind: kind);
    _entries = [entry, ..._entries].take(maxEntries).toList();
    final user = backend.currentUser;
    if (user != null) _owner ??= user.id;
    notifyListeners();
    await _save();
    // Envoyé tout de suite sur le compte ; en cas d'échec (pas de réseau), le prochain [sync] le renverra.
    if (user != null) {
      try {
        await backend.logInteraction(entry.toRow());
      } on BackendFailure {
        // Rien n'est perdu : la ligne reste sur le téléphone.
      }
    }
  }

  bool _syncing = false;

  /// Fusionne le carnet du téléphone et celui du compte : ce qui manque d'un côté est ajouté de l'autre.
  /// Sans connexion ou sans réseau, ne fait rien (le carnet du téléphone reste affiché).
  Future<void> sync() async {
    final user = backend.currentUser;
    if (user == null || _syncing) return;
    _syncing = true;
    try {
      await init();
      // La copie du téléphone appartient à un autre compte : on ne la mélange jamais avec celui-ci.
      if (_owner != null && _owner != user.id) _entries = const [];
      _owner = user.id;
      final List<JournalRow> remote;
      try {
        remote = await backend.loadJournal();
      } on BackendFailure {
        return;
      }
      final merged = <String, MeetingEntry>{for (final e in _entries) e.key: e};
      final onServer = <String>{};
      for (final r in remote) {
        final e = MeetingEntry(dog: r.name, companion: r.companion, place: r.place, at: r.at, kind: r.kind);
        onServer.add(e.key);
        merged[e.key] = e;
      }
      for (final e in _entries.where((e) => !onServer.contains(e.key)).toList()) {
        try {
          await backend.logInteraction(e.toRow());
        } on BackendFailure {
          break; // on reprendra au prochain passage
        }
      }
      _entries = (merged.values.toList()..sort((a, b) => b.at.compareTo(a.at))).take(maxEntries).toList();
      notifyListeners();
      await _save();
    } finally {
      _syncing = false;
    }
  }

  /// Oublie la copie du téléphone (déconnexion : elle ne doit pas passer au compte suivant). Le carnet du compte,
  /// lui, n'est pas touché : il revient à la prochaine connexion.
  Future<void> clear() async {
    reset();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_key);
      await prefs.remove(_ownerKey);
    } catch (_) {}
  }

  @visibleForTesting
  void reset() {
    _loading = null;
    _entries = const [];
    _owner = null;
    notifyListeners();
  }
}

final MeetingLog meetingLog = MeetingLog();
