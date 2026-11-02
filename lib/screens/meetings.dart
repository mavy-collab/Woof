import 'package:flutter/material.dart';
import '../services/alerts.dart';
import '../services/chat_service.dart';
import '../services/meeting_log.dart';
import '../services/nearby_service.dart';
import '../services/plan_service.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';
import 'chats.dart';
import 'woof_plus.dart';

String _two(int n) => n.toString().padLeft(2, '0');

String _time(DateTime d) {
  final l = d.toLocal();
  return '${_two(l.hour)}h${_two(l.minute)}';
}

/// « Aujourd'hui », « Hier » ou la date.
String _dayLabel(DateTime d, DateTime now) {
  final l = d.toLocal();
  final diff = DateTime(now.year, now.month, now.day).difference(DateTime(l.year, l.month, l.day)).inDays;
  if (diff == 0) return 'Aujourd’hui';
  if (diff == 1) return 'Hier';
  const months = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
  return '${l.day} ${months[l.month - 1]}${l.year == now.year ? '' : ' ${l.year}'}';
}

String _ago(DateTime d, DateTime now) {
  final m = now.difference(d).inMinutes;
  if (m < 1) return 'à l’instant';
  if (m < 60) return 'il y a $m min';
  if (m < 60 * 24) return 'il y a ${m ~/ 60} h';
  return 'il y a ${m ~/ (60 * 24)} j';
}

const _badgeIcons = {
  'first': Icons.pets,
  'ten': Icons.groups_outlined,
  'fifty': Icons.emoji_events_outlined,
  'friends': Icons.favorite_border,
  'explorer': Icons.explore_outlined,
  'streak3': Icons.local_fire_department_outlined,
  'streak7': Icons.whatshot,
  'pack': Icons.diversity_3,
};

/// « Mes rencontres » : le carnet des chiens croisés, la semaine, la meute, les badges et le rayon de détection.
/// Les abonnés Woof+ voient tout ; les autres voient leurs chiffres et leurs 3 dernières rencontres, le reste est
/// aperçu en grisé et se débloque avec Woof+.
class MeetingsScreen extends StatefulWidget {
  const MeetingsScreen({super.key});

  static const freeVisible = 3;

  @override
  State<MeetingsScreen> createState() => _MeetingsScreenState();
}

class _MeetingsScreenState extends State<MeetingsScreen> {
  @override
  void initState() {
    super.initState();
    // Les os reçus sont sous les yeux de l'utilisateur : la bulle rouge les oublie (après l'affichage de l'écran).
    WidgetsBinding.instance.addPostFrameCallback((_) => alerts.markBonesSeen());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Column(children: [
              const TopBar('Mes rencontres'),
              Expanded(
                child: ListenableBuilder(
                  listenable: Listenable.merge([meetingLog, planService, nearby, appState]),
                  builder: (context, _) {
                    final plus = planService.isPlus;
                    final now = DateTime.now();
                    final all = meetingLog.entries;
                    final stats = statsFor(all, now);
                    return ListView(padding: const EdgeInsets.only(top: 6, bottom: 8), children: [
                      FadeSlideIn(child: _Hero(stats: stats, now: now, plus: plus)),
                      const SizedBox(height: 14),
                      const _ChatsEntry(),
                      const SizedBox(height: 18),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 80),
                        child: _Gate(
                          plus: plus,
                          title: 'Cette semaine',
                          teaser: 'Votre activité des 7 derniers jours',
                          child: _WeekCard(stats: stats, now: now),
                        ),
                      ),
                      const SizedBox(height: 18),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 140),
                        child: _Gate(
                          plus: plus,
                          title: 'Ma meute',
                          teaser: 'Les ${companions.length} races de compagnons à croiser',
                          child: _PackCard(stats: stats),
                        ),
                      ),
                      const SizedBox(height: 18),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 200),
                        child: _Gate(
                          plus: plus,
                          title: 'Badges',
                          teaser: 'Huit défis à relever en balade',
                          child: _BadgesGrid(log: all, now: now),
                        ),
                      ),
                      const SizedBox(height: 18),
                      FadeSlideIn(delay: const Duration(milliseconds: 260), child: _RadiusCard(plus: plus)),
                      const SizedBox(height: 22),
                      _Timeline(entries: all, plus: plus, now: now),
                      const SizedBox(height: 18),
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 6),
                        child: Text(
                            'Ce carnet est lié à votre compte : il ne s’efface pas et vous seul le voyez. On n’y note que le prénom du propriétaire, la date et le quartier : jamais un point précis.',
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 12.5, color: C.grey, height: 1.35)),
                      ),
                    ]);
                  },
                ),
              ),
            ]),
          ),
        ),
      );
}

