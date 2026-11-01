/// Détecte les pas à partir de l'accélération du téléphone (sans le poids de la gravité).
///
/// Réagit beaucoup plus vite que le GPS : un pas toutes les ~0,55 s à l'allure normale, donc le départ est
/// repéré au 2e pas et l'arrêt après ~1 s sans pas. Fonction pure (le temps est fourni par l'appelant),
/// testée dans test/step_detector_test.dart.
class StepDetector {
  /// Écart minimal entre deux pas, et fenêtre de mémoire des pas récents.
  static const minGap = Duration(milliseconds: 280);
  static const _window = Duration(milliseconds: 2500);

  /// Intervalle plausible entre deux pas : 0,32 s (≈ 190 pas/min) à 0,9 s (≈ 67 pas/min).
  /// Un tremblement rapide de la main ou un secouement lent ne sont pas de la marche.
  static const _minInterval = Duration(milliseconds: 320);
  static const _maxInterval = Duration(milliseconds: 900);

  /// Au-delà de ce délai sans pas, l'utilisateur est considéré à l'arrêt.
  static const _stopAfter = Duration(milliseconds: 1100);

  /// Seuil minimal (m/s²) : sous ce niveau, c'est du bruit du capteur.
  final double floor;
  StepDetector({this.floor = 0.6});

  double _smooth = 0, _peak = 0;
  bool _armed = true;
  DateTime? _lastStep;
  final _steps = <DateTime>[];

  /// Ajoute une mesure : [magnitude] = norme de l'accélération utilisateur, en m/s².
  void add(DateTime t, double magnitude) {
    _smooth += 0.35 * (magnitude - _smooth); // lissage : écarte les vibrations rapides
    // Seuil qui suit l'énergie de la marche : une marche douce ou vigoureuse est détectée pareil.
    _peak = _smooth > _peak ? _smooth : _peak * 0.9993;
    final threshold = _peak * 0.5 > floor ? _peak * 0.5 : floor;

    if (_armed && _smooth > threshold) {
      final last = _lastStep;
      if (last == null || t.difference(last) >= minGap) {
        _steps.add(t);
        _lastStep = t;
      }
      _armed = false;
    } else if (!_armed && _smooth < threshold * 0.55) {
      _armed = true;
    }
    _steps.removeWhere((s) => t.difference(s) > _window);
  }

  /// Intervalles entre les pas récents, ceux qui sont plausibles seulement.
  List<Duration> _intervals(DateTime now) {
    final recent = _steps.where((s) => now.difference(s) <= _window).toList();
    return [
      for (var i = 1; i < recent.length; i++)
        if (recent[i].difference(recent[i - 1]) >= _minInterval && recent[i].difference(recent[i - 1]) <= _maxInterval)
          recent[i].difference(recent[i - 1]),
    ];
  }

  /// Cadence en pas par minute, ou `null` si on ne marche pas.
  double? cadenceAt(DateTime now) {
    final last = _lastStep;
    if (last == null || now.difference(last) > _stopAfter) return null;
    final iv = _intervals(now);
    if (iv.isEmpty) return null;
    final sorted = [...iv]..sort();
    final median = sorted[sorted.length ~/ 2];
    return 60000 / median.inMilliseconds;
  }

  bool walkingAt(DateTime now) => cadenceAt(now) != null;
}
