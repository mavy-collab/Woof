import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../config.dart';
import '../services/directions_service.dart';
import '../services/location_service.dart';
import '../theme.dart';
import 'map_art.dart';
import 'osm_map.dart';

/// Carte du trajet : vraie carte Google avec le tracé quand l'itinéraire est connu,
/// sinon la carte illustrée (mode démo, sans clé Maps).
class TripMap extends StatelessWidget {
  final Place place;
  final double progress;
  final String youLabel;
  const TripMap({super.key, required this.place, this.progress = 0, this.youLabel = 'Vous êtes ici'});

  @override
  Widget build(BuildContext context) {
    final route = place.route;
    if (!Config.hasRealMaps || route == null || route.points.length < 2) {
      return MapArt(progress: progress, youLabel: youLabel);
    }
    // Position GPS réelle si elle est connue, sinon avancée simulée le long du tracé.
    return ListenableBuilder(
      listenable: userLocation,
      builder: (context, _) {
        final you = userLocation.real ? userLocation.point : route.pointAt(progress);
        return Config.useOsm
            ? OsmMap(place: place, route: route, you: you)
            : _RealMap(place: place, route: route, you: you, youLabel: youLabel);
      },
    );
  }
}

LatLng _ll(GeoPoint p) => LatLng(p.lat, p.lng);

class _RealMap extends StatefulWidget {
  final Place place;
  final WalkRoute route;
  final GeoPoint you;
  final String youLabel;
  const _RealMap({required this.place, required this.route, required this.you, required this.youLabel});

  @override
  State<_RealMap> createState() => _RealMapState();
}

class _RealMapState extends State<_RealMap> {
  GoogleMapController? _controller;

  LatLngBounds get _bounds {
    final pts = widget.route.points;
    var south = pts.first.lat, north = pts.first.lat, west = pts.first.lng, east = pts.first.lng;
    for (final p in pts) {
      if (p.lat < south) south = p.lat;
      if (p.lat > north) north = p.lat;
      if (p.lng < west) west = p.lng;
      if (p.lng > east) east = p.lng;
    }
    return LatLngBounds(southwest: LatLng(south, west), northeast: LatLng(north, east));
  }

  void _fit() => _controller?.animateCamera(CameraUpdate.newLatLngBounds(_bounds, 70));

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.route;
    final you = widget.you;
    return GoogleMap(
      initialCameraPosition: CameraPosition(target: _ll(r.points.first), zoom: 15),
      onMapCreated: (c) {
        _controller = c;
        // Laisse la carte se dimensionner avant de cadrer le trajet.
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) _fit();
        });
      },
      polylines: {
        Polyline(polylineId: const PolylineId('route'), points: r.points.map(_ll).toList(), color: C.green, width: 7),
      },
      markers: {
        Marker(
          markerId: const MarkerId('you'),
          position: _ll(you),
          infoWindow: InfoWindow(title: widget.youLabel),
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
        ),
        Marker(
          markerId: const MarkerId('dest'),
          position: _ll(r.points.last),
          infoWindow: InfoWindow(title: widget.place.name),
        ),
      },
      myLocationButtonEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      compassEnabled: false,
    );
  }
}
