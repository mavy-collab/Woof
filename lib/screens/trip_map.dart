import 'package:flutter/material.dart';
import '../services/directions_service.dart';
import '../services/trip_sim.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';
import '../widgets/real_map.dart';

/// Écran 5 : le trajet en cours, vu sur la carte.
class TripMapScreen extends StatelessWidget {
  final TripSim sim;
  final Place place;
  const TripMapScreen({super.key, required this.sim, required this.place});

  String _km(double v) => v.toStringAsFixed(1).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) => Scaffold(
        body: ListenableBuilder(
          listenable: Listenable.merge([sim, appState]),
          builder: (context, _) {
            final dog = appState.dog;
            return Column(children: [
              Expanded(
                flex: 11,
                child: Stack(children: [
                  Positioned.fill(child: TripMap(place: place, progress: sim.progress, youLabel: 'Vous et votre compagnon')),
                  SafeArea(
                    bottom: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                      child: Column(children: [
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          RoundIcon(Icons.arrow_back, onTap: () => Navigator.maybePop(context)),
                          Pill(sim.live ? 'VUE CARTE' : 'DÉMO · VUE CARTE', dot: true, bg: Colors.white),
                          RoundIcon(Icons.explore_outlined, onTap: () {}),
                        ]),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
                          decoration: BoxDecoration(color: C.deep, borderRadius: BorderRadius.circular(22)),
                          child: Row(children: [
                            Icon(switch (sim.turnDir) { 1 => Icons.turn_right, -1 => Icons.turn_left, _ => Icons.arrow_upward },
                                color: Colors.white, size: 36),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                Text(
                                    sim.live
                                        ? '${sim.turnLabel} · ${sim.metersLeft} m'
                                        : (sim.turnRight ? 'À droite dans 80 m' : 'Tout droit dans 120 m'),
                                    style: const TextStyle(
                                        color: Colors.white, fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -0.3)),
                                if (!sim.live)
                                  const Text('Rue de Médicis', style: TextStyle(color: Color(0xFFCFE0D2), fontSize: 14)),
                              ]),
                            ),
                          ]),
                        ),
                      ]),
                    ),
                  ),
                  Positioned(right: 16, bottom: 16, child: RoundIcon(Icons.gps_fixed, fg: C.green, size: 50, onTap: () {})),
                ]),
              ),
              Expanded(
                flex: 12,
                child: SafeArea(
                  top: false,
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
                    child: Column(children: [
                      Row(children: [
                        Container(
                          width: 54,
                          height: 54,
                          decoration: const BoxDecoration(color: C.tint, shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: Dog(dog, size: 44, headOnly: true),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(place.name,
                                style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: C.ink)),
                            Text('${place.address.split(' · ').first} · votre compagnon vous accompagne',
                                style: mutedStyle.copyWith(fontSize: 13.5)),
                          ]),
                        ),
                      ]),
                      const SizedBox(height: 16),
                      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                        Text('${sim.minutesLeft} min',
                            style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w800, color: C.ink, letterSpacing: -0.8)),
                        const Spacer(),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text('${sim.metersLeft} m restants',
                              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: C.green)),
                        ),
                      ]),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: sim.progress,
                          minHeight: 7,
                          backgroundColor: C.line,
                          color: C.green,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Text('${sim.doneMeters} m parcourus', style: mutedStyle.copyWith(fontSize: 13)),
                        Text('sur ${_km(place.km)} km', style: mutedStyle.copyWith(fontSize: 13)),
                      ]),
                      const SizedBox(height: 16),
                      WoofButton('Revenir à la caméra',
                          icon: Icons.center_focus_strong_outlined, onTap: () => Navigator.maybePop(context)),
                      Pressable(
                        onTap: () => Navigator.popUntil(context, (r) => r.settings.name == 'itinerary'),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(vertical: 14),
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Icon(Icons.crop_square, size: 18, color: C.ink),
                            SizedBox(width: 8),
                            Text('Terminer le trajet',
                                style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600, color: C.ink)),
                          ]),
                        ),
                      ),
                      Footnote(sim.live
                          ? 'Position GPS réelle • restez attentif autour de vous'
                          : 'Position simulée • restez attentif autour de vous'),
                    ]),
                  ),
                ),
              ),
            ]);
          },
        ),
      );
}
