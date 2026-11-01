import 'dart:io';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;
import '../config.dart';
import 'backend.dart';
import 'capture_service.dart';

/// Envoi des vidéos vers Supabase (bucket privé `route-videos` + table `capture_videos`).
/// Voir supabase/capture_video.sql pour la création et les règles de sécurité.

bool get canUpload => Config.hasBackend && backend.currentUser != null;

/// Limite de taille d'un fichier envoyé (celle du bucket, et de l'offre gratuite de Supabase).
const maxUploadBytes = 50 * 1024 * 1024;

/// Envoie un morceau de vidéo et enregistre son trajet GPS. `false` si l'envoi a échoué.
Future<bool> uploadSegment(String tripId, String placeName, VideoSegment s, File file) async {
  try {
    if (await file.length() > maxUploadBytes) return false; // trop lourd pour le serveur
    final client = sb.Supabase.instance.client;
    final uid = backend.currentUser!.id;
    final path = '$uid/$tripId/${s.file}';
    await client.storage
        .from('route-videos')
        .upload(path, file, fileOptions: const sb.FileOptions(contentType: 'video/mp4', upsert: true));
    await client.from('capture_videos').upsert({
      'trip_id': tripId,
      'seq': s.seq,
      'place_name': placeName,
      'started_at': s.startedAt.toUtc().toIso8601String(),
      'duration_ms': s.durationMs,
      'track': [for (final p in s.track) p.toJson()],
      'storage_path': path,
    }, onConflict: 'trip_id,seq');
    return true;
  } catch (_) {
    return false;
  }
}

/// Supprime du serveur les vidéos d'une balade (fichiers et lignes).
Future<void> deleteRemoteTrip(String tripId, List<String> files) async {
  if (!canUpload || files.isEmpty) return;
  try {
    final client = sb.Supabase.instance.client;
    final uid = backend.currentUser!.id;
    await client.storage.from('route-videos').remove([for (final f in files) '$uid/$tripId/$f']);
    await client.from('capture_videos').delete().eq('trip_id', tripId);
  } catch (_) {
    // Si le serveur est injoignable, la suppression locale a quand même lieu.
  }
}
