import 'dart:async';
import 'package:flutter/material.dart';
import '../config.dart';
import '../services/directions_service.dart';
import '../services/capture_service.dart';
import '../services/motion_service.dart';
import '../services/plan_service.dart';
import '../services/trip_sim.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/camera_view.dart';
import '../widgets/guidance_map.dart';
import '../widgets/dog.dart';
import '../widgets/street_scene.dart';
import 'arrival.dart';
import 'trip_map.dart';
import 'woof_plus.dart';

/// Écran 4 : guidage en réalité augmentée (démo).
/// TODO: remplacer le décor dessiné par CameraPreview et ancrer le chien (ARCore / ARKit).
class GuidanceScreen extends StatefulWidget {
  final Place place;
  const GuidanceScreen({super.key, required this.place});
  @override
  State<GuidanceScreen> createState() => _GuidanceScreenState();
}

class _GuidanceScreenState extends State<GuidanceScreen> {
  /// GPS réel quand le tracé et la position sont réels ; sinon la démo simulée.
  late final TripSim _sim = TripSim(widget.place, live: TripSim.canGoLive(widget.place))..addListener(_onSim);
  bool _leaving = false;
  bool _cameraOk = false;
  StreamSubscription<void>? _quotaSub;

  /// Vue caméra activée : choisie à l'écran « Avant de partir », ou via le bouton caméra ci-dessous.
  /// Elle n'existe qu'avec le GPS réel (le chien se place d'après la vraie direction de marche).
  late bool _wantCamera = Config.videoEnabled && appState.cameraEnabled && _sim.live;

