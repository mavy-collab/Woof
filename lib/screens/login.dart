import 'package:flutter/material.dart';
import '../config.dart';
import '../services/backend.dart';
import '../state.dart';
import '../widgets/account.dart';
import '../widgets/common.dart';
import 'forgot.dart';
import 'routes.dart';
import 'signup.dart';

/// Connexion : « Heureux de vous retrouver. »
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  final _email = TextEditingController(text: appState.email);
  final _pass = TextEditingController();

  bool _emailOk(String v) => _emailRe.hasMatch(v.trim());
  bool _passOk(String v) => v.isNotEmpty;
  bool get _valid => _emailOk(_email.text) && _passOk(_pass.text);

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  bool _busy = false;

  Future<void> _submit() async {
    final email = _email.text.trim();
    setState(() => _busy = true);
    try {
      await backend.signIn(email: email, password: _pass.text);
      appState.update(() => appState.email = email);
      // On retrouve le prénom, l'avatar et le compagnon préféré enregistrés.
      try {
        final profile = await backend.loadProfile();
        if (profile != null) appState.applyProfile(profile);
      } on BackendFailure {
        // Profil indisponible : on entre quand même avec les réglages par défaut.
      }
      if (mounted) goHome(context);
    } on BackendFailure catch (e) {
      if (mounted) showWoofMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AccountScaffold(
        title: 'Se connecter',
        body: [
          const FadeSlideIn(child: WoofLogo(size: 34)),
          const SizedBox(height: 26),
          const AccountHeading('Heureux de\nvous retrouver.', 'Votre compagnon est prêt pour une nouvelle balade. Et vous ?'),
          const SizedBox(height: 28),
          FadeSlideIn(
            delay: const Duration(milliseconds: 140),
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
            delay: const Duration(milliseconds: 190),
            child: WoofField(
              label: 'Mot de passe',
              controller: _pass,
              isValid: _passOk,
              password: true,
              action: TextInputAction.done,
              autofill: const [AutofillHints.password],
              onChanged: (_) => setState(() {}),
            ),
          ),
          const SizedBox(height: 4),
          LinkText('Mot de passe oublié ?', center: false, onTap: () => go(context, const ForgotScreen())),
          const SizedBox(height: 12),
          const DogNote(
              title: 'Votre compagnon a gardé votre place.',
              text: 'Reconnectez-vous pour retrouver votre compagnon préféré.'),
        ],
        bottom: [
          WoofButton('Se connecter', icon: Icons.arrow_forward, busy: _busy, onTap: _valid ? _submit : null),
          LinkText('Pas encore de compte ? S’inscrire',
              onTap: () => Navigator.pushReplacement(
                  context, MaterialPageRoute(builder: (_) => const SignUpScreen()))),
          if (!Config.hasBackend) const Center(child: Footnote('Mode démo · aucun compte réel')),
        ],
      );
}
