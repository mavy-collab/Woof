/// Point d'intégration pour l'API Maps (Google Directions / Places, Mapbox…).
/// Remplace [MockDirectionsService] par une implémentation HTTP et la clé API.
class Place {
  final String name, address;
  const Place(this.name, this.address);
}

class RouteStep {
  final String instruction;
  final int distanceM;
  const RouteStep(this.instruction, this.distanceM);
}

class WalkRoute {
  final Place destination;
  final int minutes, meters, crossings;
  final DateTime arrival;
  final List<RouteStep> steps;
  const WalkRoute(this.destination, this.minutes, this.meters, this.crossings,
      this.arrival, this.steps);
}

abstract class DirectionsService {
  Future<List<Place>> search(String query);
  Future<WalkRoute> walkingRoute(Place destination);
}

class MockDirectionsService implements DirectionsService {
  @override
  Future<List<Place>> search(String query) async => const [
        Place('Musée du Louvre', 'Rue de Rivoli, 75001 Paris'),
      ];

  @override
  Future<WalkRoute> walkingRoute(Place d) async => WalkRoute(
        d,
        11,
        850,
        2,
        DateTime.now().add(const Duration(minutes: 11)),
        const [
          RouteStep('puis tourne à droite, rue de Rivoli', 40),
          RouteStep('Traverse au passage piéton', 300),
        ],
      );
}

final DirectionsService directions = MockDirectionsService();
