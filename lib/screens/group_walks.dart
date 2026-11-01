import 'dart:async';
import 'package:flutter/material.dart';
import '../services/backend.dart';
import '../services/directions_service.dart';
import '../services/group_walks.dart';
import '../services/location_service.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/account.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';
import 'itinerary.dart';

Companion _companion(String name) => companions.firstWhere((c) => c.name == name, orElse: () => companions.first);

Widget _dogBadge(String companion, {double size = 52}) => Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: C.tint,
        shape: BoxShape.circle,
        border: Border.all(color: C.lime, width: 2.5),
      ),
      child: ClipOval(child: Center(child: Dog(_companion(companion), size: size - 8, headOnly: true))),
    );

/// « Balades du quartier » : les balades en groupe proposées autour de soi, et la possibilité d'en proposer une.
class GroupWalksScreen extends StatefulWidget {
  const GroupWalksScreen({super.key});
  @override
  State<GroupWalksScreen> createState() => _GroupWalksScreenState();
}

class _GroupWalksScreenState extends State<GroupWalksScreen> {
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!userLocation.real) await userLocation.refresh();
    await groupWalks.refresh();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
            child: Column(children: [
              const TopBar('Balades du quartier'),
              Expanded(
                child: ListenableBuilder(
                  listenable: groupWalks,
                  builder: (context, _) {
                    final walks = groupWalks.walks;
                    final now = DateTime.now();
                    return RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(padding: const EdgeInsets.only(top: 8, bottom: 8), children: [
                        const Text('Marchez en bonne compagnie. Proposez une balade ou rejoignez celle d’un voisin.',
                            style: mutedStyle),
                        const SizedBox(height: 14),
                        SizedBox(
                          height: 42,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            clipBehavior: Clip.none,
                            itemCount: GroupWalks.radii.length,
                            separatorBuilder: (_, _) => const SizedBox(width: 8),
                            itemBuilder: (_, i) {
                              final km = GroupWalks.radii[i];
                              final on = km == groupWalks.radiusKm;
                              return Pressable(
                                onTap: () => groupWalks.setRadius(km),
                                child: Container(
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(horizontal: 18),
                                  decoration: BoxDecoration(
                                    color: on ? C.green : Colors.white,
                                    borderRadius: BorderRadius.circular(21),
                                    border: Border.all(color: on ? C.green : C.line, width: 1.5),
                                  ),
                                  child: Text('Dans $km km',
                                      style: TextStyle(
                                          fontSize: 14.5, fontWeight: FontWeight.w700, color: on ? Colors.white : C.ink)),
                                ),
                              );
                            },
                          ),
                        ),
                        const SizedBox(height: 6),
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          activeThumbColor: C.green,
                          title: const Text('Me prévenir des nouvelles balades',
                              style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: C.ink)),
                          subtitle: const Text('Une bannière apparaît quand l’appli est ouverte.',
                              style: TextStyle(fontSize: 13.5, color: C.grey)),
                          value: groupWalks.alerts,
                          onChanged: groupWalks.setAlerts,
                        ),
                        const SizedBox(height: 16),
                        WoofButton('Proposer une balade',
                            icon: Icons.add_circle_outline,
                            onTap: groupWalks.error != null && !userLocation.real
                                ? null
                                : () async {
                                    final done = await go<bool>(context, const CreateWalkScreen());
                                    if (done == true && context.mounted) {
                                      showWoofMessage(context, 'Balade proposée. Vos voisins vont la voir.', error: false);
                                    }
                                  }),
                        const SizedBox(height: 18),
                        if (groupWalks.loading && walks.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 40),
                            child: Center(child: CircularProgressIndicator(color: C.green)),
                          )
                        else if (groupWalks.error != null)
                          _EmptyState(
                              icon: Icons.location_off_outlined, text: groupWalks.error!, action: 'Réessayer', onAction: _load)
                        else if (walks.isEmpty)
                          _EmptyState(
                              icon: Icons.groups_outlined,
                              text: 'Aucune balade dans ${groupWalks.radiusKm} km pour le moment.\n'
                                  'Soyez le premier : proposez-en une !')
                        else
                          for (var i = 0; i < walks.length; i++)
                            FadeSlideIn(
                              key: ValueKey(walks[i].id),
                              delay: Duration(milliseconds: 45 * i.clamp(0, 8)),
                              child: Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _WalkCard(
                                    walk: walks[i],
                                    now: now,
                                    onTap: () => go(context, WalkDetailScreen(walkId: walks[i].id, first: walks[i]))),
                              ),
                            ),
                        const SizedBox(height: 6),
                        const Footnote('Rendez-vous toujours dans un lieu public. Votre position n’est pas enregistrée.'),
                      ]),
                    );
                  },
                ),
              ),
            ]),
          ),
        ),
      );
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const _EmptyState({required this.icon, required this.text, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24), border: Border.all(color: C.line)),
        child: Column(children: [
          Icon(icon, size: 40, color: C.green),
          const SizedBox(height: 12),
          Text(text, textAlign: TextAlign.center, style: mutedStyle),
          if (action != null) ...[
            const SizedBox(height: 14),
            TextButton(onPressed: onAction, child: Text(action!)),
          ],
        ]),
      );
}

