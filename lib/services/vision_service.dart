/// Point d'intégration pour l'IA (détection de feux, passages piétons, obstacles).
/// Le traitement doit rester sur l'appareil : aucune image n'est enregistrée.
enum TrafficLight { none, red, green }

abstract class VisionService {
  Stream<TrafficLight> trafficLight();
}
