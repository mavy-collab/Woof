import 'dart:io' show SocketException;

import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import '../config.dart';
import '../state.dart';
import '../widgets/captcha.dart';
import 'backend.dart';
import 'directions_service.dart';
import 'secure_storage.dart';

/// Connexion à Supabase : comptes (Auth) et données (tables `profiles`, `favorites`, `trips`).
/// La sécurité repose sur les règles RLS de `supabase/schema.sql` : chaque utilisateur
/// ne lit et n'écrit que ses propres lignes.
class SupabaseBackend implements Backend {
  sb.SupabaseClient get _c => sb.Supabase.instance.client;

  /// Affiche la vérification anti-robots (remplaçable dans les tests).
  static Future<String?> Function() captchaSolver = solveCaptcha;

  /// Jeton anti-robots à joindre aux appels de compte, ou `null` si la protection n'est pas configurée.
  Future<String?> _captcha() async {
    if (!Config.hasCaptcha) return null;
    final token = await captchaSolver();
    if (token == null) {
      throw const BackendFailure(
        'Vérification annulée ou impossible. Réessayez.',
      );
    }
    return token;
  }

  @override
  Future<void> init() => sb.Supabase.initialize(
    url: Config.supabaseUrl,
    publishableKey: Config.supabaseKey,
    // Session et clé de vérification du lien e-mail : stockées chiffrées (voir secure_storage.dart).
    authOptions: const sb.FlutterAuthClientOptions(
      localStorage: SecureSessionStorage(),
      pkceAsyncStorage: SecurePkceStorage(),
    ),
  );

  @override
  AppUser? get currentUser {
    final u = _c.auth.currentUser;
    return u == null ? null : AppUser(u.id, u.email ?? '');
  }

  String get _uid {
    final u = _c.auth.currentUser;
    if (u == null) {
      throw const BackendFailure('Votre session a expiré. Reconnectez-vous.');
    }
    return u.id;
  }

  @override
  Future<bool> signUp({
    required String email,
    required String password,
    required String firstName,
  }) => _guard(() async {
    final res = await _c.auth.signUp(
      email: email,
      password: password,
      data: {'first_name': firstName},
      captchaToken: await _captcha(),
    );
    // Adresse déjà inscrite : Supabase renvoie un utilisateur sans identité (anti-énumération).
    if (res.user != null && (res.user!.identities?.isEmpty ?? false)) {
      throw const BackendFailure(
        'Un compte existe déjà avec cette adresse. Essayez de vous connecter.',
      );
    }
    // Si la confirmation par e-mail est désactivée dans le projet, la session existe déjà.
    return res.session == null;
  });

  @override
  Future<void> verifySignupCode({
    required String email,
    required String code,
  }) => _guard(() async {
    await _c.auth.verifyOTP(type: sb.OtpType.signup, email: email, token: code);
  });

  @override
  Future<void> resendSignupCode(String email) => _guard(
    () async => _c.auth.resend(
      type: sb.OtpType.signup,
      email: email,
      captchaToken: await _captcha(),
    ),
  );

  @override
  Future<void> signIn({required String email, required String password}) =>
      _guard(() async {
        await _c.auth.signInWithPassword(
          email: email,
          password: password,
          captchaToken: await _captcha(),
        );
      });

  @override
  Future<void> sendPasswordReset(String email) => _guard(
    () async => _c.auth.resetPasswordForEmail(
      email,
      redirectTo: Config.authRedirect,
      captchaToken: await _captcha(),
    ),
  );

  @override
  Stream<void> get passwordRecovery => _c.auth.onAuthStateChange
      .where((s) => s.event == sb.AuthChangeEvent.passwordRecovery)
      .map((_) {});

  @override
  Future<void> setNewPassword(String password) => _guard(
    () async => _c.auth.updateUser(sb.UserAttributes(password: password)),
  );

  @override
  Future<void> signOut() => _guard(() => _c.auth.signOut());

  @override
  Future<void> deleteAccount() => _guard(() async {
    await _removeStoredVideos();
    await _c.rpc('delete_my_account');
    try {
      // Le compte n'existe plus côté serveur : on ferme seulement la session de ce téléphone.
      await _c.auth.signOut(scope: sb.SignOutScope.local);
    } catch (_) {}
  });

