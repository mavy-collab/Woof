import 'package:flutter/material.dart';
import '../config.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/account.dart';
import '../widgets/common.dart';
import '../widgets/dog_hero.dart';
import 'legal.dart';
import 'login.dart';
import 'signup.dart';

/// Présentation : « Votre chemin, un compagnon. » + créer un compte / se connecter.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
            child: Column(children: [
              const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                WoofLogo(size: 34),
                Pill('EN BONNE COMPAGNIE'),
              ]),
              Expanded(
                child: LayoutBuilder(builder: (context, box) {
                  final hero = (box.maxHeight - 330).clamp(130.0, 280.0);
                  return SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.maxHeight),
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        const SizedBox(height: 18),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: FadeSlideIn(child: Text('Votre chemin,\nun compagnon.', style: titleStyle)),
                        ),
                        const SizedBox(height: 10),
                        const Align(
                          alignment: Alignment.centerLeft,
                          child: FadeSlideIn(
                            delay: Duration(milliseconds: 100),
                            child: Text('Avec Woof, explorez la ville à pied et laissez votre compagnon vous montrer la voie.',
                                style: TextStyle(fontSize: 16.5, color: C.grey, height: 1.4)),
                          ),
                        ),
                        const SizedBox(height: 10),
                        FadeSlideIn(
                          delay: const Duration(milliseconds: 200),
                          child: ListenableBuilder(
                            listenable: appState,
                            builder: (_, _) => DogHero(
                                dog: appState.dog, height: hero, bubble: 'Salut, vous !', dot: true),
                          ),
                        ),
                        const SizedBox(height: 14),
                        const FadeSlideIn(
                          delay: Duration(milliseconds: 300),
                          child: _RhythmCard(),
                        ),
                      ]),
                    ),
                  );
                }),
              ),
              const SizedBox(height: 12),
              WoofButton('Créer un compte',
                  icon: Icons.arrow_forward, onTap: () => go(context, const SignUpScreen())),
              const SizedBox(height: 10),
              WoofButton('Se connecter', light: true, onTap: () => go(context, const LoginScreen())),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Flexible(
                    child: LinkText('Conditions d’utilisation',
                        onTap: () => openLegal(context, LegalDoc.terms), center: false)),
                const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10),
                    child: Text('·', style: TextStyle(color: C.grey, fontSize: 18))),
                Flexible(
                    child: LinkText('Confidentialité',
                        onTap: () => openLegal(context, LegalDoc.privacy), center: false)),
              ]),
              if (!Config.hasBackend) const Footnote('Parcours de compte simulé'),
            ]),
          ),
        ),
      );
}

class _RhythmCard extends StatelessWidget {
  const _RhythmCard();
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: C.line, width: 1.5)),
        child: const Row(children: [
          Icon(Icons.map_outlined, color: C.green, size: 28),
          SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('À votre rythme, à vos côtés',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.ink)),
              SizedBox(height: 2),
              Text('En mode carte ou à travers la caméra.', style: TextStyle(fontSize: 14, color: C.grey)),
            ]),
          ),
        ]),
      );
}
