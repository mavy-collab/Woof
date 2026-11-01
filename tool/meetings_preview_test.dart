// ignore_for_file: invalid_use_of_visible_for_testing_member
// Aperçu de « Mes rencontres » avec des rencontres d'exemple : flutter test tool/meetings_preview_test.dart --update-goldens
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/screens/meetings.dart';
import 'package:projet/services/meeting_log.dart';
import 'package:projet/services/plan_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  for (final plus in [true, false]) {
    testWidgets('mes rencontres ${plus ? 'Woof+' : 'gratuit'}', (t) async {
      SharedPreferences.setMockInitialValues({});
      t.view.physicalSize = const Size(900, 3600);
      t.view.devicePixelRatio = 2.0;
      addTearDown(t.view.reset);
      planService.setForTest(plus: plus);
      meetingLog.reset();
      final now = DateTime.now();
      const names = ['Milo', 'Luna', 'Oscar', 'Nougat'];
      for (var i = 0; i < 9; i++) {
        await meetingLog.record(
            dog: 'Ani$i', companion: names[i % 4], place: i % 3 == 0 ? 'Ouakam' : 'Yoff', at: now.subtract(Duration(hours: i * 7)));
      }
      await t.pumpWidget(const MaterialApp(home: MeetingsScreen()));
      await t.pump(const Duration(seconds: 2));
      expect(tester(t), isNull); // aucune exception de mise en page
      await expectLater(find.byType(MeetingsScreen), matchesGoldenFile('../build/meetings_${plus ? 'plus' : 'free'}.png'));
    });
  }
}

Object? tester(WidgetTester t) => t.takeException();
