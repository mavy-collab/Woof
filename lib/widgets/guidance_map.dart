import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/directions_service.dart';
import '../services/location_service.dart';
import '../services/route_math.dart';
import '../services/trip_sim.dart';
import '../state.dart';
import '../theme.dart';
import 'common.dart';
import 'dog.dart';

/// Le vrai plan du guidage : la carte suit l'utilisateur, le trajet est tracé, et le compagnon choisi
/// marche devant lui sur le chemin (traces de pattes à l'appui). Il avance quand l'utilisateur avance
/// et reste immobile quand il s'arrête.
class GuidanceMap extends StatefulWidget {
  final Place place;
  final TripSim sim;
  final Companion companion;

  /// `false` : pas de fond de carte (aperçus et tests, sans réseau).
  final bool showTiles;
  const GuidanceMap({super.key, required this.place, required this.sim, required this.companion, this.showTiles = true});

  @override
  State<GuidanceMap> createState() => _GuidanceMapState();
}

class _GuidanceMapState extends State<GuidanceMap> {
  /// Distance à laquelle le chien marche devant l'utilisateur, sur le chemin.
  static const _lead = 70.0;
  static const _zoom = 18.0;

  final _map = MapController();
  bool _ready = false, _following = true;

  WalkRoute get _route => widget.place.route!;

  /// Position de l'utilisateur : le GPS réel, ou l'avancée simulée le long du tracé.
  GeoPoint get _you => widget.sim.live ? userLocation.point : _route.pointAt(widget.sim.progress);

  LatLng _ll(GeoPoint p) => LatLng(p.lat, p.lng);

  @override
  void initState() {
    super.initState();
    userLocation.addListener(_follow);
    widget.sim.addListener(_follow);
  }

  @override
  void dispose() {
    userLocation.removeListener(_follow);
    widget.sim.removeListener(_follow);
    _map.dispose();
    super.dispose();
  }

  /// La carte reste centrée sur l'utilisateur, tant qu'il n'a pas déplacé la carte lui-même.
  void _follow() {
    if (_ready && _following) _map.move(_ll(_you), _map.camera.zoom);
  }

  @override
  Widget build(BuildContext context) {
    final pts = _route.points;
    return Stack(children: [
      ListenableBuilder(
        listenable: Listenable.merge([userLocation, widget.sim]),
        builder: (context, _) {
          final you = _you;
          final along = projectOnRoute(pts, you).along;
          final dogAt = pointAtDistance(pts, along + _lead);
          // Trois traces de pattes entre l'utilisateur et le chien, tournées dans le sens de la marche.
          final paws = [
            for (final (d, alpha) in [(24.0, 0.95), (36.0, 0.75), (48.0, 0.55)])
              (
                pointAtDistance(pts, along + d),
                bearingDeg(pointAtDistance(pts, along + d - 1.5), pointAtDistance(pts, along + d + 1.5)),
                alpha,
              ),
          ];
          return FlutterMap(
            mapController: _map,
            options: MapOptions(
              initialCenter: _ll(you),
              initialZoom: _zoom,
              minZoom: 5,
              maxZoom: 19,
              backgroundColor: C.mapBg,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
              onMapReady: () => _ready = true,
              onPositionChanged: (camera, hasGesture) {
                if (hasGesture && _following) setState(() => _following = false);
              },
            ),
            children: [
              if (widget.showTiles)
                TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', userAgentPackageName: 'app.woof.walk'),
              PolylineLayer(polylines: [
                Polyline(points: pts.map(_ll).toList(), strokeWidth: 13, color: Colors.white),
                Polyline(points: pts.map(_ll).toList(), strokeWidth: 8, color: C.green),
              ]),
              MarkerLayer(markers: [
                for (final (p, angle, alpha) in paws)
                  Marker(
                    point: _ll(p),
                    width: 22,
                    height: 22,
                    child: Transform.rotate(
                      angle: angle * math.pi / 180,
                      child: Icon(Icons.pets, size: 17, color: Colors.white.withValues(alpha: alpha)),
                    ),
                  ),
                Marker(
                  point: _ll(pts.last),
                  width: 48,
                  height: 48,
                  child: Container(
                    decoration: BoxDecoration(
                      color: C.green,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 3),
                      boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 8, offset: Offset(0, 3))],
                    ),
                    child: const Icon(Icons.flag_rounded, color: Colors.white, size: 24),
                  ),
                ),
                Marker(
                  point: _ll(you),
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
                Marker(
                  point: _ll(dogAt),
                  width: 120,
                  height: 120,
                  child: _DogBadge(companion: widget.companion, moving: widget.sim.moving),
                ),
              ]),
            ],
          );
        },
      ),
      // Mention obligatoire de la licence des données OpenStreetMap, au-dessus de la barre du bas.
      if (widget.showTiles)
        Positioned(
          left: 20,
          bottom: 104 + MediaQuery.paddingOf(context).bottom,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(8)),
            child: const Text('© contributeurs OpenStreetMap', style: TextStyle(fontSize: 10.5, color: C.ink)),
          ),
        ),
      // Si l'utilisateur a déplacé la carte : un bouton pour revenir sur lui.
      if (!_following)
        Align(
          alignment: const Alignment(0.92, 0.5),
          child: RoundIcon(Icons.my_location, size: 50, fg: C.green, onTap: () {
            setState(() => _following = true);
            _map.move(_ll(_you), _zoom);
          }),
        ),
    ]);
  }
}

/// Le compagnon sur la carte : sa tête dans une pastille ronde, entourée d'un halo citron.
/// Il rebondit et le halo pulse quand l'utilisateur marche ; à l'arrêt, il reste immobile.
class _DogBadge extends StatefulWidget {
  final Companion companion;
  final bool moving;
  const _DogBadge({required this.companion, required this.moving});

  @override
  State<_DogBadge> createState() => _DogBadgeState();
}

class _DogBadgeState extends State<_DogBadge> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  @override
  void initState() {
    super.initState();
    if (widget.moving) _c.repeat();
  }

  @override
  void didUpdateWidget(_DogBadge old) {
    super.didUpdateWidget(old);
    if (widget.moving && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.moving && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final t = _c.value;
          final bob = widget.moving ? -5 * math.sin(t * math.pi).abs() : 0.0;
          final haloSize = widget.moving ? 84 + 30 * t : 90.0;
          final haloAlpha = widget.moving ? 0.5 * (1 - t) : 0.4;
          return Stack(alignment: Alignment.center, children: [
            Container(
              width: haloSize,
              height: haloSize,
              decoration: BoxDecoration(shape: BoxShape.circle, color: C.lime.withValues(alpha: haloAlpha)),
            ),
            Transform.translate(
              offset: Offset(0, bob),
              child: Container(
                width: 74,
                height: 74,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: C.lime, width: 4),
                  boxShadow: const [BoxShadow(color: Color(0x44000000), blurRadius: 12, offset: Offset(0, 5))],
                ),
                child: ClipOval(child: Center(child: Dog(widget.companion, size: 62, headOnly: true))),
              ),
            ),
          ]);
        },
      );
}
