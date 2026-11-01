import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';
import 'welcome.dart';

/// Écran d'entrée plein écran : logo, nom, slogan, puis passage en fondu.
class SplashScreen extends StatefulWidget {
  /// Durée d'affichage avant l'écran de présentation.
  static const duration = Duration(milliseconds: 4200);
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(SplashScreen.duration, () {
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          transitionDuration: const Duration(milliseconds: 700),
          pageBuilder: (_, _, _) => const OnboardingScreen(),
          transitionsBuilder: (_, a, _, child) =>
              FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: child),
        ),
      );
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        // Barres système transparentes, icônes claires sur fond sombre.
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarContrastEnforced: false,
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: Scaffold(
          backgroundColor: C.navy,
          body: SizedBox.expand(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                  gradient: RadialGradient(
                      center: Alignment(0, -0.2),
                      radius: 1.0,
                      colors: [Color(0xFF22406E), C.navy])),
              child: SafeArea(
                child: Column(children: [
                  const Spacer(flex: 5),
                  _Logo(loop: _loop),
                  const SizedBox(height: 36),
                  const FadeSlideIn(
                    delay: Duration(milliseconds: 600),
                    duration: Duration(milliseconds: 700),
                    child: Text('Wouf',
                        style: TextStyle(
                            fontFamily: displayFont,
                            fontSize: 68,
                            fontWeight: FontWeight.w800,
                            fontVariations: [FontVariation('wght', 800)],
                            color: Colors.white,
                            height: 1)),
                  ),
                  const SizedBox(height: 16),
                  const FadeSlideIn(
                    delay: Duration(milliseconds: 1200),
                    duration: Duration(milliseconds: 700),
                    child: Text('Suis-moi, je connais le chemin.',
                        style: TextStyle(fontSize: 19, color: Color(0xFFB9C4DA))),
                  ),
                  const Spacer(flex: 4),
                  _Dots(loop: _loop),
                  const Spacer(flex: 2),
                ]),
              ),
            ),
          ),
        ),
      );
}

class _Logo extends StatelessWidget {
  final Animation<double> loop;
  const _Logo({required this.loop});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.5, end: 1),
        duration: const Duration(milliseconds: 1100),
        curve: Curves.elasticOut,
        builder: (_, v, child) => Transform.scale(scale: v, child: child),
        child: SizedBox(
          width: 290,
          height: 290,
          child: AnimatedBuilder(
            animation: loop,
            builder: (_, _) {
              // Deux ondes qui s'élargissent en s'estompant, décalées d'une demi-période.
              Widget ring(double phase) {
                final t = (loop.value + phase) % 1;
                final size = 200 + 90 * t;
                return Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                            color: C.orange.withValues(alpha: 0.35 * (1 - t)), width: 2)));
              }

              return Stack(alignment: Alignment.center, children: [
                ring(0),
                ring(0.5),
                Transform.translate(
                  offset: Offset(0, -5 * math.sin(loop.value * 2 * math.pi)),
                  child: Container(
                    width: 200,
                    height: 200,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFFFFA64D), C.orange]),
                      boxShadow: [
                        BoxShadow(color: Color(0x66F28C28), blurRadius: 40, offset: Offset(0, 16))
                      ],
                    ),
                    alignment: Alignment.center,
                    child: const Dog(color: Colors.white, dark: C.navy, size: 110),
                  ),
                ),
              ]);
            },
          ),
        ),
      );
}

/// Trois points qui s'allument tour à tour (comme sur la maquette).
class _Dots extends StatelessWidget {
  final Animation<double> loop;
  const _Dots({required this.loop});

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: loop,
        builder: (_, _) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: 11,
              height: 11,
              margin: const EdgeInsets.symmetric(horizontal: 7),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Color.lerp(
                    const Color(0x55F28C28),
                    C.orange,
                    // un point est « actif » pendant son tiers de cycle
                    (1 - ((loop.value * 3 - i) % 3 / 1.0).clamp(0.0, 1.0)).clamp(0.0, 1.0)),
              ),
            ),
        ]),
      );
}
