import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:video_player/video_player.dart';
import '../services/capture_service.dart';
import '../services/location_service.dart';
import '../services/plan_service.dart';
import '../services/trip_timeline.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'woof_plus.dart';

String _duration(Duration d) {
  final m = d.inMinutes, s = d.inSeconds % 60;
  return m == 0 ? '$s s' : '$m min ${s.toString().padLeft(2, '0')} s';
}

/// « Mes vidéos » : les balades que vous avez filmées. Elles sont privées : vous seul y avez accès.
class TripVideosScreen extends StatefulWidget {
  const TripVideosScreen({super.key});
  @override
  State<TripVideosScreen> createState() => _TripVideosScreenState();
}

class _TripVideosScreenState extends State<TripVideosScreen> {
  late Future<List<CaptureTrip>> _trips = captureService.listTrips();

  void _reload() => setState(() => _trips = captureService.listTrips());

  String _date(DateTime d) {
    final l = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(l.day)}/${two(l.month)}/${l.year} à ${two(l.hour)}h${two(l.minute)}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Column(children: [
              const TopBar('Mes vidéos'),
              Expanded(
                child: FutureBuilder<List<CaptureTrip>>(
                  future: _trips,
                  builder: (context, snap) {
                    if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: C.green));
                    final trips = snap.data!;
                    if (trips.isEmpty) {
                      return const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: Text(
                              'Aucune vidéo pour l’instant.\nPendant une balade, activez la caméra et touchez le bouton d’enregistrement pour filmer votre chemin.',
                              textAlign: TextAlign.center,
                              style: mutedStyle),
                        ),
                      );
                    }
                    return ListView(padding: const EdgeInsets.only(top: 8), children: [
                      const Padding(
                        padding: EdgeInsets.only(bottom: 14),
                        child: Text('Ces vidéos sont privées : vous seul pouvez les voir.', style: mutedStyle),
                      ),
                      const _UsageCard(),
                      const SizedBox(height: 14),
                      for (final t in trips)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Pressable(
                            onTap: () async {
                              await Navigator.push(
                                  context, MaterialPageRoute(builder: (_) => TripVideoPlayer(trip: t)));
                              _reload();
                            },
                            child: Container(
                              padding: const EdgeInsets.all(14),
                              decoration:
                                  BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: softShadow),
                              child: Row(children: [
                                Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(16)),
                                  child: const Icon(Icons.play_circle_outline, color: C.green, size: 32),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Text(t.placeName.isEmpty ? 'Balade' : t.placeName,
                                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5, color: C.ink)),
                                    Text(_date(t.startedAt), style: const TextStyle(fontSize: 13, color: C.grey)),
                                    Text('${_duration(t.duration)}${t.fullyUploaded ? ' · sauvegardée' : ' · sur ce téléphone'}',
                                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: C.green)),
                                  ]),
                                ),
                                const Icon(Icons.chevron_right, color: C.grey),
                              ]),
                            ),
                          ),
                        ),
                    ]);
                  },
                ),
              ),
            ]),
          ),
        ),
      );
}

/// Lit la vidéo d'une balade, liée à la carte : le point suit la vidéo, et toucher le tracé (ou glisser le
/// curseur) fait défiler la vidéo jusqu'à cet endroit. Les morceaux s'enchaînent comme un seul film.
class TripVideoPlayer extends StatefulWidget {
  final CaptureTrip trip;
  const TripVideoPlayer({super.key, required this.trip});
  @override
  State<TripVideoPlayer> createState() => _TripVideoPlayerState();
}

class _TripVideoPlayerState extends State<TripVideoPlayer> {
  late final TripTimeline _tl = TripTimeline(widget.trip.segments);
  final _map = MapController();
  VideoPlayerController? _c;
  int _i = 0;
  bool _failed = false;

  /// Position du curseur pendant qu'on le glisse (ms depuis le début) ; `null` sinon.
  double? _drag;

  List<VideoSegment> get _segs => widget.trip.segments;
  LatLng _ll(GeoPoint p) => LatLng(p.lat, p.lng);

  @override
  void initState() {
    super.initState();
    _open(0);
  }

