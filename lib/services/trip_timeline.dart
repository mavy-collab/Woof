import 'dart:math' as math;
import 'capture_service.dart';
import 'location_service.dart';

/// Un point du trajet filmé, daté par rapport au début de TOUTE la balade (tous morceaux confondus).
class TimelineSample {
  final int ms;
  final GeoPoint point;
  const TimelineSample(this.ms, this.point);
}

/// Relie le temps de la vidéo au trajet GPS : « où étais-je à cet instant ? » et « à quel instant étais-je ici ? ».
/// C'est ce qui permet de faire défiler la vidéo en glissant le doigt sur la carte. Fonctions pures, testées
/// dans test/trip_timeline_test.dart.
class TripTimeline {
  final List<VideoSegment> segments;
  late final List<int> _starts; // début de chaque morceau, en ms depuis le début de la balade
  late final List<TimelineSample> samples;

  TripTimeline(this.segments) {
    var offset = 0;
    final starts = <int>[];
    final all = <TimelineSample>[];
    for (final s in segments) {
      starts.add(offset);
      for (final t in s.track) {
        all.add(TimelineSample(offset + t.ms, (lat: t.lat, lng: t.lng)));
      }
      offset += s.durationMs;
    }
    _starts = starts;
    samples = all;
  }

  int get totalMs => segments.fold(0, (a, s) => a + s.durationMs);

  /// Le trajet est-il assez fourni pour être tracé sur une carte ?
  bool get hasPath => samples.length >= 2;

  List<GeoPoint> get path => [for (final s in samples) s.point];

  /// Morceau et instant (dans ce morceau) qui correspondent à [globalMs].
  ({int index, int ms}) locate(int globalMs) {
    if (segments.isEmpty) return (index: 0, ms: 0);
    final t = globalMs.clamp(0, totalMs);
    var index = 0;
    for (var i = 0; i < _starts.length; i++) {
      if (_starts[i] <= t) index = i;
    }
    return (index: index, ms: (t - _starts[index]).clamp(0, segments[index].durationMs));
  }

  /// Instant global correspondant à l'instant [ms] du morceau [index].
  int globalOf(int index, int ms) => _starts[index] + ms;

  /// Position de l'utilisateur à l'instant [globalMs] (interpolée entre deux mesures GPS).
  GeoPoint? positionAt(int globalMs) {
    if (samples.isEmpty) return null;
    if (globalMs <= samples.first.ms) return samples.first.point;
    if (globalMs >= samples.last.ms) return samples.last.point;
    for (var i = 0; i < samples.length - 1; i++) {
      final a = samples[i], b = samples[i + 1];
      if (globalMs >= a.ms && globalMs <= b.ms) {
        final span = b.ms - a.ms;
        final f = span == 0 ? 0.0 : (globalMs - a.ms) / span;
        return (
          lat: a.point.lat + (b.point.lat - a.point.lat) * f,
          lng: a.point.lng + (b.point.lng - a.point.lng) * f,
        );
      }
    }
    return samples.last.point;
  }

  /// Instant où l'utilisateur est passé le plus près de [p] ; `null` si le trajet n'en passe pas à moins de
  /// [maxMeters] mètres (on a touché la carte loin du chemin).
  int? nearestTime(GeoPoint p, {double maxMeters = 60}) {
    if (samples.length < 2) return null;
    final cosLat = math.cos(p.lat * math.pi / 180);
    // Repère local en mètres centré sur p : assez précis sur quelques centaines de mètres.
    (double, double) xy(GeoPoint q) => ((q.lng - p.lng) * 111320 * cosLat, (q.lat - p.lat) * 110540);

    var best = double.infinity;
    int? bestMs;
    for (var i = 0; i < samples.length - 1; i++) {
      final a = xy(samples[i].point), b = xy(samples[i + 1].point);
      final dx = b.$1 - a.$1, dy = b.$2 - a.$2;
      final len2 = dx * dx + dy * dy;
      final u = len2 == 0 ? 0.0 : ((-a.$1 * dx - a.$2 * dy) / len2).clamp(0.0, 1.0);
      final cx = a.$1 + dx * u, cy = a.$2 + dy * u;
      final d = math.sqrt(cx * cx + cy * cy);
      if (d < best) {
        best = d;
        bestMs = (samples[i].ms + (samples[i + 1].ms - samples[i].ms) * u).round();
      }
    }
    return best <= maxMeters ? bestMs : null;
  }
}
