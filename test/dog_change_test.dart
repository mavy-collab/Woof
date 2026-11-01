import 'package:flutter_test/flutter_test.dart';
import 'package:projet/services/dog_change.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2026, 5, 10, 12);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('le premier changement est libre', () async {
    expect(await dogChangeWait(now), isNull);
  });

  test('après un changement : 7 jours d’attente, puis c’est libre', () async {
    await markDogChanged(now);
    expect(await dogChangeWait(now.add(const Duration(days: 2))), const Duration(days: 5));
    expect(await dogChangeWait(now.add(const Duration(days: 7))), isNull);
  });

  test('le texte d’attente', () {
    expect(dogChangeWaitText(const Duration(days: 7)), '7 jours');
    expect(dogChangeWaitText(const Duration(days: 1)), '1 jour');
    expect(dogChangeWaitText(const Duration(hours: 5)), '5 heures');
    expect(dogChangeWaitText(const Duration(minutes: 10)), '1 heure');
  });
}