  /// Lance ou arrête l'enregistrement vidéo du chemin (consentement demandé la première fois).
  Future<void> _toggleRecord() async {
    if (captureService.recording) {
      await captureService.stop();
      return;
    }
    if (!_wantCamera || !_cameraOk) {
      showWoofMessage(context, 'Activez d’abord la vue caméra pour enregistrer le chemin.', error: false);
      return;
    }
    if ((await captureService.secondsLeft()) <= 0) {
      await _quotaDialog();
      return;
    }
    if (!await captureService.hasConsent()) {
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Enregistrer votre chemin ?'),
          content: const Text(
              'Pendant la balade, l’appli filme votre chemin, sans le son, avec votre position GPS.\n\n'
              '• Les vidéos sont privées : vous seul pouvez les voir.\n'
              '• Elles sont sauvegardées en ligne quand le téléphone est en Wi-Fi (elles sont lourdes).\n'
              '• Évitez de filmer des gens de près, des documents ou des lieux privés.\n'
              '• Vous pouvez les supprimer à tout moment.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Pas maintenant')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('J’accepte')),
          ],
        ),
      );
      if (ok != true) return;
      await captureService.giveConsent();
    }
    if (!await captureService.start(widget.place.name) && mounted) {
      showWoofMessage(context, 'L’enregistrement n’a pas pu démarrer. Réessayez.');
    }
  }

  String _mmss(Duration d) =>
      '${d.inMinutes.toString().padLeft(2, '0')}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  /// Les minutes de vidéo gratuites du mois sont épuisées : on explique et on propose Woof+.
  Future<void> _quotaDialog() async {
    if (!mounted) return;
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Minutes gratuites épuisées'),
        content: Text('Vous avez filmé vos ${PlanService.freeVideoSeconds ~/ 60} minutes gratuites de ce mois-ci. '
            'Avec Woof+, filmez autant de chemins que vous voulez.\n\nVos vidéos déjà filmées sont gardées.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Plus tard')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Découvrir Woof+')),
        ],
      ),
    );
    if (go == true && mounted) await openWoofPlus(context);
  }

  Future<void> _toggleCamera() async {
    if (_wantCamera) {
      await captureService.stop();
      setState(() {
        _wantCamera = false;
        _cameraOk = false;
      });
      return;
    }
    if (!await requestCameraAccess()) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Caméra indisponible. Autorisez-la dans les réglages du téléphone.')));
      return;
    }
    if (mounted) setState(() => _wantCamera = true);
  }

  void _onSim() {
    if (_sim.arrived && !_leaving) {
      _leaving = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.pushAndRemoveUntil(
            context,
            MaterialPageRoute(builder: (_) => ArrivalScreen(place: widget.place)),
            (r) => r.isFirst);
      });
    }
  }

  @override
  void dispose() {
    _quotaSub?.cancel();
    captureService.stop(); // l'enregistrement du chemin s'arrête avec la balade
    userMotion.stop();
    _sim.removeListener(_onSim);
    _sim.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    // Les minutes gratuites sont épuisées : l'enregistrement s'est arrêté, on explique et on propose Woof+.
    _quotaSub = captureService.quotaReached.listen((_) => _quotaDialog());
    if (_sim.live) userMotion.start(); // les pas : réaction immédiate au départ et à l'arrêt
    // Rappel de sécurité bref, au lieu d'un bandeau permanent qui encombre l'écran.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: C.deep,
        duration: Duration(seconds: 3),
        margin: EdgeInsets.fromLTRB(20, 0, 20, 120),
        content: Text('Levez les yeux, restez attentif autour de vous.'),
      ));
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.deep,
        body: ListenableBuilder(
          listenable: Listenable.merge([_sim, appState, captureService]),
          builder: (context, _) {
            final dog = appState.dog;
            final red = _sim.redLight;
            const glass = Color(0x99174D39);
            // Avec un vrai trajet : un vrai plan où le chien marche devant vous (et non le décor dessiné).
            final route = widget.place.route;
            final mapMode = Config.useOsm && route != null && route.points.length >= 2;
            final scene = mapMode
                ? GuidanceMap(place: widget.place, sim: _sim, companion: dog)
                : (red ? const CrossingScene() : const StreetScene());
            return Stack(children: [
              Positioned.fill(
                child: _wantCamera
                    ? CameraBackdrop(
                        fallback: scene,
                        onRelease: captureService.stop,
                        onController: captureService.attachCamera,
                        onAvailable: (ok) {
                          if (mounted && ok != _cameraOk) setState(() => _cameraOk = ok);
                        })
                    : scene,
              ),
              Positioned.fill(
                  child: _wantCamera && _cameraOk
                      ? const SizedBox.shrink() // vue caméra : on filme le chemin, sans chien
                      : (mapMode ? const SizedBox.shrink() : _DogLayer(dog: dog))),
              // Haut : retour, quelques boutons discrets, puis la seule consigne utile : où aller.
              SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Column(children: [
                    Row(children: [
                      RoundIcon(Icons.arrow_back,
                          size: 44, bg: glass, fg: Colors.white, onTap: () => Navigator.maybePop(context)),
                      const Spacer(),
                      if (captureService.recording)
                        Container(
                          margin: const EdgeInsets.only(right: 8),
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          decoration:
                              BoxDecoration(color: const Color(0xCCD64545), borderRadius: BorderRadius.circular(20)),
                          child: Text('● REC ${_mmss(captureService.elapsed)}',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
                        ),
                      if (Config.videoEnabled && _sim.live) ...[
                        RoundIcon(_wantCamera ? Icons.videocam : Icons.videocam_off_outlined,
                            size: 44, bg: glass, fg: Colors.white, onTap: _toggleCamera),
                        const SizedBox(width: 8),
                        if (_wantCamera) ...[
                          RoundIcon(captureService.recording ? Icons.stop : Icons.fiber_manual_record,
                              size: 44,
                              bg: glass,
                              fg: captureService.recording ? Colors.white : const Color(0xFFFF6B5E),
                              onTap: _toggleRecord),
                          const SizedBox(width: 8),
                        ],
                      ],
                      RoundIcon(_sim.paused ? Icons.play_arrow : Icons.pause,
                          size: 44, bg: glass, fg: Colors.white, onTap: _sim.togglePause),
                    ]),
                    const SizedBox(height: 12),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: red
                          ? const _RedLightCard(key: ValueKey('red'))
                          : _TurnCard(key: ValueKey(_sim.turnLabel), sim: _sim),
                    ),
                  ]),
                ),
              ),
              // Vue caméra, avant l'enregistrement : la consigne, et un bouton pour démarrer.
              if (_wantCamera && _cameraOk && !captureService.recording)
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: 100 + MediaQuery.paddingOf(context).bottom,
                  child: _RecordHint(onStart: _toggleRecord),
                ),
              // Bas : temps et distance restants, et deux boutons.
              Positioned(
                left: 16,
                right: 16,
                bottom: 0,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(20, 10, 10, 10),
                      decoration: BoxDecoration(color: const Color(0xCC174D39), borderRadius: BorderRadius.circular(28)),
                      child: Row(children: [
                        Expanded(
                          child: Text('${_sim.minutesLeft} min · ${_sim.metersLeft} m',
                              style: const TextStyle(
                                  color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
                        ),
                        // Le plan est déjà l'écran principal : le bouton « carte » ne sert qu'en vue caméra ou en démo.
                        if (!(mapMode && !_wantCamera)) ...[
                          RoundIcon(Icons.map_outlined,
                              size: 46, onTap: () => go(context, TripMapScreen(sim: _sim, place: widget.place))),
                          const SizedBox(width: 8),
                        ],
                        RoundIcon(Icons.close,
                            size: 46, onTap: () => Navigator.popUntil(context, (r) => r.settings.name == 'itinerary')),
                      ]),
                    ),
                  ),
                ),
              ),
            ]);
          },
        ),
      );
}