/// Le raccourci vers les discussions, avec le nombre de messages non lus.
class _ChatsEntry extends StatelessWidget {
  const _ChatsEntry();

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: chats,
        builder: (context, _) {
          final unread = chats.unread;
          return Pressable(
            onTap: () async {
              await Navigator.of(context).push(MaterialPageRoute(builder: (_) => const ChatsScreen()));
              chats.refresh();
            },
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
              decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
              child: Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: const BoxDecoration(color: C.tint, shape: BoxShape.circle),
                  child: const Icon(Icons.chat_bubble_outline, color: C.green, size: 21),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('Discussions', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.ink)),
                    Text(unread > 0 ? '$unread message${unread > 1 ? 's' : ''} non lu${unread > 1 ? 's' : ''}' : 'Un os ouvre la discussion',
                        style: const TextStyle(fontSize: 12.5, color: C.grey, height: 1.25)),
                  ]),
                ),
                if (unread > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(color: C.green, borderRadius: BorderRadius.circular(12)),
                    child: Text('$unread', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: Colors.white)),
                  ),
                const Icon(Icons.chevron_right, color: C.green),
              ]),
            ),
          );
        },
      );
}

/// Un bloc réservé à Woof+ : aperçu grisé et bouton pour débloquer, sinon le contenu.
class _Gate extends StatelessWidget {
  final bool plus;
  final String title, teaser;
  final Widget child;
  const _Gate({required this.plus, required this.title, required this.teaser, required this.child});

  @override
  Widget build(BuildContext context) {
    if (plus) return child;
    return Pressable(
      onTap: () => openWoofPlus(context),
      child: Stack(alignment: Alignment.center, children: [
        // Aperçu raccourci : le haut du bloc, grisé, sans prendre toute la hauteur.
        SizedBox(
          height: 150,
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.topCenter,
              maxHeight: double.infinity,
              child: Opacity(opacity: 0.28, child: IgnorePointer(child: child)),
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 18),
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: const BoxDecoration(color: C.plus, shape: BoxShape.circle),
              child: const Icon(Icons.lock_outline, color: Colors.white, size: 21),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: C.ink)),
                Text('$teaser · avec Woof+',
                    style: const TextStyle(fontSize: 12.5, color: C.grey, height: 1.25)),
              ]),
            ),
            const Icon(Icons.chevron_right, color: C.plus),
          ]),
        ),
      ]),
    );
  }
}

class _Hero extends StatelessWidget {
  final MeetingStats stats;
  final DateTime now;
  final bool plus;
  const _Hero({required this.stats, required this.now, required this.plus});

