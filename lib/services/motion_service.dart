import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';
import 'step_detector.dart';

/// Marche de l'utilisateur, lue sur l'accéléromètre du téléphone (aucune autorisation nécessaire).
/// Plus réactif que le GPS pour savoir si l'utilisateur marche, et donne son allure.
class UserMotion extends ChangeNotifier {
  StepDetector _detector = StepDetector();
  StreamSubscription<UserAccelerometerEvent>? _sub;
  bool _walking = false;

  /// Vrai dès que le capteur a envoyé une mesure ; sinon on se rabat sur le GPS.
  bool available = false;


  void start() {
    if (_sub != null) return;
    _detector = StepDetector();
    _walking = false;
    try {
      _sub = userAccelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen(
        _onEvent,
        onError: (_) => available = false, // pas de capteur : le GPS prend le relais
      );
    } catch (_) {
      available = false;
    }
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
    available = false;
    _walking = false;
  }

  /// Horloge utilisée pour juger « marche / arrêt » (remplaçable dans les tests).
  @visibleForTesting
  DateTime Function() clock = DateTime.now;

  /// Repart de zéro sans toucher au capteur (tests).
  @visibleForTesting
  void reset() {
    _detector = StepDetector();
    _walking = false;
    available = false;
  }

  /// Injecte une mesure (tests, sans capteur réel).
  @visibleForTesting
  void feed(DateTime t, double magnitude) {
    available = true;
    _detector.add(t, magnitude);
  }

  void _onEvent(UserAccelerometerEvent e) {
    available = true;
    _detector.add(clock(), math.sqrt(e.x * e.x + e.y * e.y + e.z * e.z));
    final w = walking;
    if (w != _walking) {
      _walking = w;
      notifyListeners();
    }
  }

  /// L'utilisateur marche en ce moment (démarre au 2e pas, retombe ~1 s après le dernier).
  bool get walking => available && _detector.walkingAt(clock());
}

final UserMotion userMotion = UserMotion();
