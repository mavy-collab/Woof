import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../services/navigation.dart';
import '../state.dart';
import '../theme.dart';
import 'dog.dart';

/// Durée totale de la scène : le vol de l'os, puis la joie du chien.
const boneFlightDuration = Duration(milliseconds: 4200);

/// Fait planer un os par-dessus l'écran en cours (la carte reste visible dessous) jusqu'au chien, qui jubile.
///
/// - [dog] : le chien qui reçoit l'os et jubile ;
/// - [message] : la phrase affichée sous le chien ;
/// - [incoming] : `true` quand l'os est pour moi (il arrive d'en haut vers mon chien, en bas), `false` quand je
///   l'envoie (il part de mon côté, en bas à gauche, vers le chien croisé, en haut à droite).
///
/// La scène ne bloque jamais les touches. Elle est ignorée si le téléphone demande de réduire les animations.
void showBoneFlight({required Companion dog, required String message, bool incoming = false}) {
  final overlay = navigatorKey.currentState?.overlay;
  final context = navigatorKey.currentContext;
  if (overlay == null || context == null) return;
  if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => BoneFlight(dog: dog, message: message, incoming: incoming, onDone: () => entry.remove()),
  );
  overlay.insert(entry);
}

class BoneFlight extends StatefulWidget {
  final Companion dog;
  final String message;
  final bool incoming;
  final VoidCallback onDone;
  const BoneFlight({super.key, required this.dog, required this.message, required this.incoming, required this.onDone});

  @override
  State<BoneFlight> createState() => _BoneFlightState();
}

class _BoneFlightState extends State<BoneFlight> with SingleTickerProviderStateMixin {
  /// Fin du vol de l'os (part de la durée totale) : ensuite, le chien jubile.
  static const _arrive = 0.5;

  late final AnimationController _c = AnimationController(vsync: this, duration: boneFlightDuration)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    })
    ..forward();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static Offset _bezier(Offset a, Offset b, Offset c, double t) =>
      a * ((1 - t) * (1 - t)) + b * (2 * (1 - t) * t) + c * (t * t);

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: Material(
          type: MaterialType.transparency,
          child: LayoutBuilder(builder: (context, box) {
            final w = box.maxWidth, h = box.maxHeight;
            // Départ, point de passage (l'arc) et arrivée de l'os.
            final from = widget.incoming ? Offset(w * 0.8, h * 0.1) : Offset(w * 0.12, h * 0.8);
            final target = widget.incoming ? Offset(w * 0.32, h * 0.64) : Offset(w * 0.68, h * 0.34);
            final arc = Offset((from.dx + target.dx) / 2, math.min(from.dy, target.dy) - h * 0.12);
            return AnimatedBuilder(
              animation: _c,
              builder: (context, _) {
                final t = _c.value;
                final scrim = (math.min(t / 0.1, 1.0) * math.min((1 - t) / 0.12, 1.0)).clamp(0.0, 1.0) * 0.28;
                final appear = Curves.easeOutBack.transform((t / 0.14).clamp(0.0, 1.0));
                final fade = ((1 - t) / 0.1).clamp(0.0, 1.0);

                // Le vol : une courbe douce, avec un léger flottement et une rotation lente.
                final flying = t < _arrive;
                final tf = Curves.easeInOut.transform((t / _arrive).clamp(0.0, 1.0));
                final glide = _bezier(from, arc, target, tf) + Offset(0, math.sin(t * 22) * 7 * (1 - tf));
                final spin = math.sin(t * 16) * 0.35 + tf * 1.4;

                // La joie : trois rebonds, puis le chien se pose.
                final joy = ((t - _arrive) / (0.86 - _arrive)).clamp(0.0, 1.0);
                final jump = t >= _arrive && joy < 1 ? -math.sin(joy * 3 * math.pi).abs() * 38 * (1 - joy * 0.4) : 0.0;
                final tilt = t >= _arrive && joy < 1 ? math.sin(joy * 9 * math.pi) * 0.08 : 0.0;

                return Stack(children: [
                  Positioned.fill(child: ColoredBox(color: Colors.black.withValues(alpha: scrim))),
                  // Le chien et sa phrase.
                  Positioned(
                    left: target.dx - 110,
                    top: target.dy - 90 + jump,
                    width: 220,
                    child: Opacity(
                      opacity: (appear * fade).clamp(0.0, 1.0),
                      child: Transform.scale(
                        scale: 0.7 + 0.3 * appear,
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Transform.rotate(
                            angle: tilt,
                            child: Container(
                              width: 140,
                              height: 140,
                              decoration: BoxDecoration(
                                color: Colors.white,
                                shape: BoxShape.circle,
                                border: Border.all(color: C.lime, width: 5),
                                boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 18, offset: Offset(0, 6))],
                              ),
                              child: ClipOval(child: Center(child: Dog(widget.dog, size: 120, headOnly: true, animated: true))),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Opacity(
                            opacity: ((t - _arrive) / 0.08).clamp(0.0, 1.0),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                              decoration: BoxDecoration(color: C.deep, borderRadius: BorderRadius.circular(18)),
                              child: Text(widget.message,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w700, height: 1.25)),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                  // Des cœurs qui montent quand le chien jubile.
                  if (t >= _arrive)
                    for (var i = 0; i < 5; i++) _heart(i, target, ((t - _arrive) / 0.4 - i * 0.12).clamp(0.0, 1.0) * fade),
                  // L'os, tant qu'il vole.
                  if (flying)
                    Positioned(
                      left: glide.dx - 36,
                      top: glide.dy - 15,
                      child: Transform.rotate(
                        angle: spin,
                        child: Transform.scale(scale: 0.85 + 0.25 * tf, child: const BoneShape(width: 72, height: 30)),
                      ),
                    ),
                ]);
              },
            );
          }),
        ),
      );

  Widget _heart(int i, Offset target, double p) {
    if (p <= 0) return const SizedBox.shrink();
    const dx = [-62.0, -30.0, 0.0, 30.0, 62.0];
    return Positioned(
      left: target.dx + dx[i] - 11,
      top: target.dy - 100 - p * 80 - (i.isEven ? 0 : 18),
      child: Opacity(
        opacity: (1 - p).clamp(0.0, 1.0),
        child: Icon(i.isEven ? Icons.favorite : Icons.star_rounded,
            size: i.isEven ? 22 : 26, color: i.isEven ? const Color(0xFFFF6B5E) : C.lime),
      ),
    );
  }
}

/// Un os dessiné : un manche et quatre bosses, avec un contour.
class BoneShape extends StatelessWidget {
  final double width, height;
  const BoneShape({super.key, this.width = 72, this.height = 30});

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(width, height), painter: _BonePainter());
}

class _BonePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = size.height * 0.28;
    final mid = size.height / 2;
    var path = Path()
      ..addRRect(RRect.fromRectAndRadius(
          Rect.fromLTRB(r, mid - r * 0.75, size.width - r, mid + r * 0.75), Radius.circular(r * 0.5)));
    for (final x in [r, size.width - r]) {
      for (final y in [mid - r * 0.85, mid + r * 0.85]) {
        path = Path.combine(PathOperation.union, path, Path()..addOval(Rect.fromCircle(center: Offset(x, y), radius: r)));
      }
    }
    canvas.drawShadow(path, const Color(0x55000000), 3, true);
    canvas.drawPath(path, Paint()..color = const Color(0xFFFFF4DC));
    canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFFC9A66B)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}