  @override
  Widget build(BuildContext context) {
    final dog = appState.dog;
    final last = stats.latest;
    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(30),
        gradient: const LinearGradient(
            begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2B7A5A), C.deep]),
        boxShadow: const [BoxShadow(color: Color(0x33174D39), blurRadius: 22, offset: Offset(0, 10))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 62,
            height: 62,
            decoration: BoxDecoration(
                color: C.tint, shape: BoxShape.circle, border: Border.all(color: plus ? C.plusOnDark : C.lime, width: 3)),
            child: ClipOval(child: Center(child: Dog(dog, size: 54, headOnly: true))),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Carnet de balades',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: Colors.white)),
              Text('avec ${dog.trait.toLowerCase()}', style: const TextStyle(fontSize: 14, color: Color(0xFFCFE0D2))),
            ]),
          ),
        ]),
        const SizedBox(height: 18),
        Row(children: [
          _Stat(value: stats.total, label: 'rencontres'),
          _Stat(value: stats.distinctDogs, label: 'copains'),
          _Stat(value: stats.streak, label: stats.streak > 1 ? 'jours d’affilée' : 'jour d’affilée'),
        ]),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(16)),
          child: Row(children: [
            const Icon(Icons.history, color: C.lime, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                  last == null
                      ? 'Activez la patte, puis allez vous promener : votre première rencontre vous attend.'
                      : 'Dernier croisé : ${last.dog}${last.place.isEmpty ? '' : ' · ${last.place}'} · ${_ago(last.at, now)}',
                  style: const TextStyle(fontSize: 13.5, color: Colors.white, height: 1.3)),
            ),
          ]),
        ),
        if (stats.topPlace.isNotEmpty) ...[
          const SizedBox(height: 8),
          Row(children: [
            const Icon(Icons.place_outlined, color: C.lime, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: Text('Votre quartier favori : ${stats.topPlace}',
                  style: const TextStyle(fontSize: 13, color: Color(0xFFCFE0D2))),
            ),
          ]),
        ],
      ]),
    );
  }
}

class _Stat extends StatelessWidget {
  final int value;
  final String label;
  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: value.toDouble()),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutCubic,
            builder: (_, v, _) => Text('${v.round()}',
                style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w800, color: Colors.white, height: 1.05)),
          ),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: Color(0xFFCFE0D2))),
        ]),
      );
}

class _Card extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;
  const _Card({required this.title, this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), boxShadow: softShadow),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.ink)),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!, style: const TextStyle(fontSize: 13, color: C.grey)),
          ],
          const SizedBox(height: 14),
          child,
        ]),
      );
}

class _WeekCard extends StatelessWidget {
  final MeetingStats stats;
  final DateTime now;
  const _WeekCard({required this.stats, required this.now});

  @override
  Widget build(BuildContext context) {
    const letters = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];
    final week = stats.lastWeek;
    final max = week.fold<int>(0, (a, b) => b > a ? b : a);
    final total = week.fold<int>(0, (a, b) => a + b);
    return _Card(
      title: 'Cette semaine',
      subtitle: total == 0 ? 'Aucune rencontre sur les 7 derniers jours' : '$total rencontre${total > 1 ? 's' : ''} sur les 7 derniers jours',
      child: SizedBox(
        height: 110,
        child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Text(week[i] == 0 ? '' : '${week[i]}',
                    style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, color: C.green)),
                const SizedBox(height: 3),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 500),
                  curve: Curves.easeOutCubic,
                  width: 22,
                  height: week[i] == 0 || max == 0 ? 6 : 8 + 56.0 * week[i] / max,
                  decoration: BoxDecoration(
                    color: week[i] == 0 ? C.line : (i == 6 ? C.green : C.lime),
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                const SizedBox(height: 6),
                Text(letters[now.subtract(Duration(days: 6 - i)).weekday - 1],
                    style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: i == 6 ? FontWeight.w800 : FontWeight.w600,
                        color: i == 6 ? C.ink : C.grey)),
              ]),
            ),
        ]),
      ),
    );
  }
}

class _PackCard extends StatelessWidget {
  final MeetingStats stats;
  const _PackCard({required this.stats});

