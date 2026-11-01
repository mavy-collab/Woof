import 'package:flutter_test/flutter_test.dart';
import 'package:projet/services/capture_service.dart';
import 'package:projet/services/route_math.dart';
import 'package:projet/services/trip_timeline.dart';

/// Deux morceaux de 30 s : on marche vers le nord (≈ 1,4 m/s), le long de x = -17,44.
TripTimeline sample() {
  const lat0 = 14.69, step = 1.4 / 110540; // ≈ 1,4 m par seconde en degrés de latitude
  List<TrackPoint> track(double from) => [
        for (var s = 0; s <= 30; s += 5) TrackPoint(s * 1000, lat0 + (from + s) * step, -17.44, null),
      ];
  return TripTimeline([
    VideoSegment('seg_0000.mp4', DateTime.utc(2026), durationMs: 30000, track: track(0)),
    VideoSegment('seg_0001.mp4', DateTime.utc(2026), durationMs: 30000, track: track(30)),
  ]);
}

void main() {
  final tl = sample();

  test('durée totale et morceau correspondant à un instant', () {
    expect(tl.totalMs, 60000);
    expect(tl.locate(10000), (index: 0, ms: 10000));
    expect(tl.locate(45000), (index: 1, ms: 15000));
    expect(tl.locate(999999), (index: 1, ms: 30000)); // au-delà de la fin : on reste sur le dernier instant
    expect(tl.locate(-5), (index: 0, ms: 0));
    expect(tl.globalOf(1, 15000), 45000);
  });

  test('la position interpolée avance à l’allure de la marche', () {
    final a = tl.positionAt(0)!, b = tl.positionAt(20000)!;
    expect(distanceM(a, b), closeTo(28, 1.5)); // 20 s à 1,4 m/s
    // Entre deux mesures espacées de 5 s : position à mi-chemin.
    final mid = tl.positionAt(2500)!, p0 = tl.positionAt(0)!, p5 = tl.positionAt(5000)!;
    expect(distanceM(p0, mid), closeTo(distanceM(mid, p5), 0.2));
    // Avant le début et après la fin : les extrémités.
    expect(tl.positionAt(-1000), tl.samples.first.point);
    expect(tl.positionAt(10 * 60000), tl.samples.last.point);
  });

  test('toucher la carte renvoie l’instant où l’on est passé par là', () {
    final at30 = tl.positionAt(30000)!;
    // Un point à ~10 m à l’ouest du chemin : on retrouve l’instant 30 s (passage d’un morceau à l’autre).
    final touched = (lat: at30.lat, lng: at30.lng - 10 / (111320 * 0.9674));
    expect(tl.nearestTime(touched)!, closeTo(30000, 600));
    expect(tl.nearestTime(tl.positionAt(52000)!)!, closeTo(52000, 300));
  });

  test('un point trop loin du chemin ne déclenche rien', () {
    final far = (lat: 14.70, lng: -17.44); // ≈ 1 km plus au nord
    expect(tl.nearestTime(far), isNull);
    expect(tl.nearestTime(far, maxMeters: 5000), isNotNull);
  });

  test('sans trajet GPS (GPS coupé pendant la balade), rien n’est tracé et rien ne plante', () {
    final empty = TripTimeline([VideoSegment('seg_0000.mp4', DateTime.utc(2026), durationMs: 30000)]);
    expect(empty.hasPath, isFalse);
    expect(empty.positionAt(5000), isNull);
    expect(empty.nearestTime((lat: 14.69, lng: -17.44)), isNull);
    expect(empty.totalMs, 30000);
  });
}
