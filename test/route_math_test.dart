import 'package:flutter_test/flutter_test.dart';
import 'package:projet/services/route_math.dart';

void main() {
  // Tracé : 100 m vers le nord, puis 100 m vers l'est, vers (14.69, -17.44).
  const o = (lat: 14.69, lng: -17.44);
  final north = (lat: o.lat + 100 / 111195, lng: o.lng);
  final east = (lat: north.lat, lng: north.lng + 100 / (111195 * 0.9674));
  final route = [o, north, east];

  test('distance et cap', () {
    expect(distanceM(o, north), closeTo(100, 1));
    expect(bearingDeg(o, north), closeTo(0, 0.5));
    expect(bearingDeg(north, east), closeTo(90, 0.5));
  });

  test('écart d’angle : positif à droite, négatif à gauche, passage par le nord', () {
    expect(angleDiff(90, 0), 90);
    expect(angleDiff(350, 10), -20);
    expect(angleDiff(10, 350), 20);
  });

  test('projection sur le tracé', () {
    final start = projectOnRoute(route, o);
    expect(start.along, closeTo(0, 0.5));
    final mid = projectOnRoute(route, (lat: o.lat + 50 / 111195, lng: o.lng));
    expect(mid.along, closeTo(50, 1));
    // 20 m à l'ouest du premier tronçon : même avancée, écart de route de 20 m.
    final off = projectOnRoute(route, (lat: o.lat + 50 / 111195, lng: o.lng - 20 / (111195 * 0.9674)));
    expect(off.along, closeTo(50, 1));
    expect(off.offRoute, closeTo(20, 1));
    final end = projectOnRoute(route, east);
    expect(end.along, closeTo(200, 2));
  });

  test('point à une distance donnée, et longueur du tracé', () {
    expect(routeLength(route), closeTo(200, 2));
    final p = pointAtDistance(route, 150);
    expect(distanceM(p, east), closeTo(50, 2));
    expect(pointAtDistance(route, 999).lat, east.lat);
  });
}
