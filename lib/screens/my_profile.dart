import 'package:flutter/material.dart';
import '../config.dart';
import '../services/backend.dart';
import '../services/navigation.dart';
import '../services/plan_service.dart';
import '../services/session.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/account.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';
import 'welcome.dart';
import 'woof_plus.dart';

/// Demande confirmation, ferme la session, puis revient à l'écran d'accueil.
Future<void> confirmLogout(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Se déconnecter ?'),
      content: const Text(
          'Vous devrez vous reconnecter pour retrouver votre compte. Votre carnet de rencontres de ce téléphone sera effacé.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Rester')),
        TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Se déconnecter')),
      ],
    ),
  );
  if (ok != true) return;
  final done = await endSession();
  final nav = navigatorKey.currentState;
  if (!done) {
    if (context.mounted) showWoofMessage(context, 'Déconnexion impossible pour le moment. Vérifiez votre connexion et réessayez.');
    return;
  }
  nav?.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const WelcomeScreen()), (_) => false);
}

/// Mot à recopier pour confirmer la suppression du compte.
const deleteWord = 'SUPPRIMER';

/// Suppression définitive du compte : on explique ce qui disparaît et on demande de recopier un mot.
Future<void> confirmDeleteAccount(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) {
      final word = TextEditingController();
      return StatefulBuilder(
        builder: (c, setState) => AlertDialog(
          title: const Text('Supprimer votre compte ?'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text(
                'Cette action est définitive. Votre compte, votre prénom, votre compagnon, votre historique, vos favoris, '
                'vos balades proposées et vos abonnements Woof+ seront effacés, et personne ne pourra les récupérer.'),
            const SizedBox(height: 14),
            Text('Pour confirmer, écrivez $deleteWord :'),
            const SizedBox(height: 8),
            TextField(
              controller: word,
              autofocus: true,
              textCapitalization: TextCapitalization.characters,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Annuler')),
            TextButton(
              onPressed: word.text.trim().toUpperCase() == deleteWord ? () => Navigator.pop(c, true) : null,
              child: const Text('Supprimer définitivement'),
            ),
          ],
        ),
      );
    },
  );
  if (ok != true) return;
  try {
    await deleteAccountAndData();
  } on BackendFailure catch (e) {
    if (context.mounted) showWoofMessage(context, e.message);
    return;
  }
  navigatorKey.currentState?.pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const WelcomeScreen()), (_) => false);
}

/// « Mon profil » : prénom, compagnon, offre, et déconnexion.
class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key});
  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  late final _name = TextEditingController(text: appState.userName);
  bool _busy = false;

  bool get _changed => _name.text.trim().isNotEmpty && _name.text.trim() != appState.userName.trim();

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      appState.update(() => appState.userName = _name.text.trim());
      if (backend.currentUser != null) await backend.saveProfile(appState.toProfile());
      if (mounted) showWoofMessage(context, 'Profil enregistré.', error: false);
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

  String _date(DateTime d) {
    final l = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(l.day)}/${two(l.month)}/${l.year}';
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Column(children: [
              const TopBar('Mon profil'),
              Expanded(
                child: ListenableBuilder(
                  listenable: Listenable.merge([appState, planService]),
                  builder: (context, _) {
                    final dog = appState.dog;
                    final plus = planService.isPlus;
                    final email = backend.currentUser?.email ?? appState.email;
                    final until = planService.plusUntil;
                    return ListView(padding: const EdgeInsets.only(top: 8, bottom: 8), children: [
                      Container(
                        padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
                        decoration: BoxDecoration(color: C.deep, borderRadius: BorderRadius.circular(28)),
                        child: Row(children: [
                          Container(
                            width: 84,
                            height: 84,
                            decoration: BoxDecoration(
                                color: C.tint,
                                shape: BoxShape.circle,
                                border: Border.all(color: plus ? C.plusOnDark : C.lime, width: 3)),
                            child: ClipOval(child: Center(child: Dog(dog, size: 72, headOnly: true))),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(appState.userName.trim().isEmpty ? 'Vous' : appState.userName.trim(),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white)),
                              if (email.isNotEmpty)
                                Text(email,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13.5, color: Color(0xFFCFE0D2))),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                decoration: BoxDecoration(
                                    color: plus ? C.plus : Colors.white24, borderRadius: BorderRadius.circular(12)),
                                child: Text(plus ? 'Woof+' : 'Offre gratuite',
                                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: Colors.white)),
                              ),
                            ]),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 22),
                      const Text('Prénom', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.ink)),
                      const SizedBox(height: 10),
                      WoofField(
                        label: 'Prénom',
                        controller: _name,
                        isValid: (v) => v.trim().isNotEmpty,
                        capitalization: TextCapitalization.words,
                        action: TextInputAction.done,
                        onChanged: (_) => setState(() {}),
                      ),
                      const SizedBox(height: 12),
                      WoofButton('Enregistrer', icon: Icons.check, busy: _busy, onTap: _changed ? _save : null),
                      const SizedBox(height: 24),
                      _Row(
                        icon: Icons.pets,
                        title: 'Compagnon : ${dog.trait.toLowerCase()}',
                        subtitle: dog.trait,
                      ),
                      const SizedBox(height: 10),
                      _Row(
                        icon: Icons.auto_awesome,
                        title: plus ? 'Vous êtes Woof+' : 'Passer à Woof+',
                        subtitle: plus
                            ? (until == null ? 'Merci de votre soutien.' : 'Valable jusqu’au ${_date(until)}')
                            : 'Vidéos sans limite, six compagnons, carnet de rencontres complet…',
                        onTap: () => openWoofPlus(context),
                      ),
                      const SizedBox(height: 28),
                      Pressable(
                        onTap: () => confirmLogout(context),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(color: C.plus, width: 2)),
                          child: const Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.logout, color: C.plus, size: 22),
                            SizedBox(width: 10),
                            Text('Se déconnecter',
                                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: C.plus)),
                          ]),
                        ),
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () => confirmDeleteAccount(context),
                        child: const Text('Supprimer mon compte', style: TextStyle(color: C.grey, fontWeight: FontWeight.w700)),
                      ),
                      if (!Config.hasBackend) ...[
                        const SizedBox(height: 14),
                        const Center(child: Footnote('Mode démo · rien n’est enregistré')),
                      ],
                    ]);
                  },
                ),
              ),
            ]),
          ),
        ),
      );
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String title, subtitle;
  final VoidCallback? onTap;
  const _Row({required this.icon, required this.title, required this.subtitle, this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: softShadow),
          child: Row(children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(15)),
              child: Icon(icon, color: C.green),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.ink)),
                Text(subtitle, style: const TextStyle(fontSize: 13, color: C.grey, height: 1.3)),
              ]),
            ),
            if (onTap != null) const Icon(Icons.chevron_right, color: C.grey),
          ]),
        ),
      );
}
