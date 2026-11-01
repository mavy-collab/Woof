import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

/// Demande l'accès à la caméra (boîte de dialogue du système) et dit si elle est utilisable.
Future<bool> requestCameraAccess() async {
  try {
    final cams = await availableCameras();
    if (cams.isEmpty) return false;
    final c = CameraController(cams.first, ResolutionPreset.low, enableAudio: false);
    await c.initialize(); // déclenche la demande d'autorisation si besoin
    await c.dispose();
    return true;
  } catch (_) {
    return false; // refusée, absente ou indisponible
  }
}

/// Aperçu de la caméra arrière en plein écran. [fallback] s'affiche tant que la caméra
/// n'est pas prête, ou si elle est refusée ou indisponible.
class CameraBackdrop extends StatefulWidget {
  final Widget fallback;
  final ValueChanged<bool>? onAvailable;

  /// Donne le contrôleur de la caméra quand elle est prête (`null` quand elle est fermée),
  /// pour que l'enregistrement du chemin puisse filmer.
  final ValueChanged<CameraController?>? onController;

  /// Appelé et attendu AVANT de fermer la caméra (appli mise en arrière-plan ou écran quitté) : permet de
  /// terminer proprement une vidéo en cours.
  final Future<void> Function()? onRelease;
  const CameraBackdrop(
      {super.key, required this.fallback, this.onAvailable, this.onController, this.onRelease});

  @override
  State<CameraBackdrop> createState() => _CameraBackdropState();
}

class _CameraBackdropState extends State<CameraBackdrop> with WidgetsBindingObserver {
  CameraController? _c;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  Future<void> _start() async {
    try {
      final cams = await availableCameras();
      final back = cams.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cams.first);
      // Sans son (vie privée : on ne capte pas les conversations). Débit limité pour que chaque morceau de
      // 30 s reste bien sous la limite d'envoi de 50 Mo.
      final c = CameraController(back, ResolutionPreset.high, enableAudio: false, fps: 24, videoBitrate: 2000000);
      await c.initialize();
      if (!mounted) {
        await c.dispose();
        return;
      }
      setState(() => _c = c);
      widget.onController?.call(c);
      widget.onAvailable?.call(true);
    } catch (_) {
      if (mounted) widget.onAvailable?.call(false);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // La caméra se libère quand l'appli passe en arrière-plan, et se relance au retour.
    if (state == AppLifecycleState.inactive) {
      final c = _c, release = widget.onRelease, detach = widget.onController;
      _c = null;
      if (mounted) setState(() {});
      () async {
        await release?.call(); // termine une vidéo en cours avant de couper la caméra
        detach?.call(null);
        await c?.dispose();
      }();
    } else if (state == AppLifecycleState.resumed && _c == null) {
      _start();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    final c = _c, release = widget.onRelease, detach = widget.onController;
    () async {
      await release?.call();
      detach?.call(null);
      await c?.dispose();
    }();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null || !c.value.isInitialized) return widget.fallback;
    final size = c.value.previewSize!; // fourni en paysage : on l'inverse en portrait
    return ClipRect(
      child: SizedBox.expand(
        child: FittedBox(
          fit: BoxFit.cover,
          child: SizedBox(width: size.height, height: size.width, child: CameraPreview(c)),
        ),
      ),
    );
  }
}

