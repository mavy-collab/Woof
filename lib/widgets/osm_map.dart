import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/directions_service.dart';
import '../theme.dart';

/// Carte OpenStreetMap avec le tracé, la destination et la position le long du trajet.
class OsmMap extends StatelessWidget {
  final Place place;
  final WalkRoute route;
  final GeoPoint you;
  const OsmMap({super.key, required this.place, required this.route, required this.you});

  LatLng _ll(GeoPoint p) => LatLng(p.lat, p.lng);

  @override
  Widget build(BuildContext context) {
    final points = route.points
        .map(_ll)
        .where((p) => p.latitude >= -90 && p.latitude <= 90 && p.longitude >= -180 && p.longitude <= 180)
        .toList();
    final safePoints = points.isEmpty ? [const LatLng(0, 0)] : points;
    final you = _ll(this.you);
    return FlutterMap(
      options: MapOptions(
        initialCameraFit: CameraFit.bounds(bounds: LatLngBounds.fromPoints(safePoints), padding: const EdgeInsets.all(60)),
        interactionOptions: const InteractionOptions(flags: InteractiveFlag.all & ~InteractiveFlag.rotate),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'app.woof.walk',
        ),
        PolylineLayer(polylines: [Polyline(points: safePoints, strokeWidth: 7, color: C.green)]),
        MarkerLayer(markers: [
          Marker(
            point: safePoints.last,
            width: 44,
            height: 44,
            child: Container(
              decoration: const BoxDecoration(color: C.green, shape: BoxShape.circle),
              child: const Icon(Icons.flag_outlined, color: Colors.white, size: 24),
            ),
          ),
          Marker(
            point: you,
            width: 26,
            height: 26,
            child: Container(
              decoration: BoxDecoration(
                color: C.deep,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 4),
              ),
            ),
          ),
        ]),
        // Mention obligatoire de la licence des données OpenStreetMap.
        const RichAttributionWidget(
          alignment: AttributionAlignment.bottomLeft,
          attributions: [TextSourceAttribution('© contributeurs OpenStreetMap')],
        ),
      ],
    );
  }
}
