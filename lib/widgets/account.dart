import 'package:flutter/material.dart';
import '../state.dart';
import '../theme.dart';
import 'common.dart';
import 'dog.dart';

/// Structure commune des écrans de compte : barre du haut, contenu défilant,
/// actions en bas. Si l'écran est assez haut, les actions restent en bas ;
/// sinon (petit écran, clavier ouvert) tout défile ensemble.
class AccountScaffold extends StatelessWidget {
  final String title;
  final List<Widget> body, bottom;
  const AccountScaffold({super.key, required this.title, required this.body, required this.bottom});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: TopBar(title, action: 'Aide'),
            ),
            Expanded(
              child: CustomScrollView(
                keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                    sliver: SliverFillRemaining(
                      hasScrollBody: false,
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        ...body,
                        const Spacer(),
                        const SizedBox(height: 16),
                        ...bottom,
                      ]),
                    ),
                  ),
                ],
              ),
            ),
          ]),
        ),
      );
}

/// « VOTRE COMPTE · 1 SUR 3 ».
class Eyebrow extends StatelessWidget {
  final String text;
  const Eyebrow(this.text, {super.key});
  @override
  Widget build(BuildContext context) => Text(text,
      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: C.green, letterSpacing: 0.4));
}

/// Titre + sous-titre d'un écran de compte.
class AccountHeading extends StatelessWidget {
  final String title, subtitle;
  const AccountHeading(this.title, this.subtitle, {super.key});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        FadeSlideIn(child: Text(title, style: titleStyle)),
        const SizedBox(height: 12),
        FadeSlideIn(
            delay: const Duration(milliseconds: 80),
            child: Text(subtitle, style: const TextStyle(fontSize: 16.5, color: C.grey, height: 1.4))),
      ]);
}

/// Lien texte vert, centré par défaut.
class LinkText extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  final bool center;
  const LinkText(this.text, {super.key, this.onTap, this.center = true});
  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: SizedBox(
            width: center ? double.infinity : null,
            child: Text(text,
                textAlign: center ? TextAlign.center : TextAlign.start,
                style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700, color: C.green)),
          ),
        ),
      );
}

/// Pastille carrée vert pâle avec une icône (enveloppe, clé…).
class IconTile extends StatelessWidget {
  final IconData icon;
  const IconTile(this.icon, {super.key});
  @override
  Widget build(BuildContext context) => Container(
        width: 80,
        height: 80,
        decoration: BoxDecoration(color: C.tint, borderRadius: BorderRadius.circular(24)),
        child: Icon(icon, color: C.green, size: 36),
      );
}

/// Champ de saisie : bord vert + coche quand il est actif et valide, œil pour les mots de passe.
class WoofField extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final bool Function(String) isValid;
  final String? errorText, hint;
  final bool password, autofocus;
  final TextInputType? keyboard;
  final TextCapitalization capitalization;
  final TextInputAction action;
  final Iterable<String>? autofill;
  final ValueChanged<String>? onChanged;

  const WoofField({
    super.key,
    required this.label,
    required this.controller,
    required this.isValid,
    this.errorText,
    this.hint,
    this.password = false,
    this.autofocus = false,
    this.keyboard,
    this.capitalization = TextCapitalization.none,
    this.action = TextInputAction.next,
    this.autofill,
    this.onChanged,
  });

  @override
  State<WoofField> createState() => _WoofFieldState();
}

class _WoofFieldState extends State<WoofField> {
  final _focus = FocusNode();
  late bool _hide = widget.password;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge([_focus, widget.controller]),
        builder: (context, _) {
          final text = widget.controller.text;
          final focused = _focus.hasFocus;
          final showError = widget.errorText != null && !focused && text.isNotEmpty && !widget.isValid(text);
          final borderColor = showError ? C.red : (focused ? C.green : C.line);
          Widget? suffix;
          if (widget.password) {
            suffix = IconButton(
              onPressed: () => setState(() => _hide = !_hide),
              icon: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: C.green),
            );
          } else if (focused && widget.isValid(text)) {
            suffix = const Padding(
                padding: EdgeInsets.only(right: 6), child: Icon(Icons.check_circle_outline, color: C.green));
          }
          return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(widget.label, style: const TextStyle(fontWeight: FontWeight.w700, color: C.ink, fontSize: 16)),
            const SizedBox(height: 10),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: borderColor, width: focused || showError ? 2 : 1.5),
              ),
              child: TextField(
                controller: widget.controller,
                focusNode: _focus,
                autofocus: widget.autofocus,
                obscureText: _hide,
                keyboardType: widget.keyboard,
                textCapitalization: widget.capitalization,
                textInputAction: widget.action,
                autofillHints: widget.autofill,
                onChanged: widget.onChanged,
                cursorColor: C.green,
                style: const TextStyle(fontSize: 18, color: C.ink),
                decoration: InputDecoration(
                  hintText: widget.hint,
                  hintStyle: const TextStyle(color: Color(0xFFA3ADA6)),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 19),
                  suffixIcon: suffix,
                ),
              ),
            ),
            if (showError)
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 4),
                child: Row(children: [
                  const Icon(Icons.error_outline, size: 16, color: C.red),
                  const SizedBox(width: 6),
                  Expanded(child: Text(widget.errorText!, style: const TextStyle(color: C.red, fontSize: 14))),
                ]),
              ),
          ]);
        },
      );
}

/// Encart ocre où le chien parle (« Milo vous attend sagement. »).
class DogNote extends StatelessWidget {
  final String title, text;
  const DogNote({super.key, required this.title, required this.text});

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: appState,
        builder: (_, _) => Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: C.ocre, borderRadius: BorderRadius.circular(20)),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Dog(appState.dog, size: 58, headOnly: true),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: C.ink)),
                const SizedBox(height: 3),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(text,
                      key: ValueKey(text),
                      style: const TextStyle(fontSize: 14, color: Color(0xFF7A5C2E), height: 1.3)),
                ),
              ]),
            ),
          ]),
        ),
      );
}