/// Chien dessiné (repli quand la vue caméra n'est pas active), sans étiquette ni flèche.
class _DogLayer extends StatelessWidget {
  final Companion dog;
  const _DogLayer({required this.dog});

  @override
  Widget build(BuildContext context) => Align(
        alignment: const Alignment(0, 0.5),
        child: Stack(alignment: Alignment.bottomCenter, clipBehavior: Clip.none, children: [
          Container(
            width: 250,
            height: 52,
            margin: const EdgeInsets.only(bottom: 2),
            decoration: BoxDecoration(
              borderRadius: const BorderRadius.all(Radius.elliptical(125, 26)),
              color: C.lime.withValues(alpha: 0.28),
              border: Border.all(color: C.lime.withValues(alpha: 0.9), width: 2),
            ),
          ),
          Dog(dog, size: 190, animated: true),
        ]),
      );
}

/// Consigne de direction, courte : une flèche et trois mots.
class _TurnCard extends StatelessWidget {
  final TripSim sim;
  const _TurnCard({super.key, required this.sim});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        decoration: BoxDecoration(color: C.deep.withValues(alpha: 0.92), borderRadius: BorderRadius.circular(22)),
        child: Row(children: [
          Icon(switch (sim.turnDir) { 1 => Icons.turn_right, -1 => Icons.turn_left, _ => Icons.arrow_upward },
              color: Colors.white, size: 40),
          const SizedBox(width: 14),
          Expanded(
            child: Text(sim.turnLabel,
                style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800, letterSpacing: -0.4)),
          ),
        ]),
      );
}

class _RedLightCard extends StatelessWidget {
  const _RedLightCard({super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
        child: const Row(children: [
          Icon(Icons.traffic, color: C.red, size: 34),
          SizedBox(width: 12),
          Expanded(
            child: Text('Feu rouge, on attend',
                style: TextStyle(color: C.ink, fontSize: 20, fontWeight: FontWeight.w800)),
          ),
        ]),
      );
}

/// Consigne affichée en vue caméra avant de filmer, avec le bouton pour démarrer.
class _RecordHint extends StatelessWidget {
  final VoidCallback onStart;
  const _RecordHint({required this.onStart});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
        decoration: BoxDecoration(color: C.deep.withValues(alpha: 0.9), borderRadius: BorderRadius.circular(24)),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.videocam_outlined, color: C.lime, size: 26),
            SizedBox(width: 12),
            Expanded(
              child: Text(
                  'Pour enregistrer votre chemin, tenez votre téléphone devant vous et commencez à marcher vers votre destination.',
                  style: TextStyle(color: Colors.white, fontSize: 15.5, fontWeight: FontWeight.w600, height: 1.35)),
            ),
          ]),
          // Avec l'offre gratuite : le temps de vidéo qu'il reste ce mois-ci.
          if (!planService.isPlus)
            FutureBuilder<int>(
              future: captureService.secondsLeft(),
              builder: (context, snap) => snap.hasData
                  ? Padding(
                      padding: const EdgeInsets.only(top: 10, left: 38),
                      child: Text('Il vous reste ${(snap.data! / 60).ceil()} min gratuites ce mois-ci.',
                          style: const TextStyle(color: C.lime, fontSize: 13.5, fontWeight: FontWeight.w700)),
                    )
                  : const SizedBox.shrink(),
            ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: onStart,
              style: FilledButton.styleFrom(
                  backgroundColor: C.lime,
                  foregroundColor: C.deep,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18))),
              icon: const Icon(Icons.fiber_manual_record, size: 18, color: Color(0xFFD64545)),
              label: const Text('Démarrer l’enregistrement', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            ),
          ),
        ]),
      );
}
