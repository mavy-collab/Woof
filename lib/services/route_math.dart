import 'dart:math' as math;
import 'location_service.dart';

/// Calculs géométriques sur un tracé : où est l'utilisateur sur la route, où placer le chien devant lui.
/// Fonctions pures (testées dans test/route_math_test.dart).

const _earth = 6371000.0;
double _rad(double d) => d * math.pi / 180;
double _deg(double r) => r * 180 / math.pi;

/// Distance à vol d'oiseau en mètres.
double distanceM(GeoPoint a, GeoPoint b) {
  final dLat = _rad(b.lat - a.lat), dLng = _rad(b.lng - a.lng);
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(_rad(a.lat)) * math.cos(_rad(b.lat)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * _earth * math.asin(math.sqrt(h));
}

/// Cap de [a] vers [b], en degrés (0 = nord, 90 = est).
double bearingDeg(GeoPoint a, GeoPoint b) {
  final dLng = _rad(b.lng - a.lng);
  final y = math.sin(dLng) * math.cos(_rad(b.lat));
  final x = math.cos(_rad(a.lat)) * math.sin(_rad(b.lat)) - math.sin(_rad(a.lat)) * math.cos(_rad(b.lat)) * math.cos(dLng);
  return (_deg(math.atan2(y, x)) + 360) % 360;
}

/// Écart d'angle ramené entre -180 et 180 (positif = à droite).
double angleDiff(double target, double from) {
  var d = (target - from) % 360;
  if (d > 180) d -= 360;
  if (d < -180) d += 360;
  return d;
}

double routeLength(List<GeoPoint> pts) {
  var sum = 0.0;
  for (var i = 0; i < pts.length - 1; i++) {
    sum += distanceM(pts[i], pts[i + 1]);
  }
  return sum;
}

/// Position de l'utilisateur projetée sur le tracé.
class RoutePosition {
  /// Distance parcourue le long du tracé jusqu'au point le plus proche.
  final double along;

  /// Distance entre l'utilisateur et le tracé (écart de route).
  final double offRoute;
  const RoutePosition(this.along, this.offRoute);
}

RoutePosition projectOnRoute(List<GeoPoint> pts, GeoPoint p) {
  if (pts.length < 2) return const RoutePosition(0, 0);
  final cosLat = math.cos(_rad(p.lat));
  // Repère local en mètres centré sur p : assez précis sur quelques kilomètres.
  (double, double) xy(GeoPoint q) => (_rad(q.lng - p.lng) * _earth * cosLat, _rad(q.lat - p.lat) * _earth);

  var best = double.infinity, bestAlong = 0.0, walked = 0.0;
  for (var i = 0; i < pts.length - 1; i++) {
    final a = xy(pts[i]), b = xy(pts[i + 1]);
    final dx = b.$1 - a.$1, dy = b.$2 - a.$2;
    final len2 = dx * dx + dy * dy;
    final t = len2 == 0 ? 0.0 : ((-a.$1 * dx - a.$2 * dy) / len2).clamp(0.0, 1.0);
    final cx = a.$1 + dx * t, cy = a.$2 + dy * t;
    final dist = math.sqrt(cx * cx + cy * cy);
    final segLen = math.sqrt(len2);
    if (dist < best) {
      best = dist;
      bestAlong = walked + segLen * t;
    }
    walked += segLen;
  }
  return RoutePosition(bestAlong, best);
}

/// Point situé à [d] mètres du début du tracé.
GeoPoint pointAtDistance(List<GeoPoint> pts, double d) {
  if (pts.isEmpty) return defaultStart;
  var left = d.clamp(0.0, double.infinity);
  for (var i = 0; i < pts.length - 1; i++) {
    final seg = distanceM(pts[i], pts[i + 1]);
    if (left <= seg) {
      final t = seg == 0 ? 0.0 : left / seg;
      return (
        lat: pts[i].lat + (pts[i + 1].lat - pts[i].lat) * t,
        lng: pts[i].lng + (pts[i + 1].lng - pts[i].lng) * t,
      );
    }
    left -= seg;
  }
  return pts.last;
}
