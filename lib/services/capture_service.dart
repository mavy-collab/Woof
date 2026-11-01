import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'package:camera/camera.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'capture_upload.dart';
import 'location_service.dart';
import 'plan_service.dart';

/// Un point du trajet GPS, daté par rapport au début du morceau de vidéo.
class TrackPoint {
  final int ms; // millisecondes depuis le début du morceau
  final double lat, lng;
  final double? heading;
  const TrackPoint(this.ms, this.lat, this.lng, this.heading);

  List<Object?> toJson() => [ms, lat, lng, heading];
  factory TrackPoint.fromJson(List<dynamic> j) =>
      TrackPoint(j[0] as int, (j[1] as num).toDouble(), (j[2] as num).toDouble(), (j[3] as num?)?.toDouble());
}

/// Un morceau de vidéo (≈ 30 s) et le trajet GPS parcouru pendant qu'il était filmé.
class VideoSegment {
  final String file; // nom du fichier dans le dossier de la balade
  final DateTime startedAt;
  int durationMs;
  final List<TrackPoint> track;
  bool uploaded;
  VideoSegment(this.file, this.startedAt, {this.durationMs = 0, List<TrackPoint>? track, this.uploaded = false})
      : track = track ?? [];

  /// Numéro du morceau, tiré du nom du fichier (`seg_0003.mp4` → 3).
  int get seq => int.tryParse(RegExp(r'seg_(\d+)').firstMatch(file)?.group(1) ?? '') ?? 0;

  Map<String, dynamic> toJson() => {
        'file': file,
        'startedAt': startedAt.toUtc().toIso8601String(),
        'durationMs': durationMs,
        'track': [for (final p in track) p.toJson()],
        'uploaded': uploaded,
      };

  factory VideoSegment.fromJson(Map<String, dynamic> j) => VideoSegment(
        j['file'] as String,
        DateTime.parse(j['startedAt'] as String),
        durationMs: (j['durationMs'] as int?) ?? 0,
        track: [for (final p in (j['track'] as List? ?? const [])) TrackPoint.fromJson(p as List<dynamic>)],
        uploaded: (j['uploaded'] as bool?) ?? false,
      );
}

/// La vidéo d'une balade : un dossier sur le téléphone avec les morceaux et un fichier `trip.json`.
class CaptureTrip {
  final String id; // identifiant au format UUID (sert aussi côté serveur)
  final String placeName;
  final DateTime startedAt;
  final Directory dir;
  final List<VideoSegment> segments;
  CaptureTrip(this.id, this.placeName, this.startedAt, this.dir, [List<VideoSegment>? segments])
      : segments = segments ?? [];

  File fileOf(VideoSegment s) => File('${dir.path}/${s.file}');
  Duration get duration => Duration(milliseconds: segments.fold(0, (a, s) => a + s.durationMs));
  bool get fullyUploaded => segments.isNotEmpty && segments.every((s) => s.uploaded);

  Future<void> save() => File('${dir.path}/trip.json').writeAsString(jsonEncode({
        'id': id,
        'placeName': placeName,
        'startedAt': startedAt.toUtc().toIso8601String(),
        'segments': [for (final s in segments) s.toJson()],
      }));

  static Future<CaptureTrip?> load(Directory dir) async {
    try {
      final j = jsonDecode(await File('${dir.path}/trip.json').readAsString()) as Map<String, dynamic>;
      return CaptureTrip(
        j['id'] as String,
        j['placeName'] as String,
        DateTime.parse(j['startedAt'] as String),
        dir,
        [for (final s in (j['segments'] as List).cast<Map<String, dynamic>>()) VideoSegment.fromJson(s)],
      );
    } catch (_) {
      return null; // dossier incomplet ou abîmé : ignoré
    }
  }
}

/// Filme le chemin de l'utilisateur, en vidéo SANS SON, avec son trajet GPS. Les vidéos restent PRIVÉES :
/// visibles seulement par leur auteur.
///
/// La vidéo est découpée en morceaux de [segmentLength] : chacun reste sous la limite de 50 Mo de fichier
/// de Supabase, et un incident n'en fait perdre qu'un. Entre deux morceaux, un trou d'une fraction de seconde.
class CaptureService extends ChangeNotifier {
  static const segmentLength = Duration(seconds: 30);
  static const _consentKey = 'capture_consent_video_v1';

  CaptureTrip? current;