class _WalkCard extends StatelessWidget {
  final GroupWalk walk;
  final DateTime now;
  final VoidCallback onTap;
  const _WalkCard({required this.walk, required this.now, required this.onTap});

  @override
  Widget build(BuildContext context) {
    if (walk.closed) return _ClosedCard(walk);
    final status = walk.mine
        ? (walk.isOrganizer ? 'Vous organisez' : 'Vous y allez')
        : walk.full
            ? 'Complet'
            : '${walk.placesLeft} place${walk.placesLeft > 1 ? 's' : ''}';
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: walk.mine ? C.green : C.line, width: walk.mine ? 2 : 1.5),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _dogBadge(walk.organizerCompanion),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(walk.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: C.ink, height: 1.2)),
              const SizedBox(height: 4),
              Text('${walkWhen(walk.startsAt!, now)} · ${walk.placeKnown ? walk.place! : 'lieu précis donné quand vous rejoignez'}',
                  maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, color: C.grey, height: 1.3)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 6, children: [
                if (walk.distanceM != null)
                  _Tag(Icons.place_outlined,
                      walk.placeKnown ? walkDistance(walk.distanceM!) : walkDistance(walk.distanceM!).replaceFirst('à ', 'à environ ')),
                _Tag(Icons.speed, walkPaces[walk.pace] ?? walk.pace),
                _Tag(Icons.groups_outlined, '${walk.joined}/${walk.maxPeople}'),
              ]),
              const SizedBox(height: 8),
              Text('par ${walk.organizerName}  ·  $status',
                  style: TextStyle(
                      fontSize: 13.5, fontWeight: FontWeight.w800, color: walk.mine ? C.green : (walk.full ? C.grey : C.ink))),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Tag(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(12)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 14, color: C.green),
          const SizedBox(width: 4),
          Text(text, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: C.green)),
        ]),
      );
}

/// Le détail d'une balade : participants, y aller / ne plus y aller, itinéraire, signaler.
class WalkDetailScreen extends StatefulWidget {
  final String walkId;
  final GroupWalk first;
  const WalkDetailScreen({super.key, required this.walkId, required this.first});
  @override
  State<WalkDetailScreen> createState() => _WalkDetailScreenState();
}

class _WalkDetailScreenState extends State<WalkDetailScreen> {
  List<WalkMember> _members = const [];
  bool _busy = false;
  bool? _wasMine;