  /// Ouvre le morceau [i] à l'instant [startMs], et le lit si [play].
  Future<void> _open(int i, {int startMs = 0, bool play = true}) async {
    final old = _c;
    _c = null;
    old?.removeListener(_onTick);
    await old?.dispose();
    if (!mounted) return;
    setState(() => _i = i);
    final c = VideoPlayerController.file(widget.trip.fileOf(_segs[i]));
    try {
      await c.initialize();
      if (startMs > 0) await c.seekTo(Duration(milliseconds: startMs));
    } catch (_) {
      await c.dispose();
      if (mounted) setState(() => _failed = true);
      return;
    }
    if (!mounted) {
      await c.dispose();
      return;
    }
    c.addListener(_onTick);
    setState(() {
      _c = c;
      _failed = false;
    });
    if (play) await c.play();
  }

  /// Quand un morceau se termine, on passe au suivant.
  bool _advancing = false;
  void _onTick() {
    final c = _c;
    if (c == null) return;
    if (mounted) setState(() {});
    final v = c.value;
    if (!_advancing && v.isInitialized && !v.isPlaying && v.position >= v.duration && _i < _segs.length - 1) {
      _advancing = true;
      _open(_i + 1).whenComplete(() => _advancing = false);
    }
  }

  /// Instant actuel, en ms depuis le début de la balade.
  int get _nowMs {
    final c = _c;
    final ms = c != null && c.value.isInitialized ? c.value.position.inMilliseconds : 0;
    return _tl.globalOf(_i, ms);
  }

  /// Va à l'instant [globalMs] de la balade, en changeant de morceau si besoin. Garde l'état lecture / pause.
  Future<void> _seekTo(int globalMs) async {
    final at = _tl.locate(globalMs);
    final playing = _c?.value.isPlaying ?? true;
    if (at.index != _i || _c == null) {
      await _open(at.index, startMs: at.ms, play: playing);
    } else {
      await _c!.seekTo(Duration(milliseconds: at.ms));
    }
  }

  void _onMapTap(LatLng p) {
    final t = _tl.nearestTime((lat: p.latitude, lng: p.longitude));
    if (t != null) {
      _seekTo(t);
    } else {
      showWoofMessage(context, 'Touchez le tracé vert pour aller à cet endroit de la vidéo.', error: false);
    }
  }

