import 'package:flutter/material.dart';
import 'package:intl/intl.dart' show DateFormat;
import '../services/directions_service.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'guidance.dart';
import 'home.dart';

class RoutePreviewScreen extends StatelessWidget {
  final Place destination;
  const RoutePreviewScreen({super.key, required this.destination});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Stack(children: [
          Positioned.fill(
              child: CustomPaint(painter: const MapPainter(showRoute: true))),
          Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                  child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: const RoundBack(bg: Colors.white)))),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FutureBuilder<WalkRoute>(
              future: directions.walkingRoute(destination),
              builder: (context, snap) {
                final r = snap.data;
                return Container(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                  decoration: const BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.vertical(top: Radius.circular(32))),
                  child: SafeArea(
                    top: false,
                    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Center(
                          child: Container(
                              width: 44,
                              height: 5,
                              decoration: BoxDecoration(
                                  color: C.border, borderRadius: BorderRadius.circular(3)))),
                      const SizedBox(height: 20),
                      const Text('DESTINATION',
                          style: TextStyle(color: C.grey, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                      Text(destination.name, style: titleStyle),
                      const SizedBox(height: 4),
                      Text(destination.address, style: bodyGrey),
                      const SizedBox(height: 16),
                      if (r == null)
                        const Padding(
                            padding: EdgeInsets.all(24),
                            child: Center(child: CircularProgressIndicator()))
                      else ...[
                        Row(children: [
                          StatTile('${r.minutes} min', 'à pied'),
                          const SizedBox(width: 10),
                          StatTile('${r.meters} m', 'distance'),
                          const SizedBox(width: 10),
                          StatTile(DateFormat('HH:mm').format(r.arrival), 'arrivée'),
                        ]),
                        const SizedBox(height: 16),
                        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          const Icon(Icons.check, color: C.navy, size: 20),
                          const SizedBox(width: 14),
                          Expanded(
                              child: Text(
                                  'Itinéraire piéton · ${r.crossings} passages piétons · trottoirs larges',
                                  style: const TextStyle(color: C.grey, fontSize: 16))),
                        ]),
                        const SizedBox(height: 16),
                        PrimaryButton('Suivre ${appState.dogName} avec la caméra',
                            color: C.orange,
                            icon: Icons.photo_camera_outlined,
                            onTap: () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => GuidanceScreen(route: r)))),
                        Center(
                          child: TextButton(
                            onPressed: () => Navigator.maybePop(context),
                            child: const Padding(
                                padding: EdgeInsets.all(8),
                                child: Text('Voir seulement la carte',
                                    style: TextStyle(color: C.navy, fontSize: 17))),
                          ),
                        ),
                      ],
                    ]),
                  ),
                );
              },
            ),
          ),
        ]),
      );
}
