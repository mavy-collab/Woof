import 'package:flutter/material.dart';
import '../config.dart';
import '../services/directions_service.dart';
import '../services/location_service.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/real_map.dart';
import 'guidance.dart';

/// Écran 3 : aperçu de l'itinéraire à pied.
class ItineraryScreen extends StatefulWidget {
  final Place place;
  const ItineraryScreen({super.key, required this.place});
  @override
  State<ItineraryScreen> createState() => _ItineraryScreenState();
}

class _ItineraryScreenState extends State<ItineraryScreen> {
  /// Le lieu, enrichi du tracé réel dès que l'API l'a calculé.
  late Place place = widget.place;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (Config.hasRealMaps) userLocation.startTracking();
    _loadRoute();
  }

  @override
  void dispose() {
    userLocation.stopTracking();
    super.dispose();
  }

  Future<void> _loadRoute() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final r = await directions.route(widget.place);
      if (!mounted) return;
      setState(() {
        if (r != null) place = widget.place.withRoute(r);
        _loading = false;
      });
    } on DirectionsFailure catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24),
              child: TopBar('Votre itinéraire', action: 'Modifier'),
            ),
            Expanded(
              flex: 6,
              child: Stack(children: [
                Positioned.fill(child: TripMap(place: place)),
                if (_loading) const Positioned.fill(child: Center(child: CircularProgressIndicator(color: C.green))),
                Positioned(
                  left: 16,
                  top: 14,
                  child: ListenableBuilder(
                    listenable: appState,
                    builder: (_, _) => Pill('À PIED AVEC VOTRE COMPAGNON',
                        icon: Icons.directions_walk, bg: Colors.white),
                  ),
                ),
                Positioned(
                  right: 16,
                  bottom: 24,
                  child: RoundIcon(Icons.gps_fixed, fg: C.green, size: 50, onTap: () {}),
                ),
              ]),
            ),
            Expanded(
              flex: 5,
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FadeSlideIn(child: Text(place.name, style: titleStyle.copyWith(fontSize: 29))),
                  const SizedBox(height: 4),
                  Text(place.address, style: mutedStyle),
                  const SizedBox(height: 18),
                  Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                    const Icon(Icons.directions_walk, color: C.green, size: 28),
                    const SizedBox(width: 6),
                    Text('${place.minutes} min',
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w800, color: C.ink, letterSpacing: -0.5)),
                    const SizedBox(width: 18),
                    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${place.km.toString().replaceAll('.', ',')} km',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.ink)),
                      const Text('à votre rythme', style: TextStyle(fontSize: 12.5, color: C.grey)),
                    ]),
                    const Spacer(),
                    const Pill('À pied'),
                  ]),
                  const SizedBox(height: 16),
                  Row(children: [
                    Icon(_error == null ? Icons.alt_route : Icons.error_outline,
                        color: _error == null ? C.green : C.grey, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                          _error ?? (place.route != null ? 'Itinéraire piéton calculé' : "Itinéraire piéton via la rue de l'Odéon"),
                          style: TextStyle(fontSize: 15, color: _error == null ? C.green : C.grey)),
                    ),
                    if (_error != null)
                      TextButton(onPressed: _loadRoute, child: const Text('Réessayer')),
                  ]),
                  const SizedBox(height: 16),
                  const WarningCard('Levez les yeux, restez attentif.'),
                ]),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
              child: Column(children: [
                ListenableBuilder(
                  listenable: appState,
                  builder: (_, _) => WoofButton('Démarrer la démo avec votre compagnon',
                      icon: Icons.play_arrow_outlined,
                      // TODO: demander la permission caméra avant d'ouvrir le mode AR
                      onTap: () => go(context, GuidanceScreen(place: place), name: 'guidance')),
                ),
                const SizedBox(height: 10),
                const Footnote('Caméra requise en mode AR • guidage simulé'),
              ]),
            ),
          ]),
        ),
      );
}
