import 'package:flutter/material.dart';
import '../services/dog_change.dart';
import '../services/plan_service.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';
import '../widgets/dog_hero.dart';
import 'destination.dart';
import 'woof_plus.dart';

/// Écran 1 : le concept + choix du compagnon.
class ConceptScreen extends StatelessWidget {
  const ConceptScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListenableBuilder(
            listenable: Listenable.merge([appState, planService]),
            builder: (context, _) {
              final dog = appState.dog;
              return Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                child: Column(children: [
                  const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    WoofLogo(size: 34),
                    Pill('LE CONCEPT', icon: Icons.pets),
                  ]),
                  Expanded(
                    child: LayoutBuilder(builder: (context, box) {
                      // Sur petit écran, on réduit l'illustration plutôt que de déborder.
                      final hero = (box.maxHeight - 250).clamp(120.0, 270.0);
                      return SingleChildScrollView(
                        physics: const ClampingScrollPhysics(),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(minHeight: box.maxHeight),
                          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                            const SizedBox(height: 18),
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: FadeSlideIn(
                                child: Text('Un nouveau flair\npour vos balades.', style: titleStyle),
                              ),
                            ),
                            const SizedBox(height: 10),
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: FadeSlideIn(
                                delay: Duration(milliseconds: 100),
                                child: Text(
                                    'Votre chemin, un compagnon.\nLa ville devient plus simple à explorer.',
                                    style: TextStyle(fontSize: 16.5, color: C.ink, height: 1.35)),
                              ),
                            ),
                            const SizedBox(height: 14),
                            FadeSlideIn(
                              delay: const Duration(milliseconds: 200),
                              child: DogHero(dog: dog, height: hero),
                            ),
                            const SizedBox(height: 14),
                            // Le compagnon est un choix qu'on fait une fois : le changer demande une confirmation.
                            FadeSlideIn(
                              delay: const Duration(milliseconds: 260),
                              child: Container(
                                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                                decoration: BoxDecoration(
                                    color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
                                child: Row(children: [
                                  Dog(dog, size: 54, headOnly: true),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(dog.trait,
                                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18, color: C.ink)),
                                      const Text('Votre compagnon', style: TextStyle(fontSize: 13.5, color: C.grey)),
                                    ]),
                                  ),
                                  TextButton(
                                      onPressed: () => _askChange(context),
                                      child: const Text('Changer', style: TextStyle(fontWeight: FontWeight.w800))),
                                ]),
                              ),
                            ),
                          ]),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 12),
                  WoofButton("C'est parti avec votre compagnon",
                      icon: Icons.arrow_forward, onTap: () => go(context, const DestinationScreen())),
                  const SizedBox(height: 10),
                  const Footnote('Cartes et assistance IA simulées'),
                ]),
              );
            },
          ),
        ),
      );
}

class _CompanionCard extends StatelessWidget {
  final Companion dog;
  final bool selected;
  final VoidCallback onTap;
  final bool locked;
  const _CompanionCard({required this.dog, required this.selected, required this.onTap, this.locked = false});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.fromLTRB(6, 10, 6, 10),
          decoration: BoxDecoration(
            color: selected ? C.tint : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: selected ? C.green : Colors.transparent, width: 2.5),
            boxShadow: selected ? null : softShadow,
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Stack(clipBehavior: Clip.none, children: [
              Opacity(opacity: locked ? 0.55 : 1, child: Dog(dog, size: 58, headOnly: true)),
              if (locked)
                Positioned(
                  right: -4,
                  bottom: -2,
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: const BoxDecoration(color: C.deep, shape: BoxShape.circle),
                    child: const Icon(Icons.lock, size: 13, color: C.lime),
                  ),
                ),
            ]),
            const SizedBox(height: 4),
            Row(mainAxisAlignment: MainAxisAlignment.center, mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                child: Text(dog.trait,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14.5, color: C.ink)),
              ),
              if (selected) ...[
                const SizedBox(width: 4),
                const Icon(Icons.check_circle_outline, size: 17, color: C.green),
              ],
            ]),
          ]),
        ),
      );
}

/// Changer de compagnon, sans que ce soit facile : attente entre deux changements, confirmation, puis choix.
Future<void> _askChange(BuildContext context) async {
  final wait = await dogChangeWait(DateTime.now());
  if (!context.mounted) return;
  if (wait != null) {
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Pas tout de suite'),
        content: Text('Vous avez changé de compagnon récemment. Vous pourrez le refaire dans ${dogChangeWaitText(wait)}.'),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('D’accord'))],
      ),
    );
    return;
  }
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Changer de compagnon ?'),
      content: Text(
          'Vos voisins verront votre nouveau chien, sur vos balades comme dans le mode rencontre. '
          'Une fois changé, vous ne pourrez plus en changer pendant ${dogChangeWaitText(dogChangeCooldown)}.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Garder le mien')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Choisir un autre')),
      ],
    ),
  );
  if (ok != true || !context.mounted) return;
  final picked = await showModalBottomSheet<int>(
    context: context,
    isScrollControlled: true,
    backgroundColor: C.cream,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (c) => SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([appState, planService]),
        builder: (c, _) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              const Expanded(
                child: Text('Choisissez votre compagnon',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.green)),
              ),
              Text(planService.isPlus ? '${companions.length}' : '3 + ${companions.length - 3} avec Woof+',
                  style: const TextStyle(fontSize: 13.5, color: C.grey)),
            ]),
            const SizedBox(height: 12),
            Flexible(
              child: GridView.builder(
                shrinkWrap: true,
                itemCount: companions.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 0.82),
                itemBuilder: (_, i) {
                  final locked = companions[i].premium && !planService.isPlus;
                  return _CompanionCard(
                    dog: companions[i],
                    selected: i == appState.selected,
                    locked: locked,
                    onTap: () => locked ? openWoofPlus(context) : Navigator.pop(c, i),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    ),
  );
  if (picked == null || picked == appState.selected) return;
  appState.choose(picked);
  await markDogChanged(DateTime.now());
}
