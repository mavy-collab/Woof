import 'package:flutter/material.dart';
import '../services/directions_service.dart';
import '../services/plan_service.dart';
import '../theme.dart';

/// Navigation avec nom de route (permet de revenir à un écran précis).
Future<T?> go<T>(BuildContext context, Widget page, {String? name}) => Navigator.push<T>(
    context, MaterialPageRoute(settings: RouteSettings(name: name), builder: (_) => page));

/// Fondu + léger glissement vers le haut à l'apparition.
class FadeSlideIn extends StatelessWidget {
  final Widget child;
  final Duration delay, duration;
  final double dy;
  const FadeSlideIn(
      {super.key,
      required this.child,
      this.delay = Duration.zero,
      this.duration = const Duration(milliseconds: 450),
      this.dy = 18});

  @override
  Widget build(BuildContext context) {
    final total = duration + delay;
    final start = delay.inMilliseconds / total.inMilliseconds;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: total,
      curve: Interval(start, 1, curve: Curves.easeOutCubic),
      builder: (_, t, c) =>
          Opacity(opacity: t, child: Transform.translate(offset: Offset(0, (1 - t) * dy), child: c)),
      child: child,
    );
  }
}

/// L'enfant se réduit légèrement à l'appui.
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  const Pressable({super.key, required this.child, this.onTap});
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: widget.onTap == null ? null : (_) => setState(() => _down = true),
        onTapCancel: () => setState(() => _down = false),
        onTapUp: (_) => setState(() => _down = false),
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: _down ? 0.97 : 1,
          duration: const Duration(milliseconds: 110),
          curve: Curves.easeOut,
          child: widget.child,
        ),
      );
}

/// Bouton plein vert, ou version claire (fond vert pâle) avec [light].
/// [busy] : une action est en cours (indicateur de chargement, touches ignorées).
class WoofButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onTap;
  final bool light, busy;
  const WoofButton(this.label, {super.key, this.icon, this.onTap, this.light = false, this.busy = false});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null || busy;
    final fg = !enabled ? const Color(0xFF8C9C92) : (light ? C.green : Colors.white);
    return Pressable(
      onTap: busy ? null : onTap,
      child: Container(
        height: 64,
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: !enabled ? const Color(0xFFDDE6D5) : (light ? C.tint : C.green),
          borderRadius: BorderRadius.circular(22),
        ),
        child: busy
            ? Center(child: SizedBox(width: 26, height: 26, child: CircularProgressIndicator(strokeWidth: 3, color: fg)))
            : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                if (icon != null) ...[Icon(icon, color: fg, size: 24), const SizedBox(width: 12)],
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, style: TextStyle(fontSize: 19, fontWeight: FontWeight.w700, color: fg)),
                  ),
                ),
              ]),
      ),
    );
  }
}

/// Message court en bas de l'écran (erreur ou confirmation).
void showWoofMessage(BuildContext context, String message, {bool error = true}) {
  final m = ScaffoldMessenger.of(context);
  m.hideCurrentSnackBar();
  m.showSnackBar(SnackBar(
    behavior: SnackBarBehavior.floating,
    backgroundColor: error ? C.red : C.deep,
    margin: const EdgeInsets.fromLTRB(20, 0, 20, 20),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    duration: const Duration(seconds: 4),
    content: Row(children: [
      Icon(error ? Icons.error_outline : Icons.check_circle_outline, color: Colors.white, size: 22),
      const SizedBox(width: 12),
      Expanded(child: Text(message, style: const TextStyle(color: Colors.white, fontSize: 15, height: 1.3))),
    ]),
  ));
}

