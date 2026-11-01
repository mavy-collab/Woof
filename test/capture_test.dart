import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/services/capture_service.dart';

void main() {
  test('une balade filmée se relit à l’identique (trajet GPS et état d’envoi compris)', () async {
    final dir = await Directory.systemTemp.createTemp('woof_capture_');
    addTearDown(() => dir.delete(recursive: true));

    final trip = CaptureTrip('11111111-2222-4333-8444-555555555555', 'Ouakam', DateTime.utc(2026, 10, 21, 9, 30), dir);
    trip.segments
      ..add(VideoSegment('seg_0000.mp4', DateTime.utc(2026, 10, 21, 9, 30),
          durationMs: 30000,
          track: const [TrackPoint(0, 14.69, -17.44, null), TrackPoint(1200, 14.6901, -17.4401, 90.5)],
          uploaded: true))
      ..add(VideoSegment('seg_0001.mp4', DateTime.utc(2026, 10, 21, 9, 30, 30), durationMs: 12500));
    await trip.save();

    final back = await CaptureTrip.load(dir);
    expect(back, isNotNull);
    expect(back!.id, trip.id);
    expect(back.placeName, 'Ouakam');
    expect(back.segments, hasLength(2));
    expect(back.segments.first.durationMs, 30000);
    expect(back.segments.first.track, hasLength(2));
    expect(back.segments.first.track.last.heading, 90.5);
    expect(back.segments.first.track.first.heading, isNull);
    expect(back.segments.map((s) => s.uploaded), [true, false]);
    expect(back.fullyUploaded, isFalse);
    expect(back.duration, const Duration(milliseconds: 42500));
    expect(back.fileOf(back.segments.last).path, endsWith('seg_0001.mp4'));
  });

  test('le numéro d’un morceau vient de son nom de fichier', () {
    expect(VideoSegment('seg_0003.mp4', DateTime.utc(2026)).seq, 3);
    expect(VideoSegment('seg_0012.mp4', DateTime.utc(2026)).seq, 12);
  });

  test('un dossier abîmé est ignoré au lieu de faire planter la liste', () async {
    final dir = await Directory.systemTemp.createTemp('woof_capture_bad_');
    addTearDown(() => dir.delete(recursive: true));
    await File('${dir.path}/trip.json').writeAsString('{ pas du json');
    expect(await CaptureTrip.load(dir), isNull);
  });
}
