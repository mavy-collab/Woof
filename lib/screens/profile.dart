import 'package:flutter/material.dart';
import '../config.dart';
import '../services/backend.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/account.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';
import 'permissions.dart';

/// Profil — étape 3 sur 3 : prénom, avatar, compagnon préféré.
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});
  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  late final _name = TextEditingController(text: appState.userName);

  bool _nameOk(String v) => v.trim().isNotEmpty;

  bool _busy = false;

  /// Enregistre prénom, avatar et compagnon préféré dans la base, puis passe aux autorisations.
  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      appState.update(() => appState.userName = _name.text.trim());
      await backend.saveProfile(appState.toProfile());
      if (mounted) go(context, const PermissionsScreen());
    } on BackendFailure catch (e) {
      if (mounted) showWoofMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: appState,
        builder: (context, _) {
          final dog = appState.dog;
          final initial = _name.text.trim().isEmpty ? '?' : _name.text.trim()[0].toUpperCase();
          return AccountScaffold(
            title: 'Votre profil',
            body: [
              const Eyebrow('VOTRE COMPTE · 3 SUR 3'),
              const SizedBox(height: 12),
              const AccountHeading('Faisons\nconnaissance.', 'Un prénom, un compagnon… et une équipe prête à explorer.'),
              const SizedBox(height: 24),
              FadeSlideIn(
                delay: const Duration(milliseconds: 120),
                child: Row(children: [
                  Pressable(
                    onTap: () => appState.update(() => appState.avatarIsInitial = !appState.avatarIsInitial),
                    child: SizedBox(
                      width: 88,
                      height: 88,
                      child: Stack(children: [
                        Container(
                          width: 82,
                          height: 82,
                          decoration: const BoxDecoration(color: C.tint, shape: BoxShape.circle),
                          alignment: Alignment.center,
                          child: appState.avatarIsInitial
                              ? Text(initial,
                                  style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w700, color: C.green))
                              : Dog(dog, size: 64, headOnly: true),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                                color: C.green, shape: BoxShape.circle, border: Border.all(color: C.cream, width: 3)),
                            child: const Icon(Icons.edit, color: Colors.white, size: 16),
                          ),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Votre avatar', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17, color: C.ink)),
                      const SizedBox(height: 4),
                      Pressable(
                        onTap: () => appState.update(() => appState.avatarIsInitial = !appState.avatarIsInitial),
                        child: const Text('Choisir un avatar',
                            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: C.green)),
                      ),
                      const SizedBox(height: 4),
                      const Text('À votre image, sans photo obligatoire.', style: TextStyle(fontSize: 13.5, color: C.grey)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 24),
              WoofField(
                label: 'Prénom',
                controller: _name,
                isValid: _nameOk,
                capitalization: TextCapitalization.words,
                action: TextInputAction.done,
                onChanged: (_) => setState(() {}),
              ),
              const SizedBox(height: 26),
              const Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Text('Votre compagnon préféré', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: C.ink)),
                Text('3 compagnons', style: TextStyle(fontSize: 13.5, color: C.grey)),
              ]),
              const SizedBox(height: 12),
              Row(children: [
                for (var i = 0; i < freeCompanions.length; i++) ...[
                  if (i > 0) const SizedBox(width: 10),
                  Expanded(
                    child: _DogCard(dog: freeCompanions[i], selected: i == appState.selected, onTap: () => appState.choose(i)),
                  ),
                ],
              ]),
              const SizedBox(height: 12),
              Text('Ce compagnon vous accompagnera par défaut. Vous pourrez en changer à tout moment, sans rien perdre de vos balades.',
                  style: const TextStyle(fontSize: 14, color: C.grey, height: 1.4)),
            ],
            bottom: [
              WoofButton('Continuer avec ce compagnon',
                  icon: Icons.arrow_forward,
                  busy: _busy,
                  onTap: _nameOk(_name.text) ? _save : null),
              const SizedBox(height: 10),
              if (!Config.hasBackend) const Center(child: Footnote('Mode démo · profil non enregistré')),
            ],
          );
        },
      );
}

class _DogCard extends StatelessWidget {
  final Companion dog;
  final bool selected;
  final VoidCallback onTap;
  const _DogCard({required this.dog, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.fromLTRB(4, 12, 4, 12),
          decoration: BoxDecoration(
            color: selected ? C.tint : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: selected ? C.green : C.line, width: selected ? 2.5 : 1.5),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Dog(dog, size: 78),
            const SizedBox(height: 2),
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