  /// Retire les fichiers vidéo de l'utilisateur du stockage (dossier `<id>/<balade>/`), au mieux : s'il n'y en a pas
  /// ou si le stockage n'est pas configuré, on continue.
  Future<void> _removeStoredVideos() async {
    try {
      final bucket = _c.storage.from('route-videos');
      final uid = _uid;
      for (final trip in await bucket.list(path: uid)) {
        final files = await bucket.list(path: '$uid/${trip.name}');
        if (files.isNotEmpty) await bucket.remove([for (final f in files) '$uid/${trip.name}/${f.name}']);
      }
    } catch (_) {}
  }

  @override
  Future<PlanInfo> loadPlan() => _guard(() async {
    final plan = await _c.rpc('my_plan') as List;
    final used = await _c.rpc('my_video_usage_seconds');
    final row = plan.isEmpty
        ? const <String, dynamic>{}
        : plan.first as Map<String, dynamic>;
    return PlanInfo(
      plus: row['plan'] == 'plus',
      plusUntil: row['plus_until'] == null
          ? null
          : DateTime.parse(row['plus_until'] as String),
      videoSecondsUsed: (used as num?)?.toInt() ?? 0,
    );
  });

  @override
  Future<List<NearbyDog>> pingNearby({
    required double lat,
    required double lng,
    required String dog,
    required String companion,
    int radius = 50,
  }) => _guard(() async {
    final dynamic rows;
    try {
      rows = await _c.rpc(
        'ping_nearby',
        params: {
          'p_lat': lat,
          'p_lng': lng,
          'p_dog': dog,
          'p_companion': companion,
          'p_radius': radius,
        },
      );
    } on sb.PostgrestException catch (e) {
      // Presque toujours : un script SQL de supabase/ n'a pas été lancé. On le dit, au lieu de se taire.
      throw BackendFailure(
        'Le serveur n’est pas à jour (${e.code ?? e.message}). Lancez proximite.sql puis chiens.sql dans Supabase.',
      );
    }
    return [
      for (final r in (rows as List).cast<Map<String, dynamic>>())
        NearbyDog(
          r['ref'] as String,
          r['other_dog'] as String,
          r['other_companion'] as String,
        ),
    ];
  });

  @override
  Future<String> createWalk({
    required String title,
    required String place,
    required double lat,
    required double lng,
    required DateTime startsAt,
    required int maxPeople,
    required String pace,
  }) => _guard(() async {
    try {
      return (await _c.rpc(
        'create_walk',
        params: {
          'p_title': title,
          'p_place': place,
          'p_lat': lat,
          'p_lng': lng,
          'p_starts_at': startsAt.toUtc().toIso8601String(),
          'p_max': maxPeople,
          'p_pace': pace,
        },
      )) as String;
    } on sb.PostgrestException catch (e) {
      if (e.message.startsWith('Limite atteinte')) {
        throw BackendFailure(e.message);
      }
      rethrow;
    }
  });

  @override
  Future<List<GroupWalk>> nearbyWalks({
    required double lat,
    required double lng,
    required int km,
  }) => _guard(() async {
    final rows = await _c.rpc(
      'nearby_walks',
      params: {'p_lat': lat, 'p_lng': lng, 'p_km': km},
    );
    return [
      for (final r in (rows as List).cast<Map<String, dynamic>>())
        GroupWalk(
          id: r['id'] as String,
          title: r['title'] as String,
          place: r['place_name'] as String?,
          pace: r['pace'] as String,
          organizerName: r['organizer_name'] as String,
          organizerCompanion: r['organizer_companion'] as String,
          lat: (r['lat'] as num?)?.toDouble(),
          lng: (r['lng'] as num?)?.toDouble(),
          startsAt: r['starts_at'] == null ? null : DateTime.parse(r['starts_at'] as String).toLocal(),
          maxPeople: (r['max_people'] as num).toInt(),
          joined: (r['joined'] as num).toInt(),
          distanceM: (r['distance_m'] as num?)?.toInt(),
          mine: r['mine'] == true,
          isOrganizer: r['is_organizer'] == true,
        ),
    ];
  });

