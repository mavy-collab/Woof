import 'package:flutter/material.dart';
import '../config.dart';
import '../services/plan_service.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';

/// Ouvre l'écran de présentation de Woof+.
Future<void> openWoofPlus(BuildContext context) => go(context, const WoofPlusScreen());

/// Écran Woof+ : ce que l'abonnement apporte, et le bouton pour s'abonner.
class WoofPlusScreen extends StatefulWidget {
  const WoofPlusScreen({super.key});
  @override
  State<WoofPlusScreen> createState() => _WoofPlusScreenState();
}

class _WoofPlusScreenState extends State<WoofPlusScreen> {
  bool _busy = false;

  Future<void> _subscribe() async {
    setState(() => _busy = true);
    try {
      await planService.purchase();
      await planService.refresh();
    } on PlanFailure catch (e) {
      if (mounted) showWoofMessage(context, e.message, error: false);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListenableBuilder(
            listenable: planService,
            builder: (context, _) {
              final plus = planService.isPlus;
              final premium = companions.where((c) => c.premium).toList();
              return Column(children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: RoundIcon(Icons.close, size: 46, onTap: () => Navigator.maybePop(context)),
                  ),
                ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                    children: [
                      // En-tête : le nom de l'offre.
                      Container(
                        padding: const EdgeInsets.fromLTRB(22, 24, 22, 24),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(28),
                          gradient: const LinearGradient(
                              begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2B7A5A), C.deep]),
                        ),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(color: C.lime, borderRadius: BorderRadius.circular(20)),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              const Icon(Icons.auto_awesome, size: 16, color: C.deep),
                              const SizedBox(width: 6),
                              Text(plus ? 'VOTRE OFFRE' : 'NOUVEAU',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: C.deep, letterSpacing: 0.8)),
                            ]),
                          ),
                          const SizedBox(height: 14),
                          const Text('Woof+',
                              style: TextStyle(fontSize: 44, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -1)),
                          const SizedBox(height: 4),
                          Text(plus ? 'Merci de soutenir Woof !' : (Config.videoEnabled ? 'Filmez plus. Choisissez plus de compagnons.' : 'Choisissez plus de compagnons.'),
                              style: const TextStyle(fontSize: 17, color: Color(0xFFCFE0D2), height: 1.3)),
                        ]),
                      ),
                      const SizedBox(height: 18),
                      if (Config.videoEnabled) ...[
                        _Benefit(
                          icon: Icons.videocam_outlined,
                          title: 'Vidéos sans limite',
                          text: 'Gratuit : ${PlanService.freeVideoSeconds ~/ 60} minutes de vidéo par mois. '
                              'Avec Woof+, filmez autant de chemins que vous voulez, sauvegardés en ligne.',
                        ),
                        const SizedBox(height: 10),
                      ],
                      _Benefit(
                        icon: Icons.pets,
                        title: '${premium.length} compagnons en plus',
                        text: '${premium.length} nouvelles têtes, chacune avec son caractère, rejoignent les 3 compagnons offerts.',
                        extra: Row(children: [
                          for (final c in premium.take(4)) ...[
                            Container(
                              width: 54,
                              height: 54,
                              margin: const EdgeInsets.only(right: 10),
                              decoration: BoxDecoration(
                                color: C.cream,
                                shape: BoxShape.circle,
                                border: Border.all(color: C.line, width: 1.5),
                              ),
                              child: ClipOval(child: Center(child: Dog(c, size: 46, headOnly: true))),
                            ),
                          ],
                        ]),
                      ),
                      const SizedBox(height: 10),
                      const _Benefit(
                        icon: Icons.favorite_border,
                        title: 'Vous faites vivre Woof',
                        text: 'L’abonnement paie les cartes et les serveurs qui font marcher l’appli.',
                      ),
                      const SizedBox(height: 10),
                      const _Benefit(
                        icon: Icons.hourglass_empty,
                        title: 'Bientôt',
                        text: 'Donner un nom personnalisé à votre chien, et d’autres surprises.',
                        soon: true,
                      ),
                      if (plus && planService.plusUntil != null) ...[
                        const SizedBox(height: 14),
                        Text('Votre abonnement est valable jusqu’au ${_date(planService.plusUntil!)}.',
                            textAlign: TextAlign.center, style: mutedStyle),
                      ],
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
                  child: Column(children: [
                    if (plus)
                      WoofButton('Vous êtes Woof+', icon: Icons.check, onTap: () => Navigator.maybePop(context))
                    else
                      WoofButton(PlanService.billingReady ? 'Passer à Woof+' : 'Bientôt disponible',
                          icon: Icons.auto_awesome,
                          busy: _busy,
                          onTap: PlanService.billingReady ? _subscribe : null),
                    if (!plus && !PlanService.billingReady) ...[
                      const SizedBox(height: 10),
                      const Footnote('Le paiement n’est pas encore ouvert.'),
                    ],
                  ]),
                ),
              ]);
            },
          ),
        ),
      );

  String _date(DateTime d) {
    final l = d.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(l.day)}/${two(l.month)}/${l.year}';
  }
}

class _Benefit extends StatelessWidget {
  final IconData icon;
  final String title, text;
  final Widget? extra;
  final bool soon;
  const _Benefit({required this.icon, required this.title, required this.text, this.extra, this.soon = false});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: soon ? const Color(0xFFF1EFE6) : Colors.white,
          borderRadius: BorderRadius.circular(22),
          boxShadow: soon ? null : softShadow,
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(15)),
            child: Icon(icon, color: C.green, size: 24),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5, color: C.ink)),
              const SizedBox(height: 3),
              Text(text, style: const TextStyle(fontSize: 14, color: C.grey, height: 1.35)),
              if (extra != null) ...[const SizedBox(height: 12), extra!],
            ]),
          ),
        ]),
      );
}