  GroupWalk? get _walk {
    for (final w in groupWalks.walks) {
      if (w.id == widget.walkId) return w;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    groupWalks.addListener(_onChange);
    _loadMembers();
  }

  @override
  void dispose() {
    groupWalks.removeListener(_onChange);
    super.dispose();
  }

  void _onChange() {
    final mine = _walk?.mine;
    if (mine != _wasMine) _loadMembers();
  }

  Future<void> _loadMembers() async {
    final w = _walk ?? widget.first;
    _wasMine = _walk?.mine;
    if (!w.mine) {
      if (mounted) setState(() => _members = const []);
      return;
    }
    try {
      final m = await backend.walkMembers(w.id);
      if (mounted) setState(() => _members = m);
    } on BackendFailure {
      // La liste des participants reste vide : pas bloquant.
    }
  }

  Future<void> _run(Future<void> Function() action, {String? done}) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted && done != null) showWoofMessage(context, done, error: false);
    } on BackendFailure catch (e) {
      if (mounted) showWoofMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _join(GroupWalk w) => _run(() async {
        final ok = await groupWalks.join(w);
        if (!ok && mounted) showWoofMessage(context, 'Cette balade est complète, annulée ou terminée.');
        if (ok && mounted) showWoofMessage(context, 'C’est noté : vous y allez !', error: false);
      });

  Future<void> _cancel(GroupWalk w) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Annuler la balade ?'),
        content: Text('Les ${w.joined} participant(s) ne la verront plus.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Garder')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Annuler la balade')),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => groupWalks.cancel(w));
    if (mounted) Navigator.pop(context);
  }

  Future<void> _report(GroupWalk w) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (c) => SimpleDialog(
        title: const Text('Signaler cette balade'),
        children: [
          for (final r in const ['Propos ou lieu inapproprié', 'Lieu privé ou dangereux', 'Spam ou arnaque', 'Autre'])
            SimpleDialogOption(onPressed: () => Navigator.pop(c, r), child: Text(r)),
        ],
      ),
    );
    if (reason == null) return;
    await _run(() => groupWalks.report(w, reason), done: 'Merci, votre signalement est enregistré.');
  }

  Future<void> _block(GroupWalk w) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Bloquer ${w.organizerName} ?'),
        content: const Text('Vous ne verrez plus ses balades, et il ne verra plus les vôtres.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Non')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Bloquer')),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => groupWalks.blockOrganizer(w));
    if (mounted) Navigator.pop(context);
  }

  void _itinerary(GroupWalk w) {
    final place = Place(w.place!, 'Rendez-vous de la balade', (w.distanceM ?? 0) / 1000, PlaceKind.place,
        'Rendez-vous au point de départ de la balade de ${w.organizerName}.',
        lat: w.lat!, lng: w.lng!);
    go(context, ItineraryScreen(place: place), name: 'itinerary');
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListenableBuilder(
            listenable: groupWalks,
            builder: (context, _) {
              final w = _walk;
              if (w == null || w.closed) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                  child: Column(children: const [
                    TopBar('Balade'),
                    SizedBox(height: 30),
                    _EmptyState(icon: Icons.event_busy_outlined, text: 'Cette balade est bouclée ou n’est plus disponible.'),
                  ]),
                );
              }
              final now = DateTime.now();
              return Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Column(children: [
                  const TopBar('Balade'),
                  Expanded(
                    child: ListView(padding: const EdgeInsets.only(top: 8, bottom: 8), children: [
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(color: C.deep, borderRadius: BorderRadius.circular(28)),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Row(children: [
                            _dogBadge(w.organizerCompanion, size: 60),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Text('Proposée par ${w.organizerName}',
                                  style: const TextStyle(fontSize: 15, color: Color(0xFFCFE0D2), fontWeight: FontWeight.w600)),
                            ),
                          ]),
                          const SizedBox(height: 14),
                          Text(w.title,
                              style: const TextStyle(
                                  fontSize: 25, fontWeight: FontWeight.w800, color: Colors.white, height: 1.15)),
                        ]),
                      ),
                      const SizedBox(height: 14),
                      _InfoRow(Icons.schedule, walkWhen(w.startsAt!, now)),
                      _InfoRow(
                          Icons.place_outlined,
                          w.placeKnown
                              ? '${w.place} · ${walkDistance(w.distanceM ?? 0)}'
                              : 'Lieu précis donné dès que vous rejoignez la balade'
                                  '${w.distanceM == null ? '' : ' (${walkDistance(w.distanceM!).replaceFirst('à ', 'à environ ')})'}'),
                      _InfoRow(Icons.speed, 'Allure ${(walkPaces[w.pace] ?? w.pace).toLowerCase()}'),
                      _InfoRow(Icons.groups_outlined, '${w.joined} sur ${w.maxPeople} participants'),
                      const SizedBox(height: 14),
                      if (w.mine) ...[
                        const Text('Qui vient ?', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: C.green)),
                        const SizedBox(height: 10),
                        Wrap(spacing: 14, runSpacing: 12, children: [
                          for (final m in _members)
                            SizedBox(
                              width: 72,
                              child: Column(children: [
                                _dogBadge(m.companion, size: 56),
                                const SizedBox(height: 4),
                                Text(m.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: C.ink)),
                                if (m.isOrganizer) const Text('organise', style: TextStyle(fontSize: 11.5, color: C.grey)),
                              ]),
                            ),
                        ]),
                        const SizedBox(height: 16),
                      ] else
                        const Padding(
                          padding: EdgeInsets.only(bottom: 16),
                          child: Text('Les participants se découvrent une fois la balade rejointe.', style: mutedStyle),
                        ),
                      const WarningCard(
                        'Restez prudent',
                        text: 'Retrouvez-vous dans un lieu public, de préférence en journée, et prévenez un proche.',
                      ),
                      const SizedBox(height: 14),
                      if (!w.mine)
                        WoofButton(w.full ? 'Balade complète' : 'J’y vais',
                            icon: Icons.directions_walk, busy: _busy, onTap: w.full ? null : () => _join(w))
                      else if (w.isOrganizer)
                        WoofButton('Annuler la balade', icon: Icons.event_busy, light: true, busy: _busy, onTap: () => _cancel(w))
                      else
                        WoofButton('Je ne viens plus', icon: Icons.close, light: true, busy: _busy, onTap: () => _run(() => groupWalks.leave(w))),
                      if (w.placeKnown) ...[
                        const SizedBox(height: 10),
                        WoofButton('Voir l’itinéraire jusqu’au rendez-vous',
                            icon: Icons.alt_route, light: true, onTap: () => _itinerary(w)),
                      ],
                      if (!w.isOrganizer) ...[
                        const SizedBox(height: 8),
                        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                          TextButton.icon(
                              onPressed: _busy ? null : () => _report(w),
                              icon: const Icon(Icons.flag_outlined, size: 18),
                              label: const Text('Signaler')),
                          TextButton.icon(
                              onPressed: _busy ? null : () => _block(w),
                              icon: const Icon(Icons.block, size: 18),
                              label: const Text('Bloquer')),
                        ]),
                      ],
                    ]),
                  ),
                ]),
              );
            },
          ),
        ),
      );
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String text;
  const _InfoRow(this.icon, this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 22, color: C.green),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 16, color: C.ink, height: 1.3))),
        ]),
      );
}