  @override
  void dispose() {
    _c?.removeListener(_onTick);
    _c?.dispose();
    _map.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Supprimer cette vidéo ?'),
        content: const Text('Elle sera effacée de ce téléphone et du serveur. C’est définitif.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    await _c?.pause();
    await captureService.deleteTrip(widget.trip);
    if (mounted) Navigator.pop(context);
  }

  Widget _mapView() {
    final rawPts = _tl.path
        .map(_ll)
        .where((p) => p.latitude >= -90 && p.latitude <= 90 && p.longitude >= -180 && p.longitude <= 180)
        .toList();
    final pts = rawPts.isEmpty ? [const LatLng(0, 0)] : rawPts;
    final here = _tl.positionAt(_drag?.round() ?? _nowMs);
    return Stack(children: [
      FlutterMap(
        mapController: _map,
        options: MapOptions(
          initialCameraFit: CameraFit.bounds(bounds: LatLngBounds.fromPoints(pts), padding: const EdgeInsets.all(48)),
          interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
          backgroundColor: C.mapBg,
          onTap: (_, p) => _onMapTap(p),
        ),
        children: [
          TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'app.woof.walk'),
          PolylineLayer(polylines: [
            Polyline(points: pts, strokeWidth: 12, color: Colors.white),
            Polyline(points: pts, strokeWidth: 7, color: C.green),
          ]),
          MarkerLayer(markers: [
            Marker(
              point: pts.last,
              width: 40,
              height: 40,
              child: Container(
                decoration: BoxDecoration(
                    color: C.green, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
                child: const Icon(Icons.flag_rounded, color: Colors.white, size: 20),
              ),
            ),
            if (here != null)
              Marker(
                point: _ll(here),
                width: 30,
                height: 30,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF2F80ED),
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 4),
                    boxShadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 6, offset: Offset(0, 2))],
                  ),
                ),
              ),
          ]),
        ],
      ),
      // Mention obligatoire de la licence des données OpenStreetMap.
      Positioned(
        left: 8,
        bottom: 6,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(8)),
          child: const Text('© contributeurs OpenStreetMap', style: TextStyle(fontSize: 10.5, color: C.ink)),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final ready = c != null && c.value.isInitialized;
    final total = _tl.totalMs;
    final now = (_drag?.round() ?? _nowMs).clamp(0, total);
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(children: [
        Column(children: [
          if (_tl.hasPath) SizedBox(height: MediaQuery.sizeOf(context).height * 0.38, child: _mapView()),
          Expanded(
            child: Center(
              child: _failed
                  ? const Padding(
                      padding: EdgeInsets.all(32),
                      child: Text('Cette vidéo ne peut pas être lue.',
                          textAlign: TextAlign.center, style: TextStyle(color: Colors.white70, fontSize: 16)),
                    )
                  : ready
                      ? Padding(
                          padding: const EdgeInsets.only(bottom: 120),
                          child: AspectRatio(aspectRatio: c.value.aspectRatio, child: VideoPlayer(c)),
                        )
                      : const CircularProgressIndicator(color: C.lime),
            ),
          ),
        ]),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              RoundIcon(Icons.arrow_back, bg: const Color(0x99174D39), fg: Colors.white, onTap: () => Navigator.pop(context)),
              RoundIcon(Icons.delete_outline, bg: const Color(0x99174D39), fg: Colors.white, onTap: _delete),
            ]),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: SafeArea(
            top: false,
            child: Container(
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.fromLTRB(8, 10, 18, 12),
              decoration: BoxDecoration(color: C.deep.withValues(alpha: 0.94), borderRadius: BorderRadius.circular(22)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Row(children: [
                  IconButton(
                    onPressed: !ready ? null : () => c.value.isPlaying ? c.pause() : c.play(),
                    icon: Icon(ready && c.value.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                        color: Colors.white, size: 34),
                  ),
                  Expanded(
                    child: SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 4,
                        activeTrackColor: C.lime,
                        inactiveTrackColor: Colors.white24,
                        thumbColor: C.lime,
                        overlayShape: SliderComponentShape.noOverlay,
                      ),
                      child: Slider(
                        value: now.toDouble(),
                        max: total <= 0 ? 1 : total.toDouble(),
                        onChanged: (v) => setState(() => _drag = v),
                        onChangeEnd: (v) async {
                          setState(() => _drag = null);
                          await _seekTo(v.round());
                        },
                      ),
                    ),
                  ),
                ]),
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                        '${_duration(Duration(milliseconds: now))} sur ${_duration(widget.trip.duration)}'
                        '${_segs.length > 1 ? ' · partie ${_i + 1}/${_segs.length}' : ''}'
                        '${_tl.hasPath ? '\nTouchez le tracé sur la carte pour aller à cet endroit.' : '\nPas de tracé GPS pour cette vidéo.'}',
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600, height: 1.35)),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Le temps de vidéo gratuit utilisé ce mois-ci (ou « sans limite » avec Woof+).
class _UsageCard extends StatelessWidget {
  const _UsageCard();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: planService,
        builder: (context, _) {
          if (planService.isPlus) {
            return Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(18)),
              child: const Row(children: [
                Icon(Icons.auto_awesome, color: C.green, size: 22),
                SizedBox(width: 12),
                Expanded(
                  child: Text('Woof+ : vidéos sans limite',
                      style: TextStyle(fontWeight: FontWeight.w800, color: C.ink, fontSize: 15)),
                ),
              ]),
            );
          }
          return FutureBuilder<int>(
            future: captureService.secondsLeft(),
            builder: (context, snap) {
              const total = PlanService.freeVideoSeconds;
              final used = (total - (snap.data ?? total)).clamp(0, total);
              return Pressable(
                onTap: () => openWoofPlus(context),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: softShadow),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(
                        child: Text('Ce mois-ci : ${used ~/ 60} min sur ${total ~/ 60} gratuites',
                            style: const TextStyle(fontWeight: FontWeight.w800, color: C.ink, fontSize: 15)),
                      ),
                      const Text('Woof+', style: TextStyle(fontWeight: FontWeight.w800, color: C.green, fontSize: 14)),
                      const Icon(Icons.chevron_right, color: C.green, size: 20),
                    ]),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(value: used / total, minHeight: 6, color: C.green, backgroundColor: C.line),
                    ),
                  ]),
                ),
              );
            },
          );
        },
      );
}
