import 'dart:math' as math;
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/services/step_detector.dart';

/// Joue un signal simulé à 50 mesures par seconde : [f] donne l'accélération (m/s²) à l'instant t (s).
/// Renvoie le détecteur et l'instant final.
({StepDetector d, DateTime end}) play(double Function(double t) f, {required double seconds, StepDetector? from, double startAt = 0}) {
  final d = from ?? StepDetector();
  final t0 = DateTime(2026, 1, 1);
  for (var i = 0; i <= seconds * 50; i++) {
    final t = startAt + i / 50;
    d.add(t0.add(Duration(milliseconds: (t * 1000).round())), f(t));
  }
  return (d: d, end: t0.add(Duration(milliseconds: ((startAt + seconds) * 1000).round())));
}

/// Marche : une bosse d'accélération à chaque pas, à [hz] pas par seconde.
double Function(double) walk(double hz, double amp) => (t) => amp * (0.5 + 0.5 * math.sin(2 * math.pi * hz * t)) + 0.05;

void main() {
  test('immobile avec un peu de bruit : aucun pas, pas de marche', () {
    final r = play((t) => 0.15 + 0.1 * math.sin(t * 40), seconds: 6);
    expect(r.d.walkingAt(r.end), isFalse);
    expect(r.d.cadenceAt(r.end), isNull);
  });

  test('marche normale (1,8 pas/s) : détectée, cadence ≈ 108 pas/min', () {
    final r = play(walk(1.8, 3), seconds: 5);
    expect(r.d.walkingAt(r.end), isTrue);
    expect(r.d.cadenceAt(r.end)!, closeTo(108, 10));
  });

  test('marche douce (amplitude faible) : détectée aussi', () {
    final r = play(walk(1.7, 1.4), seconds: 5);
    expect(r.d.walkingAt(r.end), isTrue);
    expect(r.d.cadenceAt(r.end)!, closeTo(102, 12));
  });

  test('le départ est repéré en moins de 1,5 s', () {
    final r = play(walk(1.8, 3), seconds: 1.4);
    expect(r.d.walkingAt(r.end), isTrue);
  });

  test('l’arrêt est repéré environ 1 s après le dernier pas', () {
    final walking = play(walk(1.8, 3), seconds: 5);
    // Puis immobile : à 0,5 s on est encore « en marche » (un pas peut arriver), à 1,6 s on est arrêté.
    final stopped = play((t) => 0.1, seconds: 1.6, from: walking.d, startAt: 5.02);
    expect(stopped.d.walkingAt(stopped.end), isFalse);
  });

  test('un tremblement rapide de la main (8 Hz) n’est pas de la marche', () {
    final r = play((t) => 1.2 * (0.5 + 0.5 * math.sin(2 * math.pi * 8 * t)), seconds: 5);
    expect(r.d.walkingAt(r.end), isFalse);
  });

  test('un secouement lent (0,4 Hz) n’est pas de la marche non plus', () {
    final r = play(walk(0.4, 4), seconds: 8);
    expect(r.d.walkingAt(r.end), isFalse);
  });

  test('course légère (2,6 pas/s) : reconnue avec une cadence plus élevée', () {
    final r = play(walk(2.6, 4), seconds: 5);
    expect(r.d.walkingAt(r.end), isTrue);
    expect(r.d.cadenceAt(r.end)!, closeTo(156, 15));
  });
}