/// Proposer une balade : titre, lieu public, jour et heure, nombre de places, allure.
class CreateWalkScreen extends StatefulWidget {
  const CreateWalkScreen({super.key});
  @override
  State<CreateWalkScreen> createState() => _CreateWalkScreenState();
}

class _CreateWalkScreenState extends State<CreateWalkScreen> {
  final _title = TextEditingController();
  final _query = TextEditingController();
  Timer? _debounce;
  int _request = 0;
  List<Place> _results = const [];
  Place? _place;
  bool _searching = false, _busy = false;
  late DateTime _day = _startOfToday();
  late TimeOfDay _time = _defaultTime();
  int _max = 8;
  String _pace = 'normale';

  static DateTime _startOfToday() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  /// Dans une heure, arrondi au quart d'heure suivant.
  static TimeOfDay _defaultTime() {
    final t = DateTime.now().add(const Duration(minutes: 75));
    return TimeOfDay(hour: t.hour, minute: (t.minute ~/ 15) * 15);
  }

  DateTime get _startsAt => DateTime(_day.year, _day.month, _day.day, _time.hour, _time.minute);

  bool get _titleOk => _title.text.trim().isNotEmpty && _title.text.trim().length <= 60;
  bool get _timeOk => _startsAt.isAfter(DateTime.now().subtract(const Duration(minutes: 5)));
  bool get _ready => _titleOk && _place?.lat != null && _place?.lng != null && _timeOk;

  @override
  void dispose() {
    _debounce?.cancel();
    _title.dispose();
    _query.dispose();
    super.dispose();
  }

  void _onQuery(String q) {
    _debounce?.cancel();
    if (q.trim().length < 2) {
      setState(() => _results = const []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 450), () => _search(q));
  }

  Future<void> _search(String q) async {
    final id = ++_request;
    setState(() => _searching = true);
    try {
      final r = await directions.search(q);
      if (!mounted || id != _request) return;
      setState(() {
        _results = r.where((p) => p.lat != null && p.lng != null).take(5).toList();
        _searching = false;
      });
    } on DirectionsFailure catch (e) {
      if (!mounted || id != _request) return;
      setState(() => _searching = false);
      showWoofMessage(context, e.message);
    }
  }

  Future<void> _pickTime() async {
    final t = await showTimePicker(context: context, initialTime: _time);
    if (t != null) setState(() => _time = t);
  }

