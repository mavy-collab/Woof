import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/services/directions_service.dart';
import 'package:projet/services/location_service.dart';
import 'package:projet/services/motion_service.dart';
import 'package:projet/services/trip_sim.dart';

/// Le chien du plan suit la marche : il part et s'arrête avec les pas de l'utilisateur.
void main() {
  late DateTime clock;

  /// Joue [seconds] secondes de marche à [hz] pas par seconde, en avançant l'horloge.
  void walkFor(double seconds, double hz) {
    final end = clock.add(Duration(milliseconds: (seconds * 1000).round()));
    final t0 = clock;
    for (var i = 0; i < seconds * 50; i++) {
      final t = i / 50;
      userMotion.feed(t0.add(Duration(milliseconds: (t * 1000).round())), 3 * (0.5 + 0.5 * math.sin(2 * math.pi * hz * t)));
    }
    clock = end;
  }

  setUp(() {
    clock = DateTime(2026, 1, 1, 12);
    userMotion.clock = () => clock;
    userMotion.reset(); // pas de capteur dans les tests : on injecte les mesures avec feed()
    userLocation.real = true;
    userLocation.point = (lat: 14.69, lng: -17.44);
  });
  tearDown(() => userMotion.reset());

  Place placeWithRoute() => const Place('Ouakam', 'Dakar', 5, PlaceKind.place, '').withRoute(const WalkRoute(
      [(lat: 14.69, lng: -17.44), (lat: 14.72, lng: -17.44)], 3300, 2400));

  testWidgets('le chien démarre avec les pas et s’arrête quand ils cessent', (t) async {
    final sim = TripSim(placeWithRoute(), live: true);
    await t.pump(const Duration(milliseconds: 500));
    expect(sim.moving, isFalse); // personne ne marche encore

    walkFor(2.5, 1.8);
    await t.pump(const Duration(milliseconds: 500));
    expect(sim.moving, isTrue);

    clock = clock.add(const Duration(milliseconds: 1500)); // plus aucun pas pendant 1,5 s
    await t.pump(const Duration(milliseconds: 500));
    expect(sim.moving, isFalse);
    sim.dispose();
  });
}
