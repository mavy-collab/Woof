import 'dart:async';
import 'package:flutter/material.dart';
import '../config.dart';
import '../services/backend.dart';
import '../services/capture_service.dart';
import '../services/directions_service.dart';
import '../services/location_service.dart';
import '../services/meeting_log.dart';
import '../services/nearby_service.dart';
import '../services/plan_service.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/count_badge.dart';
import 'group_walks.dart';
import 'itinerary.dart';
import 'meetings.dart';
import 'my_profile.dart';
import 'trip_videos.dart';

/// Écran 2 : où va-t-on aujourd'hui ?
class DestinationScreen extends StatefulWidget {
  const DestinationScreen({super.key});
  @override
  State<DestinationScreen> createState() => _DestinationScreenState();
}

class _DestinationScreenState extends State<DestinationScreen> {
  final _ctrl = TextEditingController();
  List<Place> _results = const [];
  Place? _selected;
  Timer? _debounce;
  String? _error;
  bool _loading = false;
  int _request = 0;

  /// Raccourcis : un mot-clé cherché autour de l'utilisateur.
  static const _quick = [
    ('Restaurants', Icons.restaurant_outlined, 'restaurant'),
    ('Parcs', Icons.park_outlined, 'parc'),
    ('Plages', Icons.beach_access_outlined, 'plage'),
    ('Marchés', Icons.storefront_outlined, 'marché'),
    ('Gares', Icons.train_outlined, 'gare'),
  ];

  @override
  void initState() {
    super.initState();
    userLocation.addListener(_onLocation);
    if (Config.videoEnabled) captureService.uploadPending(); // envoie en Wi-Fi les vidéos de balades précédentes
    planService.refresh(); // offre Woof+
    meetingLog.sync(); // retrouve le carnet du compte (après une connexion, une réinstallation…)
    // Au retour des réglages du téléphone (localisation activée), on relit la position tout de suite.
    _life = AppLifecycleListener(onResume: () {
      if (Config.hasRealMaps && !userLocation.real) _locateThenSearch();
    });
    _locateThenSearch();
  }

  AppLifecycleListener? _life;

  /// Sans position réelle, l'appli ne montre aucun lieu (jamais ceux d'un point de départ par défaut).
  bool get _gated => Config.hasRealMaps && !userLocation.real;

  void _onLocation() {
    if (mounted) setState(() {});
  }

  /// Lit d’abord la position réelle : lieux proches et distances en dépendent.
  Future<void> _locateThenSearch() async {
    if (Config.hasRealMaps) await userLocation.refresh();
    if (!mounted) return;
    if (_gated) {
      setState(() {
        _results = const [];
        _selected = null;
        _error = null;
      });
      return;
    }
    _search(_ctrl.text);
  }

  /// La liste se met à jour pendant la frappe, après une courte pause (un appel à chaque lettre
  /// serait lent et, avec Google, facturé). Un seul caractère ne suffit pas pour chercher.
  void _onChanged(String q) {
    _debounce?.cancel();
    if (!directions.searchWhileTyping) return;
    final t = q.trim();
    if (t.length == 1) return;
    _debounce = Timer(const Duration(milliseconds: 350), () => _search(q));
  }