  /// Dernière balade enregistrée (affichée sur l'écran d'arrivée).
  CaptureTrip? lastTrip;

  CameraController? _camera;
  VideoSegment? _seg;
  DateTime? _segStart, _tripStart;
  Timer? _rotateTimer, _clock;
  bool _busy = false;

  bool get recording => current != null;

  /// Durée filmée depuis le début de l'enregistrement.
  Duration get elapsed => _tripStart == null ? Duration.zero : DateTime.now().difference(_tripStart!);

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

  /// Appelé par la vue caméra quand elle est prête (ou fermée : `null`).
  void attachCamera(CameraController? c) => _camera = c;

  Future<Directory> _root() async {
    final base = await getApplicationDocumentsDirectory();
    return Directory('${base.path}/captures').create(recursive: true);
  }

  static String _newId() {
    final r = math.Random.secure();
    String hex(int n) => List.generate(n, (_) => r.nextInt(16).toRadixString(16)).join();
    return '${hex(8)}-${hex(4)}-4${hex(3)}-${(8 + r.nextInt(4)).toRadixString(16)}${hex(3)}-${hex(12)}';
  }

  int? _quotaAtStart;
  final _quota = StreamController<void>.broadcast();

  /// Émet quand l'enregistrement s'est arrêté parce que les minutes gratuites du mois sont épuisées.
  Stream<void> get quotaReached => _quota.stream;

  /// Secondes de vidéo filmées sur ce téléphone, ce mois-ci, et pas encore envoyées en ligne (elles comptent
  /// dans la limite gratuite). Fonction pure, testée dans test/plan_test.dart.
  static int monthSeconds(List<CaptureTrip> trips, DateTime now) {
    var ms = 0;
    for (final t in trips) {
      for (final s in t.segments) {
        final d = s.startedAt.toLocal();
        if (!s.uploaded && d.year == now.year && d.month == now.month) ms += s.durationMs;
      }
    }
    return ms ~/ 1000;
  }

  /// Secondes de vidéo qu'il reste à filmer ce mois-ci (très grand nombre avec Woof+).
  Future<int> secondsLeft() async => planService.videoSecondsLeft(
      pendingLocalSeconds: planService.isPlus ? 0 : monthSeconds(await listTrips(), DateTime.now()));