  @override
  Future<bool> joinWalk(String id) => _guard(
    () async => (await _c.rpc('join_walk', params: {'p_id': id})) == true,
  );

  @override
  Future<void> leaveWalk(String id) =>
      _guard(() => _c.rpc('leave_walk', params: {'p_id': id}));

  @override
  Future<void> cancelWalk(String id) =>
      _guard(() => _c.rpc('cancel_walk', params: {'p_id': id}));

  @override
  Future<List<WalkMember>> walkMembers(String id) => _guard(() async {
    final rows = await _c.rpc('walk_members', params: {'p_id': id});
    return [
      for (final r in (rows as List).cast<Map<String, dynamic>>())
        WalkMember(
          r['name'] as String,
          r['companion'] as String,
          r['is_organizer'] == true,
        ),
    ];
  });

  @override
  Future<void> reportWalk(String id, String reason) => _guard(
    () => _c.rpc('report_walk', params: {'p_id': id, 'p_reason': reason}),
  );

  @override
  Future<void> blockOrganizer(String id) =>
      _guard(() => _c.rpc('block_walk_organizer', params: {'p_id': id}));

  @override
  Future<bool> sendBone(String ref, {String note = ''}) => _guard(
    () async =>
        (await _c.rpc('send_bone', params: {'p_ref': ref, 'p_note': note.trim()})) == true,
  );

  @override
  Future<List<Conversation>> conversations() => _guard(() async {
    final rows = await _c.rpc('my_conversations');
    return [
      for (final r in (rows as List).cast<Map<String, dynamic>>())
        Conversation(
          id: r['conv_id'] as String,
          name: r['other_name'] as String,
          companion: r['other_companion'] as String,
          lastBody: r['last_body'] as String?,
          lastAt: DateTime.parse(r['last_at'] as String).toLocal(),
          unread: (r['unread'] as num?)?.toInt() ?? 0,
          unavailable: r['unavailable'] == true,
        ),
    ];
  });

  @override
  Future<List<ChatMessage>> messages(String conversationId) => _guard(() async {
    final rows = await _c.rpc('conversation_messages', params: {'p_conv': conversationId});
    return [
      for (final r in (rows as List).cast<Map<String, dynamic>>())
        ChatMessage(
          id: (r['m_id'] as num).toInt(),
          mine: r['m_mine'] == true,
          body: r['m_body'] as String,
          at: DateTime.parse(r['m_at'] as String).toLocal(),
        ),
    ];
  });

  @override
  Future<void> sendMessage(String conversationId, String body) => _guard(
    () => _c.rpc('send_message', params: {'p_conv': conversationId, 'p_body': body.trim()}),
  );

  @override
  Future<void> blockConversation(String conversationId) =>
      _guard(() => _c.rpc('block_conversation', params: {'p_conv': conversationId}));

  @override
  Future<void> reportConversation(String conversationId, String reason) => _guard(
    () => _c.rpc('report_conversation', params: {'p_conv': conversationId, 'p_reason': reason}),
  );

  @override
  Future<List<NearbyDog>> takeBones() => _guard(() async {
    final rows = await _c.rpc('take_bones');
    return [
      for (final r in (rows as List).cast<Map<String, dynamic>>())
        NearbyDog('', r['dog'] as String, r['companion'] as String),
    ];
  });

  @override
  Future<void> stopPresence() => _guard(() => _c.rpc('stop_presence'));

  @override
  Future<void> logInteraction(JournalRow row) => _guard(() async {
    await _c.rpc('log_interaction', params: {
      'p_kind': row.kind,
      'p_name': row.name.length > 30 ? row.name.substring(0, 30) : row.name,
      'p_companion': row.companion,
      'p_place': row.place.length > 80 ? row.place.substring(0, 80) : row.place,
      'p_at': row.at.toUtc().toIso8601String(),
    });
  });