  static const _grey = ColorFilter.matrix(<double>[
    0.33, 0.33, 0.33, 0, 0, //
    0.33, 0.33, 0.33, 0, 0,
    0.33, 0.33, 0.33, 0, 0,
    0, 0, 0, 1, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final met = companions.where((c) => (stats.perCompanion[c.name] ?? 0) > 0).length;
    return _Card(
      title: 'Ma meute',
      subtitle: '$met sur ${companions.length} races croisées',
      child: Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
              value: met / companions.length, minHeight: 6, color: C.green, backgroundColor: C.line),
        ),
        const SizedBox(height: 14),
        GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.92,
          children: [
            // Avec 50 races, on montre celles déjà croisées, puis une seule case pour toutes les autres.
            for (final c in companions.where((c) => (stats.perCompanion[c.name] ?? 0) > 0))
              Builder(builder: (_) {
                final n = stats.perCompanion[c.name] ?? 0;
                final head = Dog(c, size: 56, headOnly: true);
                return Container(
                  decoration: BoxDecoration(
                    color: n > 0 ? C.tint : const Color(0xFFF4F2EA),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: n > 0 ? C.green : Colors.transparent, width: 1.5),
                  ),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Stack(alignment: Alignment.center, children: [
                      n > 0 ? head : Opacity(opacity: 0.5, child: ColorFiltered(colorFilter: _grey, child: head)),
                      if (n == 0) const Icon(Icons.help_outline, color: C.grey, size: 22),
                    ]),
                    const SizedBox(height: 4),
                    Text(n > 0 ? c.trait : '???',
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: n > 0 ? C.ink : C.grey)),
                    Text(n > 0 ? '× $n' : (c.premium ? 'Woof+' : ' '),
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w700, color: c.premium && n == 0 ? C.plus : C.green)),
                  ]),
                );
              }),
            if (met < companions.length)
              Container(
                decoration: BoxDecoration(color: const Color(0xFFF4F2EA), borderRadius: BorderRadius.circular(18)),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  const Icon(Icons.help_outline, color: C.grey, size: 28),
                  const SizedBox(height: 4),
                  Text('${companions.length - met} à croiser',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800, color: C.grey)),
                ]),
              ),
          ],
        ),
      ]),
    );
  }
}

class _BadgesGrid extends StatelessWidget {
  final List<MeetingEntry> log;
  final DateTime now;
  const _BadgesGrid({required this.log, required this.now});

  @override
  Widget build(BuildContext context) {
    final badges = badgesFor(log, now);
    final won = badges.where((b) => b.earned).length;
    return _Card(
      title: 'Badges',
      subtitle: '$won sur ${badges.length} gagnés',
      child: LayoutBuilder(builder: (context, c) {
        final w = (c.maxWidth - 10) / 2;
        return Wrap(spacing: 10, runSpacing: 10, children: [
          for (final b in badges) SizedBox(width: w, child: _BadgeTile(b)),
        ]);
      }),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  final MeetingBadge badge;
  const _BadgeTile(this.badge);

  @override
  Widget build(BuildContext context) {
    final on = badge.earned;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: on ? C.lime.withValues(alpha: 0.55) : const Color(0xFFF4F2EA),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(color: on ? C.green : Colors.white, shape: BoxShape.circle),
            child: Icon(_badgeIcons[badge.id] ?? Icons.star_outline, size: 20, color: on ? Colors.white : C.grey),
          ),
          const Spacer(),
          if (on) const Icon(Icons.check_circle, color: C.green, size: 20),
        ]),
        const SizedBox(height: 8),
        Text(badge.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800, color: on ? C.deep : C.ink)),
        const SizedBox(height: 2),
        Text(badge.hint, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.grey, height: 1.25)),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
              value: badge.progress, minHeight: 5, color: C.green, backgroundColor: Colors.white),
        ),
        const SizedBox(height: 4),
        Text('${badge.value > badge.goal ? badge.goal : badge.value} / ${badge.goal}',
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: C.grey)),
      ]),
    );
  }
}

class _RadiusCard extends StatelessWidget {
  final bool plus;
  const _RadiusCard({required this.plus});