  Future<void> _search(String q) async {
    if (_gated) return;
    final id = ++_request; // ignore les réponses arrivées dans le désordre
    setState(() => _loading = true);
    try {
      final r = await directions.search(q);
      if (!mounted || id != _request) return;
      setState(() {
        _error = null;
        _results = r;
        _loading = false;
        if (!r.contains(_selected)) _selected = r.isEmpty ? null : r.first;
      });
    } on DirectionsFailure catch (e) {
      if (!mounted || id != _request) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  /// Active ou coupe le « mode rencontre » (prévenu quand un autre chien est à moins de 50 m).
  Future<void> _toggleMeet() async {
    if (nearby.enabled) {
      await nearby.setEnabled(false);
      if (mounted) showWoofMessage(context, 'Mode rencontre désactivé. Votre position est retirée du serveur.', error: false);
      return;
    }
    if (!Config.hasBackend || backend.currentUser == null) {
      showWoofMessage(context, 'Le mode rencontre demande un compte : il n’est pas disponible en mode démo.');
      return;
    }
    if (!await nearby.hasConsent()) {
      if (!mounted) return;
      final ok = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: const Text('Croiser d’autres chiens ?'),
          content: const Text(
              'Quand l’appli est ouverte, elle vous prévient si un autre utilisateur de Woof est à moins de 50 m.\n\n'
              '• Votre position est envoyée au serveur seulement pendant que l’appli est ouverte. Elle est effacée dès que vous la quittez ou coupez ce mode.\n'
              '• L’autre personne voit seulement votre prénom et la couleur de votre chien. Jamais votre e-mail, ni votre position.\n'
              '• Vous pouvez couper ce mode à tout moment avec la même patte, en haut de l’écran.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Pas maintenant')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Activer')),
          ],
        ),
      );
      if (ok != true) return;
      await nearby.giveConsent();
    }
    await userLocation.refresh(); // demande l'autorisation de localisation si besoin
    await nearby.setEnabled(true);
    if (mounted) {
      showWoofMessage(context, 'Mode rencontre activé : vous serez prévenu si un chien passe près de vous.', error: false);
    }
  }

  void _useKeyword(String word) {
    _ctrl.text = word;
    _ctrl.selection = TextSelection.collapsed(offset: word.length);
    FocusScope.of(context).unfocus();
    _debounce?.cancel();
    _search(word);
  }

  @override
  void dispose() {
    userLocation.removeListener(_onLocation);
    _life?.dispose();
    _debounce?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  /// Titre de la liste : les résultats ne concernent que la localité de l'utilisateur.
  String get _listTitle {
    if (_ctrl.text.trim().isEmpty) return 'À proximité';
    return _results.isNotEmpty && _results.every((p) => p.local) ? 'Dans votre localité' : 'Résultats';
  }

  @override
  Widget build(BuildContext context) {
    final sel = _selected;
    final name = appState.userName.trim();
    final label = userLocation.localityLabel;
    final locationProblem = Config.hasRealMaps && !userLocation.real && userLocation.problem != null;
    var index = 0;
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Row(children: [
              RoundIcon(Icons.arrow_back, size: 42, onTap: () => Navigator.maybePop(context)),
              const Spacer(),
              ListenableBuilder(
                listenable: nearby,
                builder: (_, _) => RoundIcon(Icons.pets,
                    size: 42, bg: nearby.enabled ? C.lime : Colors.white, fg: C.green, onTap: _toggleMeet),
              ),
              const SizedBox(width: 8),
              AlertBadge(
                child: RoundIcon(Icons.menu_book_outlined,
                    size: 42, fg: C.green, onTap: () => go(context, const MeetingsScreen())),
              ),
              const SizedBox(width: 8),
              if (Config.videoEnabled) ...[
                RoundIcon(Icons.video_library_outlined,
                    size: 42, fg: C.green, onTap: () => go(context, const TripVideosScreen())),
                const SizedBox(width: 8),
              ],
              RoundIcon(Icons.person_outline, size: 42, fg: C.green, onTap: () => go(context, const MyProfileScreen())),
              const SizedBox(width: 8),
              RoundIcon(Icons.logout, size: 42, fg: C.green, onTap: () => confirmLogout(context)),
            ]),
          ),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 12),
              children: [
                FadeSlideIn(
                    child: Text(name.isEmpty ? 'Bonjour' : 'Bonjour $name',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.green))),
                const SizedBox(height: 6),
                const FadeSlideIn(
                    delay: Duration(milliseconds: 60), child: Text("Où va-t-on\naujourd'hui ?", style: titleStyle)),
                const SizedBox(height: 22),
                ListenableBuilder(
                  listenable: nearby,
                  builder: (_, _) {
                    if (!nearby.enabled) return const SizedBox.shrink();
                    final problem = nearby.problem;
                    final text = problem ??
                        (nearby.lastCheck == null
                            ? 'Mode rencontre actif : première vérification en cours…'
                            : nearby.lastFound == 0
                                ? 'Mode rencontre actif : aucun chien à moins de ${nearby.radius} m'
                                : '${nearby.lastFound} chien(s) à moins de ${nearby.radius} m !');
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _InfoPill(
                          icon: problem != null ? Icons.error_outline : Icons.pets, text: text, highlighted: problem == null),
                    );
                  },
                ),
                if (_gated)
                  _LocationGate(onRetry: _locateThenSearch)
                else ...[
                FadeSlideIn(
                  delay: const Duration(milliseconds: 100),
                  child: Pressable(
                    onTap: () => go(context, const GroupWalksScreen()),
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                      decoration: BoxDecoration(color: C.deep, borderRadius: BorderRadius.circular(22)),
                      child: const Row(children: [
                        Icon(Icons.groups_2_outlined, color: C.lime, size: 30),
                        SizedBox(width: 14),
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('Balades du quartier',
                                style: TextStyle(fontSize: 16.5, fontWeight: FontWeight.w800, color: Colors.white)),
                            Text('Marchez avec vos voisins',
                                style: TextStyle(fontSize: 13.5, color: Color(0xFFCFE0D2))),
                          ]),
                        ),
                        Icon(Icons.chevron_right, color: Colors.white),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                FadeSlideIn(
                  delay: const Duration(milliseconds: 120),
                  child: _SearchField(
                    controller: _ctrl,
                    loading: _loading,
                    onChanged: _onChanged,
                    onSubmitted: _search,
                    onClear: () {
                      _ctrl.clear();
                      _search('');
                    },
                  ),
                ),
                const SizedBox(height: 14),
                if (locationProblem)
                  _InfoPill(
                      icon: Icons.location_off_outlined,
                      text: '${userLocation.problem} Touchez pour réessayer.',
                      onTap: _locateThenSearch)
                else if (label != null && label.isNotEmpty)
                  _InfoPill(icon: Icons.my_location, text: label, highlighted: true),
                const SizedBox(height: 14),
                SizedBox(
                  height: 42,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    clipBehavior: Clip.none,
                    itemCount: _quick.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, i) {
                      final (title, icon, word) = _quick[i];
                      return _QuickChip(
                        label: title,
                        icon: icon,
                        active: _ctrl.text.trim().toLowerCase() == word,
                        onTap: () => _useKeyword(word),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 22),
                if (_error != null)
                  _Message(
                      icon: Icons.wifi_off_rounded,
                      text: _error!,
                      action: 'Réessayer',
                      onAction: () => _search(_ctrl.text))
                else if (_results.isEmpty && !_loading)
                  const _Message(
                      icon: Icons.search_off_rounded,
                      text: 'Aucun lieu trouvé près de vous.\nEssayez un autre nom ou un quartier.'),
                if (_error == null && _results.isNotEmpty) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10, top: 2),
                    child: Text(_listTitle.toUpperCase(),
                        style: const TextStyle(
                            fontSize: 12.5, fontWeight: FontWeight.w800, letterSpacing: 0.9, color: C.grey)),
                  ),
                  for (final p in _results)
                    FadeSlideIn(
                      key: ValueKey('${p.name}|${p.address}'),
                      delay: Duration(milliseconds: 45 * (index++).clamp(0, 8)),
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _PlaceCard(
                          place: p,
                          selected: p == sel,
                          onTap: () => setState(() => _selected = p),
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                ],
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 16),
            child: Column(children: [
              WoofButton("Voir l'itinéraire",
                  icon: Icons.alt_route,
                  onTap: sel == null ? null : () => go(context, ItineraryScreen(place: sel), name: 'itinerary')),
              if (!Config.hasRealMaps) ...[
                const SizedBox(height: 10),
                const Footnote('Recherche et suggestions simulées pour cette maquette'),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Affiché à la place de toute adresse tant que la localisation n'est pas active.
class _LocationGate extends StatelessWidget {
  final VoidCallback onRetry;
  const _LocationGate({required this.onRetry});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: userLocation,
        builder: (context, _) {
          final busy = userLocation.locating;
          return Container(
            padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(28), boxShadow: softShadow),
            child: Column(children: [
              Container(
                width: 76,
                height: 76,
                decoration: const BoxDecoration(color: C.tint, shape: BoxShape.circle),
                child: Icon(busy ? Icons.my_location : Icons.location_off_outlined, color: C.green, size: 38),
              ),
              const SizedBox(height: 18),
              Text(busy ? 'Recherche de votre position…' : 'Activez la localisation',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: C.ink)),
              const SizedBox(height: 8),
              Text(
                  busy
                      ? 'Un instant, Woof cherche où vous êtes.'
                      : 'Woof a besoin de savoir où vous êtes pour vous proposer les lieux autour de vous. '
                          'Sans localisation, aucune adresse n’est affichée.',
                  textAlign: TextAlign.center,
                  style: mutedStyle),
              if (!busy && userLocation.problem != null) ...[
                const SizedBox(height: 10),
                Text(userLocation.problem!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: C.plus)),
              ],
              const SizedBox(height: 20),
              if (busy)
                const SizedBox(height: 28, width: 28, child: CircularProgressIndicator(strokeWidth: 3, color: C.green))
              else
                WoofButton(userLocation.needsSettings ? 'Ouvrir les réglages' : 'Activer la localisation',
                    icon: userLocation.needsSettings ? Icons.settings_outlined : Icons.my_location,
                    onTap: userLocation.needsSettings ? userLocation.openSettings : onRetry),
            ]),
          );
        },
      );
}