  @override
  Future<List<JournalRow>> loadJournal() => _guard(() async {
    final rows = await _c.rpc('my_journal');
    return [
      for (final r in (rows as List).cast<Map<String, dynamic>>())
        if (DateTime.tryParse('${r['happened_at']}') case final at?)
          JournalRow(
            kind: r['kind'] as String,
            name: r['other_name'] as String,
            companion: r['other_companion'] as String,
            place: (r['place'] as String?) ?? '',
            at: at,
          ),
    ];
  });

  @override
  Future<Profile?> loadProfile() => _guard(() async {
    final row = await _c.from('profiles').select().eq('id', _uid).maybeSingle();
    if (row == null) return null;
    return Profile(
      firstName: (row['first_name'] as String?) ?? '',
      companion: (row['companion'] as String?) ?? companions.first.name,
      avatarIsInitial: (row['avatar_is_initial'] as bool?) ?? true,
      cameraEnabled: (row['camera_enabled'] as bool?) ?? false,
    );
  });

  @override
  Future<void> saveProfile(Profile p) => _guard(() async {
    await _c.from('profiles').upsert({
      'id': _uid,
      'first_name': p.firstName,
      'companion': p.companion,
      'avatar_is_initial': p.avatarIsInitial,
      'camera_enabled': p.cameraEnabled,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    });
  });

  @override
  Future<void> addFavorite(Place place) => _guard(() async {
    await _c.from('favorites').upsert({
      'user_id': _uid,
      'name': place.name,
      'address': place.address,
      // La base n'accepte que park / museum / station : un lieu quelconque ou un restaurant est rangé sous « park ».
      'kind': place.kind == PlaceKind.place || place.kind == PlaceKind.restaurant ? 'park' : place.kind.name,
      'lat': place.lat,
      'lng': place.lng,
    }, onConflict: 'user_id,name,address');
  });

  @override
  Future<void> saveTrip(
    Place place, {
    required int minutes,
    required int meters,
  }) => _guard(() async {
    await _c.from('trips').insert({
      'user_id': _uid,
      'destination_name': place.name,
      'destination_address': place.address,
      'duration_min': minutes,
      'distance_m': meters,
    });
  });

  /// Traduit toute erreur technique en message français compréhensible.
  Future<T> _guard<T>(Future<T> Function() run) async {
    try {
      return await run();
    } on BackendFailure {
      rethrow;
    } on sb.AuthException catch (e) {
      throw BackendFailure(_authMessage(e));
    } on sb.PostgrestException catch (e) {
      // Les refus voulus des discussions (supabase/messages.sql) commencent par « Chat: » et sont déjà en français.
      if (e.message.startsWith('Chat: ')) throw BackendFailure(e.message.substring(6));
      throw const BackendFailure(
        'Impossible d’enregistrer vos données pour le moment. Réessayez.',
      );
    } on SocketException {
      throw const BackendFailure(
        'Connexion impossible. Vérifiez votre réseau et réessayez.',
      );
    } catch (_) {
      throw const BackendFailure(
        'Une erreur est survenue. Réessayez dans un instant.',
      );
    }
  }

  String _authMessage(sb.AuthException e) {
    final code = (e.code ?? '').toLowerCase();
    final msg = e.message.toLowerCase();
    if (code == 'invalid_credentials' ||
        msg.contains('invalid login credentials')) {
      return 'E-mail ou mot de passe incorrect.';
    }
    if (code == 'email_not_confirmed' || msg.contains('not confirmed')) {
      return 'Votre adresse e-mail n’est pas encore vérifiée.';
    }
    if (code == 'otp_expired' ||
        msg.contains('expired') ||
        msg.contains('invalid') && msg.contains('token')) {
      return 'Ce code a expiré ou n’est pas valide. Demandez-en un nouveau.';
    }
    if (code == 'user_already_exists' || msg.contains('already registered')) {
      return 'Un compte existe déjà avec cette adresse. Essayez de vous connecter.';
    }
    if (code == 'weak_password' || msg.contains('password')) {
      return 'Ce mot de passe est trop faible. Choisissez-en un plus long.';
    }
    if (code.contains('rate_limit') ||
        msg.contains('rate limit') ||
        msg.contains('too many')) {
      return 'Trop de tentatives. Patientez quelques minutes avant de réessayer.';
    }
    return 'Une erreur est survenue. Réessayez dans un instant.';
  }
}