  @override
  Widget build(BuildContext context) => _Card(
        title: 'Rayon de rencontre',
        subtitle: plus
            ? 'À quelle distance voulez-vous être prévenu ?'
            : 'Gratuit : ${NearbyService.freeRadius} m. Avec Woof+, choisissez 25 m ou 100 m.',
        child: Row(children: [
          for (final r in NearbyService.radii)
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: r == NearbyService.radii.last ? 0 : 8),
                child: Pressable(
                  onTap: () {
                    if (plus || r == NearbyService.freeRadius) {
                      nearby.setRadius(r);
                    } else {
                      openWoofPlus(context);
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: nearby.radius == r ? C.green : C.tint,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      if (!plus && r != NearbyService.freeRadius) ...[
                        const Icon(Icons.lock_outline, size: 14, color: C.grey),
                        const SizedBox(width: 4),
                      ],
                      Text('$r m',
                          style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                              color: nearby.radius == r ? Colors.white : C.ink)),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      );
}

/// Les rencontres, jour par jour. Les non-abonnés voient les [MeetingsScreen.freeVisible] plus récentes.
class _Timeline extends StatelessWidget {
  final List<MeetingEntry> entries;
  final bool plus;
  final DateTime now;
  const _Timeline({required this.entries, required this.plus, required this.now});

  @override
  Widget build(BuildContext context) {
    final shown = plus ? entries : entries.take(MeetingsScreen.freeVisible).toList();
    final children = <Widget>[];
    String? current;
    for (final e in shown) {
      final label = _dayLabel(e.at, now);
      if (label != current) {
        current = label;
        children.add(Padding(
          padding: EdgeInsets.only(top: children.isEmpty ? 0 : 12, bottom: 8),
          child: Text(label.toUpperCase(),
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: 0.9, color: C.grey)),
        ));
      }
      children.add(_EntryTile(e));
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('Mon carnet (${entries.length})',
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: C.ink)),
      const SizedBox(height: 12),
      if (entries.isEmpty)
        Container(
          padding: const EdgeInsets.all(20),
          width: double.infinity,
          decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(22), boxShadow: softShadow),
          child: const Column(children: [
            Icon(Icons.pets, color: C.green, size: 34),
            SizedBox(height: 10),
            Text('Aucune rencontre pour l’instant.\nActivez la patte en haut de l’écran de destination, puis allez vous promener !',
                textAlign: TextAlign.center, style: mutedStyle),
          ]),
        ),
      ...children,
      if (!plus && entries.length > MeetingsScreen.freeVisible)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Pressable(
            onTap: () => openWoofPlus(context),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(18)),
              child: Row(children: [
                const Icon(Icons.lock_outline, color: C.green, size: 22),
                const SizedBox(width: 12),
                Expanded(
                  child: Text('${entries.length - MeetingsScreen.freeVisible} autres rencontres vous attendent avec Woof+',
                      style: const TextStyle(fontWeight: FontWeight.w800, color: C.ink, fontSize: 14.5)),
                ),
                const Icon(Icons.chevron_right, color: C.green),
              ]),
            ),
          ),
        ),
    ]);
  }
}

class _EntryTile extends StatelessWidget {
  final MeetingEntry e;
  const _EntryTile(this.e);

  @override
  Widget build(BuildContext context) {
    final companion = companions.firstWhere((c) => c.name == e.companion, orElse: () => companions.first);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20), boxShadow: softShadow),
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(color: C.tint, shape: BoxShape.circle),
            child: ClipOval(child: Center(child: Dog(companion, size: 44, headOnly: true))),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(e.dog, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5, color: C.ink)),
              Text('${switch (e.kind) {
                'bone_sent' => 'Os envoyé · ',
                'bone_received' => 'Os reçu · ',
                _ => '',
              }}${companion.trait}${e.place.isEmpty ? '' : ' · ${e.place}'}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: C.green)),
            ]),
          ),
          Text(_time(e.at), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: C.grey)),
        ]),
      ),
    );
  }
}