  Future<void> _submit() async {
    final p = _place;
    if (!_ready || p == null) return;
    setState(() => _busy = true);
    try {
      await groupWalks.create(
        title: _title.text.trim(),
        place: p.name.length > 80 ? p.name.substring(0, 80) : p.name,
        lat: p.lat!,
        lng: p.lng!,
        startsAt: _startsAt,
        maxPeople: _max,
        pace: _pace,
      );
      if (mounted) Navigator.pop(context, true);
    } on BackendFailure catch (e) {
      if (mounted) showWoofMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink, fontSize: 16)),
      );

  Widget _chip(String label, bool on, VoidCallback onTap) => Pressable(
        onTap: onTap,
        child: Container(
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: on ? C.green : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: on ? C.green : C.line, width: 1.5),
          ),
          child: Text(label,
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: on ? Colors.white : C.ink)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final today = _startOfToday();
    final days = [for (var i = 0; i < 7; i++) DateTime(today.year, today.month, today.day + i)];
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(children: [
            const TopBar('Proposer une balade'),
            Expanded(
              child: ListView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.only(top: 8, bottom: 8),
                children: [
                  WoofField(
                    label: 'Titre',
                    hint: 'Marche du matin à la corniche',
                    controller: _title,
                    isValid: (t) => t.trim().isNotEmpty && t.trim().length <= 60,
                    capitalization: TextCapitalization.sentences,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 22),
                  _label('Lieu de rendez-vous (un lieu public)'),
                  if (_place != null)
                    Container(
                      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                      decoration: BoxDecoration(
                          color: C.tint, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.green, width: 1.5)),
                      child: Row(children: [
                        const Icon(Icons.place, color: C.green),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(_place!.name,
                              maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink)),
                        ),
                        IconButton(
                            onPressed: () => setState(() => _place = null),
                            icon: const Icon(Icons.close, color: C.green)),
                      ]),
                    )
                  else ...[
                    TextField(
                      controller: _query,
                      onChanged: _onQuery,
                      onSubmitted: _search,
                      textInputAction: TextInputAction.search,
                      decoration: InputDecoration(
                        hintText: 'Cherchez un parc, une plage, une place…',
                        prefixIcon: const Icon(Icons.search, color: C.green),
                        suffixIcon: _searching
                            ? const Padding(
                                padding: EdgeInsets.all(14),
                                child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)))
                            : null,
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: const BorderSide(color: C.line)),
                      ),
                    ),
                    for (final p in _results)
                      ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                        leading: const Icon(Icons.place_outlined, color: C.green),
                        title: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                        subtitle: Text(p.address, maxLines: 1, overflow: TextOverflow.ellipsis),
                        onTap: () {
                          FocusScope.of(context).unfocus();
                          setState(() => _place = p);
                        },
                      ),
                  ],
                  const SizedBox(height: 22),
                  _label('Quand ?'),
                  SizedBox(
                    height: 44,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      itemCount: days.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (_, i) => _chip(
                          walkWhen(days[i], today).split(' à ').first, days[i] == _day, () => setState(() => _day = days[i])),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Pressable(
                    onTap: _pickTime,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                          color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: C.line, width: 1.5)),
                      child: Row(children: [
                        const Icon(Icons.schedule, color: C.green),
                        const SizedBox(width: 10),
                        Text('À ${walkClock(DateTime(2000, 1, 1, _time.hour, _time.minute))}',
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.ink)),
                        const Spacer(),
                        const Text('Changer', style: TextStyle(color: C.green, fontWeight: FontWeight.w700)),
                      ]),
                    ),
                  ),
                  if (!_timeOk)
                    const Padding(
                      padding: EdgeInsets.only(top: 8),
                      child: Text('Cette heure est déjà passée.', style: TextStyle(color: C.red, fontSize: 14)),
                    ),
                  const SizedBox(height: 22),
                  _label('Nombre de places (vous compris)'),
                  Row(children: [
                    RoundIcon(Icons.remove, size: 44, fg: C.green, onTap: _max > 2 ? () => setState(() => _max--) : null),
                    SizedBox(
                      width: 70,
                      child: Text('$_max',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: C.ink)),
                    ),
                    RoundIcon(Icons.add, size: 44, fg: C.green, onTap: _max < 20 ? () => setState(() => _max++) : null),
                  ]),
                  const SizedBox(height: 22),
                  _label('Allure'),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final e in walkPaces.entries) _chip(e.value, e.key == _pace, () => setState(() => _pace = e.key)),
                  ]),
                  const SizedBox(height: 22),
                  const WarningCard(
                    'Pour votre sécurité',
                    text: 'Choisissez un lieu public. Les voisins voient votre prénom et votre chien, jamais votre adresse.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            WoofButton('Proposer la balade', icon: Icons.check, busy: _busy, onTap: _ready ? _submit : null),
          ]),
        ),
      ),
    );
  }
}

/// Balade complète que je ne fais pas : le serveur n'en dit rien de plus. Pas de détail à ouvrir.
class _ClosedCard extends StatelessWidget {
  final GroupWalk walk;
  const _ClosedCard(this.walk);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xFFF4F2EA),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: C.line, width: 1.5),
        ),
        child: Row(children: [
          Container(
            width: 52,
            height: 52,
            decoration: const BoxDecoration(color: C.line, shape: BoxShape.circle),
            child: const Icon(Icons.lock_outline, color: C.grey),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Balade bouclée',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: C.grey)),
              const SizedBox(height: 2),
              Text('${walk.joined} participants sur ${walk.maxPeople}',
                  style: const TextStyle(fontSize: 14, color: C.grey)),
            ]),
          ),
        ]),
      );
}
