import 'dart:math' as math;
import 'package:flutter/foundation.dart' show visibleForTesting;
import '../state.dart';
import 'backend.dart';
import 'directions_service.dart';

/// Mode démo : tout reste en mémoire, rien n'est envoyé nulle part.
/// Tout code à 6 chiffres est accepté, toute connexion valide passe.
class DemoBackend implements Backend {
  AppUser? _user;
  Profile? _profile;

  @override
  Future<void> init() async {}

  @override
  AppUser? get currentUser => _user;

  @override
  Future<bool> signUp({required String email, required String password, required String firstName}) async => true;

  @override
  Future<void> verifySignupCode({required String email, required String code}) async {
    _user = AppUser('demo', email);
  }

  @override
  Future<void> resendSignupCode(String email) async {}

  @override
  Future<void> signIn({required String email, required String password}) async {
    _user = AppUser('demo', email);
  }

  @override
  Future<void> sendPasswordReset(String email) async {}

  @override
  Stream<void> get passwordRecovery => const Stream.empty();

  @override
  Future<void> setNewPassword(String password) async {}

  @override
  Future<void> signOut() async {
    _user = null;
    _profile = null;
  }

  @override
  Future<void> deleteAccount() async {
    _journal.clear();
    _chats.clear();
    await signOut();
  }

  // Le carnet du compte : en mémoire, comme tout le mode démo. Il survit à la déconnexion (comme sur le serveur).
  final _journal = <JournalRow>[];

  static String _journalKey(JournalRow r) =>
      '${r.kind}|${r.name}|${r.companion}|${r.at.toUtc().millisecondsSinceEpoch ~/ 1000}';

  @override
  Future<void> logInteraction(JournalRow row) async {
    if (_user == null) throw const BackendFailure('Non connecté');
    if (_journal.any((r) => _journalKey(r) == _journalKey(row))) return;
    _journal.add(row);
  }

  @override
  Future<List<JournalRow>> loadJournal() async {
    if (_user == null) throw const BackendFailure('Non connecté');
    return (List.of(_journal)..sort((a, b) => b.at.compareTo(a.at))).take(1000).toList();
  }

  @override
  Future<Profile?> loadProfile() async => _profile;

  @override
  Future<PlanInfo> loadPlan() async => const PlanInfo();

  @override
  Future<List<NearbyDog>> pingNearby(
          {required double lat, required double lng, required String dog, required String companion, int radius = 50}) async =>
      const [];

  // --- Balades du quartier : en mémoire, comme tout le mode démo ---
  final _walks = <_DemoWalk>[];
  int _walkSeq = 0;

  static double _meters(double lat1, double lng1, double lat2, double lng2) {
    double rad(double d) => d * math.pi / 180;
    final a = math.pow(math.sin(rad(lat2 - lat1) / 2), 2) +
        math.cos(rad(lat1)) * math.cos(rad(lat2)) * math.pow(math.sin(rad(lng2 - lng1) / 2), 2);
    return 6371000 * 2 * math.asin(math.sqrt(a.toDouble()));
  }

  /// Ce que le serveur montrerait à cette personne (mêmes règles de masquage que supabase/balades.sql).
  GroupWalk _view(_DemoWalk w, double lat, double lng) {
    final closed = !w.mine && w.members.length >= w.maxPeople;
    final real = _meters(lat, lng, w.lat, w.lng);
    return GroupWalk(
      id: w.id,
      title: closed ? '' : w.title,
      pace: closed ? '' : w.pace,
      organizerName: closed ? '' : w.members.first.name,
      organizerCompanion: closed ? companions.first.name : w.members.first.companion,
      place: w.mine ? w.place : null,
      lat: w.mine ? w.lat : null,
      lng: w.mine ? w.lng : null,
      startsAt: closed ? null : w.startsAt,
      maxPeople: w.maxPeople,
      joined: w.members.length,
      distanceM: w.mine ? real.round() : (closed ? null : (real / 500).round() * 500),
      mine: w.mine,
      isOrganizer: w.organizer,
    );
  }

  @override
  Future<String> createWalk({
    required String title,
    required String place,
    required double lat,
    required double lng,
    required DateTime startsAt,
    required int maxPeople,
    required String pace,
  }) async {
    final w = _DemoWalk('walk${++_walkSeq}', title, place, lat, lng, startsAt, maxPeople, pace)
      ..mine = true
      ..organizer = true;
    w.members.add(WalkMember(appState.userName.trim().isEmpty ? 'Vous' : appState.userName.trim(), appState.dog.name, true));
    _walks.add(w);
    return w.id;
  }

  @override
  Future<List<GroupWalk>> nearbyWalks({required double lat, required double lng, required int km}) async {
    final near = [
      for (final w in _walks)
        if (!w.cancelled && _meters(lat, lng, w.lat, w.lng) <= km * 1000) w,
    ]..sort((a, b) => a.startsAt.compareTo(b.startsAt));
    return [for (final w in near) _view(w, lat, lng)];
  }

  _DemoWalk? _find(String id) {
    for (final w in _walks) {
      if (w.id == id) return w;
    }
    return null;
  }

