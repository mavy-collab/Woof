import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../config.dart';
import '../screens/trip_videos.dart';
import '../services/backend.dart';
import '../services/capture_service.dart';
import '../services/directions_service.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';

/// Écran 6 : arrivée.
class ArrivalScreen extends StatefulWidget {
  final Place place;
  const ArrivalScreen({super.key, required this.place});
  @override
  State<ArrivalScreen> createState() => _ArrivalScreenState();
}

class _ArrivalScreenState extends State<ArrivalScreen> {
  bool _saved = false, _saving = false;

  @override
  void initState() {
    super.initState();
    // Le trajet terminé est ajouté à l'historique (sans bloquer ni déranger si ça échoue).
    backend
        .saveTrip(widget.place, minutes: widget.place.minutes, meters: widget.place.meters)
        .catchError((Object _) {});
  }

  Future<void> _saveFavorite() async {
    if (_saved || _saving) return;
    setState(() => _saving = true);
    try {
      await backend.addFavorite(widget.place);
      if (mounted) setState(() => _saved = true);
    } on BackendFailure catch (e) {
      if (mounted) showWoofMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.place;
    final dog = appState.dog;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
          child: Column(children: [
            const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              WoofLogo(size: 34),
              Pill('BALADE TERMINÉE', icon: Icons.check),
            ]),
            Expanded(
              child: LayoutBuilder(builder: (context, box) {
                final hero = (box.maxHeight - 360).clamp(150.0, 250.0);
                return SingleChildScrollView(
                  physics: const ClampingScrollPhysics(),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: box.maxHeight),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      const SizedBox(height: 10),
                      FadeSlideIn(child: _Hero(dog: dog, size: hero)),
                      const SizedBox(height: 10),
                      const FadeSlideIn(
                          delay: Duration(milliseconds: 150),
                          child: Text('Vous voilà arrivé !', textAlign: TextAlign.center, style: titleStyle)),
                      const SizedBox(height: 10),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 220),
                        child: Text('Bien joué, l\'équipe.\nVotre compagnon a adoré faire un bout de chemin avec vous.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 15.5, color: C.ink, height: 1.35)),
                      ),
                      const SizedBox(height: 18),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 300),
                        child: _Summary(place: p),
                      ),
                      if (captureService.lastTrip case final trip?) ...[
                        const SizedBox(height: 12),
                        Pressable(
                          onTap: () => go(context, TripVideoPlayer(trip: trip)),
                          child: Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(18)),
                            child: Row(children: [
                              const Icon(Icons.video_library_outlined, color: C.green),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text('Votre chemin est filmé : ${trip.duration.inMinutes > 0 ? '${trip.duration.inMinutes} min' : '${trip.duration.inSeconds} s'} de vidéo (privée)',
                                    style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink)),
                              ),
                              const Icon(Icons.chevron_right, color: C.green),
                            ]),
                          ),
                        ),
                      ],
                    ]),
                  ),
                );
              }),
            ),
            const SizedBox(height: 12),
            WoofButton('Une nouvelle balade',
                icon: Icons.arrow_forward,
                onTap: () => Navigator.popUntil(context, (r) => r.isFirst)),
            const SizedBox(height: 10),
            WoofButton(_saved ? 'Lieu enregistré' : 'Enregistrer ce lieu',
                icon: _saved ? Icons.bookmark : Icons.bookmark_border,
                light: true,
                busy: _saving,
                onTap: _saved ? null : _saveFavorite),
            const SizedBox(height: 10),
            if (!Config.hasBackend) const Footnote('Mode démo · trajet et lieu non enregistrés'),
          ]),
        ),
      ),
    );
  }
}

class _Hero extends StatelessWidget {
  final Companion dog;
  final double size;
  const _Hero({required this.dog, required this.size});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size * 1.3,
        height: size,
        child: Stack(alignment: Alignment.center, children: [
          const Positioned.fill(child: _Confetti()),
          Container(
            width: size * 0.9,
            height: size * 0.9,
            decoration: const BoxDecoration(color: C.tint, shape: BoxShape.circle),
          ),
          Dog(dog, size: size * 0.92, animated: true),
          Positioned(
            right: size * 0.2,
            bottom: size * 0.1,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 800),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                    color: C.green, shape: BoxShape.circle, border: Border.all(color: C.cream, width: 4)),
                child: const Icon(Icons.check, color: Colors.white, size: 26),
              ),
            ),
          ),
        ]),
      );
}

class _Summary extends StatelessWidget {
  final Place place;
  const _Summary({required this.place});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: softShadow),
        child: Column(children: [
          Row(children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(16)),
              child: Icon(placeIcon(place.kind), color: C.green, size: 26),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(place.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: C.ink)),
                Text(place.address, style: const TextStyle(fontSize: 13, color: C.grey)),
              ]),
            ),
          ]),
          const Padding(padding: EdgeInsets.symmetric(vertical: 14), child: Divider(height: 1, color: C.line)),
          Row(children: [
            _Stat('${place.km.toString().replaceAll('.', ',')} km', 'de découverte'),
            _Stat('${place.minutes} min', 'en bonne compagnie'),
          ]),
        ]),
      );
}

class _Stat extends StatelessWidget {
  final String value, label;
  const _Stat(this.value, this.label);
  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(value, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: C.green, letterSpacing: -0.5)),
          Text(label, style: const TextStyle(fontSize: 13, color: C.grey)),
        ]),
      );
}

/// Confettis qui flottent doucement autour du chien.
class _Confetti extends StatefulWidget {
  const _Confetti();
  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 4))..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(animation: _c, builder: (_, _) => CustomPaint(painter: _ConfettiPainter(_c.value)));
}

class _ConfettiPainter extends CustomPainter {
  final double t;
  _ConfettiPainter(this.t);

  // (x, y, taille, couleur, phase, rectangle ?)
  static const _pieces = [
    (0.10, 0.28, 11.0, Color(0xFFF2C14E), 0.0, false),
    (0.90, 0.20, 13.0, Color(0xFFE0894A), 0.2, true),
    (0.14, 0.70, 11.0, C.green, 0.4, true),
    (0.94, 0.62, 9.0, C.lime, 0.6, false),
    (0.50, 0.02, 8.0, C.lime, 0.8, false),
  ];

  @override
  void paint(Canvas canvas, Size s) {
    for (final (x, y, size, color, phase, rect) in _pieces) {
      final a = (t + phase) * 2 * math.pi;
      final c = Offset(s.width * x + math.sin(a) * 4, s.height * y + math.cos(a) * 6);
      final p = Paint()..color = color;
      if (rect) {
        canvas.save();
        canvas.translate(c.dx, c.dy);
        canvas.rotate(0.5 + math.sin(a) * 0.4);
        canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: size * 0.6, height: size * 1.5), const Radius.circular(3)),
            p);
        canvas.restore();
      } else {
        canvas.drawCircle(c, size / 2, p);
      }
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter o) => o.t != t;
}