  /// Démarre l'enregistrement. `false` si la caméra n'est pas prête ou si les minutes gratuites sont épuisées.
  Future<bool> start(String placeName) async {
    final cam = _camera;
    if (recording || cam == null || !cam.value.isInitialized) return false;
    final left = await secondsLeft();
    if (left <= 0) return false;
    _quotaAtStart = planService.isPlus ? null : left;
    try {
      final id = _newId();
      final dir = await Directory('${(await _root()).path}/$id').create();
      current = CaptureTrip(id, placeName, DateTime.now(), dir);
      _tripStart = DateTime.now();
      await _beginSegment();
    } catch (_) {
      // La caméra a refusé de filmer : on annule proprement.
      final dir = current?.dir;
      current = null;
      _tripStart = null;
      if (dir != null && await dir.exists()) await dir.delete(recursive: true);
      return false;
    }
    userLocation.addListener(_onLocation);
    _rotateTimer = Timer.periodic(segmentLength, (_) => _rotate());
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => _onSecond()); // le compteur « REC 00:42 »
    notifyListeners();
    return true;
  }

  /// Chaque seconde : met à jour le compteur, et coupe quand les minutes gratuites sont épuisées.
  void _onSecond() {
    final limit = _quotaAtStart;
    if (limit != null && elapsed.inSeconds >= limit) {
      _quota.add(null);
      stop();
      return;
    }
    notifyListeners();
  }

  Future<void> _beginSegment() async {
    final t = current!;
    await _camera!.startVideoRecording();
    _segStart = DateTime.now();
    _seg = VideoSegment('seg_${t.segments.length.toString().padLeft(4, '0')}.mp4', _segStart!);
    _addPoint(force: true);
  }

  /// Termine le morceau en cours et l'ajoute à la balade.
  Future<void> _endSegment() async {
    final seg = _seg, start = _segStart, t = current, cam = _camera;
    _seg = null;
    _segStart = null;
    if (seg == null || start == null || t == null || cam == null) return;
    try {
      final shot = await cam.stopVideoRecording();
      await File(shot.path).copy('${t.dir.path}/${seg.file}');
      await File(shot.path).delete().catchError((Object _) => File(shot.path));
      seg.durationMs = DateTime.now().difference(start).inMilliseconds;
      t.segments.add(seg);
      await t.save();
    } catch (_) {
      // Un morceau perdu n'arrête pas la balade.
    }
  }

  /// Enchaîne : termine le morceau et en démarre aussitôt un autre.
  Future<void> _rotate() async {
    if (_busy || current == null) return;
    _busy = true;
    try {
      await _endSegment();
      if (current != null && _camera != null) await _beginSegment();
    } catch (_) {
      // Si la caméra ne repart pas, l'enregistrement se termine avec ce qui est déjà gardé.
      unawaited(stop());
    } finally {
      _busy = false;
    }
  }

  DateTime? _lastPoint;

  void _onLocation() => _addPoint();

  /// Ajoute la position actuelle au trajet du morceau (au plus une fois par seconde).
  void _addPoint({bool force = false}) {
    final seg = _seg, start = _segStart;
    if (seg == null || start == null || !userLocation.real || seg.track.length >= 600) return;
    final now = DateTime.now();
    if (!force && _lastPoint != null && now.difference(_lastPoint!) < const Duration(seconds: 1)) return;
    _lastPoint = now;
    final p = userLocation.point;
    seg.track.add(TrackPoint(now.difference(start).inMilliseconds, p.lat, p.lng, userLocation.heading));
  }

  bool _stopping = false;

  /// Arrête l'enregistrement et sauvegarde la balade. Sans effet si rien n'est en cours.
  Future<void> stop() async {
    final t = current;
    if (t == null || _stopping) return;
    _stopping = true;
    _rotateTimer?.cancel();
    _clock?.cancel();
    userLocation.removeListener(_onLocation);
    try {
      while (_busy) {
        await Future<void>.delayed(const Duration(milliseconds: 50)); // attend la fin d'un changement de morceau
      }
      await _endSegment();
    } finally {
      current = null;
      _tripStart = null;
      _stopping = false;
    }
    if (t.segments.isEmpty) {
      await t.dir.delete(recursive: true).catchError((Object _) => t.dir);
    } else {
      await t.save();
      lastTrip = t;
      uploadPending(); // en arrière-plan, en Wi-Fi seulement
    }
    notifyListeners();
  }

  /// Toutes les balades filmées sur ce téléphone, la plus récente d'abord.
  Future<List<CaptureTrip>> listTrips() async {
    final root = await _root();
    final trips = <CaptureTrip>[];
    await for (final e in root.list()) {
      if (e is Directory) {
        final t = await CaptureTrip.load(e);
        if (t != null && t.segments.isNotEmpty) trips.add(t);
      }
    }
    trips.sort((a, b) => b.startedAt.compareTo(a.startedAt));
    return trips;
  }

  /// Supprime la balade du téléphone et, si elle a été envoyée, du serveur.
  Future<void> deleteTrip(CaptureTrip t) async {
    await deleteRemoteTrip(t.id, [for (final s in t.segments) if (s.uploaded) s.file]);
    if (await t.dir.exists()) await t.dir.delete(recursive: true);
    if (lastTrip?.id == t.id) lastTrip = null;
    notifyListeners();
  }

  bool _uploading = false;

  /// Envoie les morceaux pas encore envoyés, en Wi-Fi seulement (les vidéos pèsent lourd).
  /// Sans compte ou sans serveur (mode démo), les vidéos restent sur le téléphone.
  Future<void> uploadPending() async {
    if (_uploading || !canUpload) return;
    _uploading = true;
    try {
      final net = await Connectivity().checkConnectivity();
      if (!net.contains(ConnectivityResult.wifi) && !net.contains(ConnectivityResult.ethernet)) return;
      for (final t in await listTrips()) {
        if (t.id == current?.id) continue;
        var changed = false;
        for (final s in t.segments.where((s) => !s.uploaded)) {
          if (await uploadSegment(t.id, t.placeName, s, t.fileOf(s))) {
            s.uploaded = true;
            changed = true;
          } else {
            break; // réseau coupé, refus ou fichier trop gros : on reprendra plus tard
          }
        }
        if (changed) await t.save();
      }
    } catch (_) {
      // Réessayé au prochain démarrage de balade ou d'appli.
    } finally {
      _uploading = false;
    }
  }
}

final CaptureService captureService = CaptureService();