  @override
  Future<bool> joinWalk(String id) async {
    final w = _find(id);
    if (w == null || w.cancelled || w.members.length >= w.maxPeople && !w.mine) return false;
    if (!w.mine) {
      w.mine = true;
      w.members.add(WalkMember(appState.userName.trim().isEmpty ? 'Vous' : appState.userName.trim(), appState.dog.name, false));
    }
    return true;
  }

  @override
  Future<void> leaveWalk(String id) async {
    final w = _find(id);
    if (w == null) return;
    if (w.organizer) throw const BackendFailure('Vous organisez cette balade : annulez-la plutôt.');
    if (w.mine) {
      w.mine = false;
      w.members.removeLast();
    }
  }

  @override
  Future<void> cancelWalk(String id) async {
    final w = _find(id);
    if (w != null && w.organizer) w.cancelled = true;
  }

  @override
  Future<List<WalkMember>> walkMembers(String id) async {
    final w = _find(id);
    return w == null || !w.mine ? const [] : List.of(w.members);
  }

  @override
  Future<void> reportWalk(String id, String reason) async {}

  @override
  Future<void> blockOrganizer(String id) async {
    _walks.removeWhere((w) => w.id == id && !w.organizer);
  }

  @override
  Future<bool> sendBone(String ref, {String note = ''}) async => false;

  @override
  Future<List<NearbyDog>> takeBones() async => const [];

  // Les discussions : en mémoire, avec les mêmes règles que le serveur (3 messages d'affilée au plus).
  final _chats = <String, _DemoChat>{};

  /// Ouvre une discussion factice (les tests simulent ainsi un os envoyé).
  @visibleForTesting
  String openChat(String name, String companion) {
    final id = 'c${_chats.length + 1}';
    _chats[id] = _DemoChat(name, companion);
    return id;
  }

  /// Fait écrire l'autre personne (les tests simulent sa réponse).
  @visibleForTesting
  void receive(String conversationId, String body) {
    _chats[conversationId]?.messages.add(ChatMessage(id: _nextMessage++, mine: false, body: body, at: DateTime.now()));
  }

  int _nextMessage = 1;

  _DemoChat _chat(String id) {
    final c = _chats[id];
    if (c == null || c.blockedByMe) throw const BackendFailure('Cette conversation n’existe plus.');
    return c;
  }

  @override
  Future<List<Conversation>> conversations() async => [
        for (final e in _chats.entries)
          if (!e.value.blockedByMe)
            Conversation(
              id: e.key,
              name: e.value.name,
              companion: e.value.companion,
              lastBody: e.value.messages.isEmpty ? null : e.value.messages.last.body,
              lastAt: e.value.messages.isEmpty ? e.value.created : e.value.messages.last.at,
              unread: e.value.messages.where((m) => !m.mine && m.id > e.value.readUpto).length,
              unavailable: e.value.blockedByOther,
            ),
      ]..sort((a, b) => b.lastAt.compareTo(a.lastAt));

  @override
  Future<List<ChatMessage>> messages(String conversationId) async {
    final c = _chat(conversationId);
    if (c.messages.isNotEmpty) c.readUpto = c.messages.last.id;
    return List.of(c.messages);
  }

  @override
  Future<void> sendMessage(String conversationId, String body) async {
    final c = _chat(conversationId);
    final text = body.trim();
    if (text.isEmpty || text.length > chatMaxLength) throw const BackendFailure('Message invalide.');
    if (c.blockedByOther) throw const BackendFailure('Cette conversation n’est plus disponible.');
    var streak = 0;
    for (final m in c.messages.reversed) {
      if (!m.mine) break;
      streak++;
    }
    if (streak >= 3) throw const BackendFailure('Attendez sa réponse avant d’écrire encore.');
    c.messages.add(ChatMessage(id: _nextMessage++, mine: true, body: text, at: DateTime.now()));
  }

  @override
  Future<void> blockConversation(String conversationId) async => _chats[conversationId]?.blockedByMe = true;

  /// Les signalements reçus (les tests vérifient qu'ils partent).
  final reports = <String>[];

  @override
  Future<void> reportConversation(String conversationId, String reason) async {
    reports.add('$conversationId|$reason');
    _chats[conversationId]?.blockedByMe = true;
  }

  @override
  Future<void> stopPresence() async {}

  @override
  Future<void> saveProfile(Profile profile) async => _profile = profile;

  @override
  Future<void> addFavorite(Place place) async {}

  @override
  Future<void> saveTrip(Place place, {required int minutes, required int meters}) async {}
}

class _DemoChat {
  final String name, companion;
  final created = DateTime.now();
  final messages = <ChatMessage>[];
  int readUpto = 0;
  bool blockedByMe = false, blockedByOther = false;
  _DemoChat(this.name, this.companion);
}

class _DemoWalk {
  final String id, title, place, pace;
  final double lat, lng;
  final DateTime startsAt;
  final int maxPeople;
  final members = <WalkMember>[];
  bool mine = false, organizer = false, cancelled = false;
  _DemoWalk(this.id, this.title, this.place, this.lat, this.lng, this.startsAt, this.maxPeople, this.pace);
}
