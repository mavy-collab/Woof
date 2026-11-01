import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../config.dart';
import '../services/location_service.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';
import '../services/backend.dart';
import '../services/plan_service.dart';
import 'concept.dart';
import 'welcome.dart';

/// Écran d'entrée plein écran : logo, nom, slogan, puis passage en fondu.
class SplashScreen extends StatefulWidget {
  /// Durée d'affichage avant l'écran « concept ».
  static const duration = Duration(milliseconds: 4200);
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _loop =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1800))..repeat();

  @override
  void initState() {
    super.initState();
    _boot();
  }

  /// Pendant l'animation : on regarde si une session existe déjà sur ce téléphone.
  /// Connecté → choix du compagnon ; sinon → présentation.
  Future<void> _boot() async {
    final started = DateTime.now();
    // La localisation est demandée dès l'ouverture : sans elle, l'appli ne propose aucun lieu.
    if (Config.hasRealMaps) userLocation.refresh();
    Widget next = const WelcomeScreen();
    if (backend.currentUser != null) {
      next = const ConceptScreen();
      try {
        final profile = await backend.loadProfile();
        if (profile != null) appState.applyProfile(profile);
        await planService.refresh(); // offre gratuite ou Woof+
      } catch (_) {
        // Hors connexion : on laisse entrer avec les réglages par défaut.
      }
    }
    final left = SplashScreen.duration - DateTime.now().difference(started);
    if (!left.isNegative) await Future<void>.delayed(left);
    if (!mounted) return;
    Navigator.pushReplacement(
      context,
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 700),
        pageBuilder: (_, _, _) => next,
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: CurvedAnimation(parent: a, curve: Curves.easeOut), child: child),
      ),
    );
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarContrastEnforced: false,
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
        child: Scaffold(
          backgroundColor: C.deep,
          body: SizedBox.expand(
            child: DecoratedBox(
              decoration: const BoxDecoration(
                  gradient: RadialGradient(
                      center: Alignment(0, -0.2), radius: 1.0, colors: [Color(0xFF2B7A5A), C.deep])),
              child: SafeArea(
                child: Column(children: [
                  const Spacer(flex: 5),
                  _Logo(loop: _loop),
                  const SizedBox(height: 34),
                  const FadeSlideIn(
                    delay: Duration(milliseconds: 600),
                    duration: Duration(milliseconds: 700),
                    child: WoofLogo(size: 62, color: C.cream),
                  ),
                  const SizedBox(height: 16),
                  const FadeSlideIn(
                    delay: Duration(milliseconds: 1200),
                    duration: Duration(milliseconds: 700),
                    child: Text('Suis-moi, je connais le chemin.',
                        style: TextStyle(fontSize: 19, color: Color(0xFFCFE0D2))),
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
                final size = 210 + 80 * t;
                return Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: C.lime.withValues(alpha: 0.35 * (1 - t)), width: 2)));
              }

              return Stack(alignment: Alignment.center, children: [
                ring(0),
                ring(0.5),
                Container(
                  width: 210,
                  height: 210,
                  decoration: const BoxDecoration(color: C.tint, shape: BoxShape.circle, boxShadow: [
                    BoxShadow(color: Color(0x55000000), blurRadius: 40, offset: Offset(0, 16))
                  ]),
                  alignment: Alignment.center,
                  child: Dog(companions.first, size: 170, animated: true),
                ),
              ]);
            },
          ),
        ),
      );
}

/// Trois points qui s'allument tour à tour.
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
                color: Color.lerp(const Color(0x55D6EE8D), C.lime,
                    (1 - ((loop.value * 3 - i) % 3).clamp(0.0, 1.0))),
              ),
            ),
        ]),
      );
}
