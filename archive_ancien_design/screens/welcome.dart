import 'package:flutter/material.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';
import 'auth.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});
  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _ctrl = PageController();
  int _page = 0;

  static const _pages = [
    ('Un compagnon qui te\nmontre le chemin',
        "Allume ta caméra : ton chien apparaît devant toi et marche jusqu'à ta destination. Tu n'as plus qu'à le suivre."),
    ('Il connaît la ville',
        'Itinéraires piétons, trottoirs larges, passages sécurisés : ton chien choisit le meilleur chemin.'),
    ('Toujours attentif',
        "Il s'arrête aux passages piétons, mais c'est toi qui décides quand traverser. Reste vigilant."),
  ];

  void _go(Widget w) => Navigator.push(context, MaterialPageRoute(builder: (_) => w));

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                    onPressed: () => _go(const SignUpScreen()),
                    child: const Text('Passer', style: TextStyle(color: C.grey, fontSize: 17))),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _ctrl,
                  itemCount: _pages.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (_, i) => Column(children: [
                    const SizedBox(height: 8),
                    const Flexible(flex: 3, child: FittedBox(child: _Hero())),
                    const SizedBox(height: 24),
                    FadeSlideIn(
                        key: ValueKey('t$i'),
                        child: Text(_pages[i].$1, textAlign: TextAlign.center, style: titleStyle)),
                    const SizedBox(height: 14),
                    FadeSlideIn(
                        key: ValueKey('b$i'),
                        delay: const Duration(milliseconds: 120),
                        child: Text(_pages[i].$2, textAlign: TextAlign.center, style: bodyGrey)),
                    const SizedBox(height: 8),
                  ]),
                ),
              ),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < _pages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.all(4),
                    width: i == _page ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                        color: i == _page ? C.navy : C.border,
                        borderRadius: BorderRadius.circular(4)),
                  ),
              ]),
              const SizedBox(height: 24),
              PrimaryButton('Créer un compte', onTap: () => _go(const SignUpScreen())),
              TextButton(
                onPressed: () => _go(const SignUpScreen()),
                child: const Padding(
                  padding: EdgeInsets.symmetric(vertical: 12),
                  child: Text("J'ai déjà un compte · Se connecter",
                      style: TextStyle(color: C.navy, fontSize: 17)),
                ),
              ),
            ]),
          ),
        ),
      );
}

class _Hero extends StatelessWidget {
  const _Hero();
  @override
  Widget build(BuildContext context) => SizedBox(
        width: 280,
        height: 280,
        child: ClipOval(
          child: Container(
            color: C.peach,
            child: Stack(alignment: Alignment.center, children: [
              Positioned(
                bottom: 0,
                child: ClipPath(
                  clipper: _PathClipper(),
                  child: Container(width: 240, height: 150, color: const Color(0xFFE4E8F1)),
                ),
              ),
              for (final (y, r) in [(150.0, 6.0), (190.0, 7.0), (232.0, 8.0)])
                Positioned(top: y, child: CircleAvatar(radius: r, backgroundColor: C.blue)),
              const Positioned(top: 110, child: WalkingHero()),
              const Positioned(top: 62, right: 24, child: FadeSlideIn(delay: Duration(milliseconds: 300), child: Bubble('Par ici !'))),
            ]),
          ),
        ),
      );
}

class WalkingHero extends StatelessWidget {
  const WalkingHero({super.key});
  @override
  Widget build(BuildContext context) =>
      const WalkingDog(color: C.orange, dark: C.orangeDark, size: 100, step: Duration(milliseconds: 900));
}

class _PathClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(s.width * 0.3, 0)
    ..lineTo(s.width * 0.7, 0)
    ..lineTo(s.width, s.height)
    ..lineTo(0, s.height)
    ..close();
  @override
  bool shouldReclip(_) => false;
}