/// Champ de recherche : grande pastille blanche à l'ombre douce, liseré vert quand on écrit.
class _SearchField extends StatefulWidget {
  final TextEditingController controller;
  final bool loading;
  final ValueChanged<String> onChanged, onSubmitted;
  final VoidCallback onClear;
  const _SearchField(
      {required this.controller,
      required this.loading,
      required this.onChanged,
      required this.onSubmitted,
      required this.onClear});

  @override
  State<_SearchField> createState() => _SearchFieldState();
}

class _SearchFieldState extends State<_SearchField> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(26),
          boxShadow: softShadow,
          border: Border.all(color: _focus.hasFocus ? C.green : Colors.transparent, width: 2),
        ),
        child: Stack(alignment: Alignment.bottomCenter, children: [
          TextField(
            controller: widget.controller,
            focusNode: _focus,
            onChanged: widget.onChanged,
            onSubmitted: widget.onSubmitted,
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontSize: 18, color: C.ink, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: 'Rechercher un lieu…',
              hintStyle: const TextStyle(color: C.grey, fontWeight: FontWeight.w400),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 20),
              prefixIcon: const Padding(
                padding: EdgeInsets.only(left: 8, right: 4),
                child: Icon(Icons.search_rounded, color: C.green, size: 28),
              ),
              suffixIcon: ListenableBuilder(
                listenable: widget.controller,
                builder: (_, _) => widget.controller.text.isEmpty
                    ? const SizedBox.shrink()
                    : IconButton(onPressed: widget.onClear, icon: const Icon(Icons.close_rounded, color: C.grey)),
              ),
            ),
          ),
          // Fine barre de chargement, sans décaler le contenu.
          if (widget.loading)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 22),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: const LinearProgressIndicator(minHeight: 2.5, color: C.green, backgroundColor: C.line),
              ),
            ),
        ]),
      );
}

