import 'package:flutter/material.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';
import 'home.dart';

class PermissionsScreen extends StatelessWidget {
  const PermissionsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: C.bg,
        body: SafeArea(
          child: ListenableBuilder(
            listenable: appState,
            builder: (_, _) => Padding(
              padding: const EdgeInsets.all(24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SizedBox(height: 16),
                const Text('ÉTAPE 1 SUR 2',
                    style: TextStyle(color: C.grey, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                const SizedBox(height: 8),
                const Text('Pour que ton chien\npuisse te guider', style: titleStyle),
                const SizedBox(height: 24),
                _Tile(Icons.photo_camera_outlined, 'Caméra', 'Pour afficher le chien dans ta rue.',
                    appState.camera, (v) => appState.update(() => appState.camera = v)),
                _Tile(Icons.location_on_outlined, 'Position', 'Pour calculer ton itinéraire.',
                    appState.location, (v) => appState.update(() => appState.location = v)),
                _Tile(Icons.graphic_eq, 'Micro et voix', 'Facultatif · guidage vocal.',
                    appState.voice, (v) => appState.update(() => appState.voice = v)),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration:
                      BoxDecoration(color: C.peach, borderRadius: BorderRadius.circular(24)),
                  child: const Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Icon(Icons.warning_amber_rounded, color: C.navy, size: 30),
                    SizedBox(width: 16),
                    Expanded(
                        child: Text(
                            "Reste attentif à ton environnement. Ton chien s'arrête aux passages piétons, mais c'est toi qui décides quand traverser.",
                            style: TextStyle(fontSize: 16, color: C.navy, height: 1.4))),
                  ]),
                ),
                const SizedBox(height: 16),
                const Text(
                    'Les images de ta caméra sont traitées sur ton téléphone et ne sont jamais enregistrées.',
                    style: TextStyle(color: C.grey, fontSize: 15, height: 1.4)),
                const Spacer(),
                // TODO: demander les vraies permissions (permission_handler)
                PrimaryButton("J'ai compris, continuer",
                    onTap: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => const CompanionScreen()))),
              ]),
            ),
          ),
        ),
      );
}

class _Tile extends StatelessWidget {
  final IconData icon;
  final String title, sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _Tile(this.icon, this.title, this.sub, this.value, this.onChanged);

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(16),
        decoration: card(),
        child: Row(children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(color: C.blueSoft, borderRadius: BorderRadius.circular(18)),
            child: Icon(icon, color: C.blue),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: C.navy)),
              Text(sub, style: const TextStyle(color: C.grey, fontSize: 15)),
            ]),
          ),
          Switch(
              value: value,
              onChanged: onChanged,
              activeTrackColor: C.navy,
              activeThumbColor: Colors.white),
        ]),
      );
}

class CompanionScreen extends StatefulWidget {
  const CompanionScreen({super.key});
  @override
  State<CompanionScreen> createState() => _CompanionScreenState();
}

class _CompanionScreenState extends State<CompanionScreen> {
  late final _name = TextEditingController(text: appState.dogName);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListenableBuilder(
            listenable: appState,
            builder: (_, _) {
              final dogName = appState.dogName.trim().isEmpty ? appState.breed.name : appState.dogName.trim();
              return Padding(
                padding: const EdgeInsets.all(24),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: ListView(children: [
                      const SizedBox(height: 16),
                      const Text('ÉTAPE 2 SUR 2',
                          style: TextStyle(
                              color: C.grey, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
                      const SizedBox(height: 8),
                      const Text('Choisis ton compagnon', style: titleStyle),
                      const SizedBox(height: 20),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 14,
                        crossAxisSpacing: 14,
                        childAspectRatio: 1.15,
                        children: [
                          for (var i = 0; i < breeds.length; i++) _BreedCard(i, onPick: (i) {
                            appState.pickBreed(i);
                            _name.text = breeds[i].name;
                          }),
                        ],
                      ),
                      const SizedBox(height: 24),
                      const Text("Comment s'appelle-t-il ?",
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.navy)),
                      const SizedBox(height: 10),
                      TextField(
                          controller: _name,
                          onChanged: (v) => appState.update(() => appState.dogName = v)),
                      const SizedBox(height: 24),
                      const Text('Vitesse de marche',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.navy)),
                      const SizedBox(height: 10),
                      Row(children: [
                        for (final s in WalkSpeed.values)
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: SizedBox(
                                    width: double.infinity,
                                    child: Text(
                                        s.name[0].toUpperCase() + s.name.substring(1),
                                        textAlign: TextAlign.center)),
                                selected: appState.speed == s,
                                onSelected: (_) => appState.update(() => appState.speed = s),
                                selectedColor: C.navy,
                                showCheckmark: false,
                                labelStyle: TextStyle(
                                    fontSize: 16,
                                    fontWeight: appState.speed == s ? FontWeight.w800 : FontWeight.w400,
                                    color: appState.speed == s ? Colors.white : C.navy),
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(18),
                                    side: const BorderSide(color: C.border, width: 1.5)),
                              ),
                            ),
                          ),
                      ]),
                    ]),
                  ),
                  PrimaryButton('C\'est parti avec $dogName',
                      onTap: () => Navigator.pushAndRemoveUntil(
                          context,
                          MaterialPageRoute(builder: (_) => const MainShell()),
                          (_) => false)),
                ]),
              );
            },
          ),
        ),
      );
}

class _BreedCard extends StatelessWidget {
  final int i;
  final ValueChanged<int> onPick;
  const _BreedCard(this.i, {required this.onPick});

  @override
  Widget build(BuildContext context) {
    final b = breeds[i];
    final sel = appState.breedIndex == i;
    return InkWell(
      onTap: () => onPick(i),
      borderRadius: BorderRadius.circular(26),
      child: Container(
        decoration: BoxDecoration(
          color: sel ? C.peach : Colors.white,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: sel ? C.navy : const Color(0xFFE6EAF2), width: sel ? 2.5 : 1.5),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Dog(color: Color(b.color), dark: Color(b.dark), size: 90),
          const SizedBox(height: 10),
          Text(b.name,
              style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: C.navy)),
          Text(b.trait, style: const TextStyle(color: C.grey, fontSize: 15)),
        ]),
      ),
    );
  }
}