/// Logo « Woof » avec la patte. Pour un abonné Woof+, il devient « Woof+ » et passe en rouge
/// (un rouge plus clair sur les fonds sombres, pour rester lisible).
class WoofLogo extends StatelessWidget {
  final double size;
  final Color color;
  const WoofLogo({super.key, this.size = 32, this.color = C.green});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: planService,
        builder: (context, _) {
          final plus = planService.isPlus;
          final shade = !plus ? color : (color.computeLuminance() > 0.5 ? C.plusOnDark : C.plus);
          return Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.pets, size: size * 0.8, color: shade),
            SizedBox(width: size * 0.2),
            Text(plus ? 'Woof+' : 'Woof',
                style: TextStyle(
                    fontSize: size,
                    fontWeight: FontWeight.w800,
                    fontVariations: const [FontVariation('wght', 800)],
                    letterSpacing: -0.6,
                    height: 1,
                    color: shade)),
          ]);
        },
      );
}

/// Petite pastille (« LE CONCEPT », « BALADE TERMINÉE »…).
class Pill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final bool dot;
  final Color bg, fg;
  const Pill(this.text,
      {super.key, this.icon, this.dot = false, this.bg = C.tint, this.fg = C.green});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(30)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (dot) ...[
            Container(width: 8, height: 8, decoration: BoxDecoration(color: fg, shape: BoxShape.circle)),
            const SizedBox(width: 8),
          ] else if (icon != null) ...[
            Icon(icon, size: 16, color: fg),
            const SizedBox(width: 7),
          ],
          Text(text,
              style: TextStyle(
                  color: fg, fontSize: 13, fontWeight: FontWeight.w800, letterSpacing: 0.6)),
        ]),
      );
}

/// Bandeau d'avertissement ambre : « Levez les yeux, restez attentif ».
class WarningCard extends StatelessWidget {
  final String title;
  final String? text;
  const WarningCard(this.title, {super.key, this.text});

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: 18, vertical: text == null ? 16 : 14),
        decoration: BoxDecoration(color: C.amber, borderRadius: BorderRadius.circular(18)),
        child: Row(children: [
          const Icon(Icons.visibility_outlined, color: C.amberInk, size: 24),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 16, color: C.amberInk, height: 1.25)),
              if (text != null)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(text!, style: const TextStyle(fontSize: 14.5, color: C.amberInk, height: 1.3)),
                ),
            ]),
          ),
        ]),
      );
}

/// Barre du haut : retour, titre centré, action facultative.
class TopBar extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const TopBar(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 56,
        child: Row(children: [
          SizedBox(
            width: 88,
            child: Align(
              alignment: Alignment.centerLeft,
              child: Pressable(
                onTap: () => Navigator.maybePop(context),
                child: const SizedBox(
                    width: 48, height: 48, child: Icon(Icons.arrow_back, color: C.green, size: 26)),
              ),
            ),
          ),
          Expanded(
            child: Text(title,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: C.green)),
          ),
          SizedBox(
            width: 88,
            child: action == null
                ? null
                : Pressable(
                    onTap: onAction,
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: Text(action!,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700, color: C.green)),
                    ),
                  ),
          ),
        ]),
      );
}

/// Bouton rond blanc (retour, boussole, centrer…).
class RoundIcon extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final Color bg, fg;
  final double size;
  const RoundIcon(this.icon,
      {super.key, this.onTap, this.bg = Colors.white, this.fg = C.ink, this.size = 48});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
              color: bg,
              shape: BoxShape.circle,
              boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 10, offset: Offset(0, 3))]),
          child: Icon(icon, color: fg, size: size * 0.5),
        ),
      );
}

/// Petite note en bas d'écran.
class Footnote extends StatelessWidget {
  final String text;
  final Color color;
  const Footnote(this.text, {super.key, this.color = C.grey});
  @override
  Widget build(BuildContext context) =>
      Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: color));
}

/// Icône associée au type de lieu.
IconData placeIcon(PlaceKind k) => switch (k) {
      PlaceKind.park => Icons.park_outlined,
      PlaceKind.museum => Icons.account_balance_outlined,
      PlaceKind.station => Icons.train_outlined,
      PlaceKind.restaurant => Icons.restaurant_outlined,
      PlaceKind.place => Icons.place_outlined,
    };