/// Petite pastille d'information : votre localité, ou un problème de position.
class _InfoPill extends StatelessWidget {
  final IconData icon;
  final String text;
  final bool highlighted;
  final VoidCallback? onTap;
  const _InfoPill({required this.icon, required this.text, this.highlighted = false, this.onTap});

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.centerLeft,
        child: Pressable(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
                color: highlighted ? C.tint : const Color(0xFFF1EFE6), borderRadius: BorderRadius.circular(20)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 16, color: highlighted ? C.green : C.grey),
              const SizedBox(width: 8),
              Flexible(
                child: Text(text,
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2,
                    style: TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w600, color: highlighted ? C.deep : C.grey)),
              ),
            ]),
          ),
        ),
      );
}

class _QuickChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;
  const _QuickChip({required this.label, required this.icon, required this.active, required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: active ? C.green : Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: active ? C.green : C.line, width: 1.5),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 18, color: active ? Colors.white : C.green),
            const SizedBox(width: 7),
            Text(label,
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: active ? Colors.white : C.ink)),
          ]),
        ),
      );
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;
  const _Message({required this.icon, required this.text, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 26),
        child: Column(children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(color: C.tint, shape: BoxShape.circle),
            child: Icon(icon, color: C.green, size: 30),
          ),
          const SizedBox(height: 14),
          Text(text, textAlign: TextAlign.center, style: mutedStyle),
          if (action != null)
            TextButton(
                onPressed: onAction,
                child: Text(action!, style: const TextStyle(color: C.green, fontWeight: FontWeight.w800))),
        ]),
      );
}

/// Un lieu : pastille d'icône colorée selon le type, nom, adresse, et à droite la distance et le temps à pied.
class _PlaceCard extends StatelessWidget {
  final Place place;
  final bool selected;
  final VoidCallback onTap;
  const _PlaceCard({required this.place, required this.selected, required this.onTap});

  (Color, Color) get _tile => switch (place.kind) {
        PlaceKind.park => (C.tint, C.green),
        PlaceKind.museum => (C.ocre, C.amberInk),
        PlaceKind.station => (const Color(0xFFE1EEF3), const Color(0xFF2F6F8A)),
        PlaceKind.restaurant => (const Color(0xFFFBE9DA), const Color(0xFFB4561C)),
        PlaceKind.place => (const Color(0xFFF1EFE6), C.deep),
      };

  @override
  Widget build(BuildContext context) {
    final (tileBg, tileFg) = _tile;
    final far = place.km > 30;
    return Pressable(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.fromLTRB(12, 12, 16, 12),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFF3F7EA) : Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: selected ? C.green : Colors.transparent, width: 2),
          boxShadow: selected ? null : softShadow,
        ),
        child: Row(children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(color: tileBg, borderRadius: BorderRadius.circular(17)),
            child: Icon(placeIcon(place.kind), color: tileFg, size: 27),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(place.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5, color: C.ink)),
              const SizedBox(height: 2),
              Text(place.address,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, color: C.grey, height: 1.25)),
            ]),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text(far ? '${place.km.round()} km' : '${place.km.toString().replaceAll('.', ',')} km',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: far ? C.grey : C.green)),
            const SizedBox(height: 2),
            Text(far ? 'trop loin' : '${place.minutes} min',
                style: const TextStyle(fontSize: 12.5, color: C.grey)),
          ]),
        ]),
      ),
    );
  }
}
