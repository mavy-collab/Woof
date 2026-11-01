import 'dart:async';
import 'package:flutter/material.dart';
import '../config.dart';
import '../services/backend.dart';
import '../services/location_service.dart';
import '../widgets/camera_view.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/account.dart';
import '../widgets/common.dart';
import 'routes.dart';

/// « Prêts pour le premier pas ? » : localisation (nécessaire) et caméra (facultative).
class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});
  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  bool _busy = false;

  /// La localisation est demandée pour de vrai ; la caméra reste à brancher (TODO: permission_handler).
  Future<void> _finish({required bool camera}) async {
    if (_busy) return;
    setState(() => _busy = true);
    if (Config.hasRealMaps) await userLocation.refresh();
    // Vraie demande d'autorisation caméra : si elle est refusée, on reste en mode carte.
    final cameraGranted = Config.videoEnabled && camera && (!Config.hasRealMaps || await requestCameraAccess());
    appState.update(() => appState.cameraEnabled = cameraGranted);
    try {
      await backend.saveProfile(appState.toProfile());
    } on BackendFailure {
      // Non bloquant : le choix sera ré-enregistré au prochain changement du profil.
    }
    await Future<void>.delayed(const Duration(milliseconds: 700)); // laisse voir la carte se cocher
    if (mounted) goHome(context);
  }

  @override
  Widget build(BuildContext context) {
    final cam = appState.cameraEnabled;
    return AccountScaffold(
      title: 'Avant de partir',
      body: [
        AccountHeading('Prêts pour\nle premier pas ?',
            'Pour vous guider, Woof a besoin de votre position.${Config.videoEnabled ? ' La caméra, elle, reste un choix.' : ''}'),
        const SizedBox(height: 24),
        const _PermissionCard(
          icon: Icons.my_location,
          title: 'Localisation',
          status: 'Nécessaire au guidage',
          statusGreen: true,
          text: 'Pour vous situer sur la carte, calculer votre itinéraire et indiquer les changements de direction.',
          note: 'Autorisée pendant l’utilisation de l’app',
          granted: true,
        ),
        if (Config.videoEnabled) ...[
          const SizedBox(height: 14),
          _PermissionCard(
            icon: Icons.photo_camera_outlined,
            title: 'Caméra',
            status: cam ? 'Facultative · activée' : 'Facultative · non activée',
            text: 'Uniquement pour filmer votre chemin, si vous le souhaitez (sans le son).',
            note: 'Le mode carte fonctionne sans caméra.',
            granted: cam,
          ),
        ],
        const SizedBox(height: 16),
        const WarningCard('Levez les yeux, restez attentif.',
            text: 'Regardez autour de vous et arrêtez-vous avant de consulter l’écran ou de traverser.'),
      ],
      bottom: [
        WoofButton('Continuer en mode carte', icon: Icons.map_outlined, onTap: _busy ? null : () => _finish(camera: false)),
        if (Config.videoEnabled) ...[
          const SizedBox(height: 10),
          WoofButton('Activer la vue caméra',
              icon: Icons.photo_camera_outlined, light: true, onTap: _busy ? null : () => _finish(camera: true)),
        ],
        const SizedBox(height: 10),
        Center(
            child: Footnote(Config.hasRealMaps
                ? (Config.videoEnabled ? 'Localisation et caméra demandées au système' : 'Localisation demandée au système')
                : 'Autorisations système simulées')),
      ],
    );
  }
}

class _PermissionCard extends StatelessWidget {
  final IconData icon;
  final String title, status, text, note;
  final bool granted, statusGreen;
  const _PermissionCard({
    required this.icon,
    required this.title,
    required this.status,
    required this.text,
    required this.note,
    required this.granted,
    this.statusGreen = false,
  });

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: granted ? C.tint : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: granted ? C.green : C.line, width: granted ? 2.5 : 1.5),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                  color: granted ? Colors.white : C.cream, borderRadius: BorderRadius.circular(16)),
              child: Icon(icon, color: C.green, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19, color: C.ink)),
                Text(status,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: statusGreen ? FontWeight.w700 : FontWeight.w400,
                        color: statusGreen ? C.green : C.grey)),
              ]),
            ),
            if (granted) const Icon(Icons.check_circle_outline, color: C.green, size: 28),
          ]),
          const SizedBox(height: 12),
          Text(text, style: const TextStyle(fontSize: 15, color: C.ink, height: 1.4)),
          const SizedBox(height: 10),
          Text(note, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: C.green)),
        ]),
      );
}
