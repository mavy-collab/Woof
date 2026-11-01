import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/account.dart';
import '../widgets/common.dart';
import '../config.dart';
import '../services/backend.dart';
import 'legal.dart';
import 'login.dart';
import 'profile.dart';
import 'verify.dart';

/// Création de compte — étape 1 sur 3.
class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});
  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  static const minPassword = Config.minPassword;

  final _name = TextEditingController(text: appState.userName);
  final _email = TextEditingController(text: appState.email);
  final _pass = TextEditingController();
  bool _accepted = false;

  bool _nameOk(String v) => v.trim().isNotEmpty;
  bool _emailOk(String v) => _emailRe.hasMatch(v.trim());
  bool _passOk(String v) => v.length >= minPassword;

  bool get _valid =>
      _nameOk(_name.text) && _emailOk(_email.text) && _passOk(_pass.text) && _accepted;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  bool _busy = false;

  Future<void> _submit() async {
    final email = _email.text.trim();
    final name = _name.text.trim();
    setState(() => _busy = true);
    try {
      // Le mot de passe part directement au serveur : il n'est gardé nulle part dans l'appli.
      final needsCode = await backend.signUp(email: email, password: _pass.text, firstName: name);
      appState.update(() {
        appState.userName = name;
        appState.email = email;
      });
      if (!mounted) return;
      // Sans confirmation par e-mail (réglage du projet), on passe directement au profil.
      go(context, needsCode ? const VerifyScreen() : const ProfileScreen());
    } on BackendFailure catch (e) {
      if (mounted) showWoofMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AccountScaffold(
        title: 'Créer un compte',
        body: [
          const Eyebrow('VOTRE COMPTE · 1 SUR 3'),
          const SizedBox(height: 12),
          const AccountHeading('Le début d’une\nbelle balade.', 'Créez votre compte pour retrouver votre profil et votre compagnon.'),
          const SizedBox(height: 28),
          FadeSlideIn(
            delay: const Duration(milliseconds: 140),
            child: WoofField(
              label: 'Prénom',
              controller: _name,
              isValid: _nameOk,
              capitalization: TextCapitalization.words,
              autofill: const [AutofillHints.givenName],
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 20),
          FadeSlideIn(
            delay: const Duration(milliseconds: 190),
            child: WoofField(
              label: 'Adresse e-mail',
              controller: _email,
              isValid: _emailOk,
              errorText: 'Cette adresse e-mail n’a pas l’air valide.',
              keyboard: TextInputType.emailAddress,
              autofill: const [AutofillHints.email],
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 20),
          FadeSlideIn(
            delay: const Duration(milliseconds: 240),
            child: WoofField(
              label: 'Mot de passe',
              controller: _pass,
              isValid: _passOk,
              password: true,
              action: TextInputAction.done,
              autofill: const [AutofillHints.newPassword],
              onChanged: (_) => setState(() {}),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10, left: 2),
            child: Text(
              _pass.text.isEmpty || _passOk(_pass.text)
                  ? 'Au moins $minPassword caractères. Évitez un mot de passe déjà utilisé.'
                  : 'Encore ${minPassword - _pass.text.length} caractère${minPassword - _pass.text.length > 1 ? 's' : ''} pour sécuriser votre compte.',
              style: TextStyle(fontSize: 13.5, color: _pass.text.isNotEmpty && !_passOk(_pass.text) ? C.red : C.grey),
            ),
          ),
          const SizedBox(height: 14),
          _TermsCheck(value: _accepted, onChanged: (v) => setState(() => _accepted = v)),
        ],
        bottom: [
          WoofButton('Créer mon compte', icon: Icons.arrow_forward, busy: _busy, onTap: _valid ? _submit : null),
          LinkText('Déjà un compte ? Se connecter',
              onTap: () => Navigator.pushReplacement(
                  context, MaterialPageRoute(builder: (_) => const LoginScreen()))),
          if (!Config.hasBackend) const Center(child: Footnote('Mode démo · aucun compte réel')),
        ],
      );
}

/// Case « J’accepte… » : coche verte, grande zone tactile.
class _TermsCheck extends StatefulWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const _TermsCheck({required this.value, required this.onChanged});

  @override
  State<_TermsCheck> createState() => _TermsCheckState();
}

class _TermsCheckState extends State<_TermsCheck> {
  // Les deux liens du texte ouvrent les vraies pages.
  late final _terms = TapGestureRecognizer()..onTap = () => openLegal(context, LegalDoc.terms);
  late final _privacy = TapGestureRecognizer()..onTap = () => openLegal(context, LegalDoc.privacy);

  @override
  void dispose() {
    _terms.dispose();
    _privacy.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const link = TextStyle(color: C.green, decoration: TextDecoration.underline, decorationColor: C.green);
    return InkWell(
      onTap: () => widget.onChanged(!widget.value),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: widget.value ? C.green : Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: widget.value ? C.green : C.grey, width: 2),
              ),
              child: widget.value ? const Icon(Icons.check, size: 20, color: Colors.white) : null,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text.rich(
              TextSpan(style: const TextStyle(color: C.grey, fontSize: 15, height: 1.4), children: [
                TextSpan(text: 'J’accepte les '),
                TextSpan(text: 'Conditions d’utilisation', style: link, recognizer: _terms),
                TextSpan(text: ' et j’ai pris connaissance de la '),
                TextSpan(text: 'Politique de confidentialité', style: link, recognizer: _privacy),
                TextSpan(text: '.'),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
