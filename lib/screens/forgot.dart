import 'package:flutter/material.dart';
import '../config.dart';
import '../services/backend.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/account.dart';
import '../widgets/common.dart';

/// Mot de passe oublié : « On retrouve le bon chemin. »
class ForgotScreen extends StatefulWidget {
  const ForgotScreen({super.key});
  @override
  State<ForgotScreen> createState() => _ForgotScreenState();
}

class _ForgotScreenState extends State<ForgotScreen> {
  static final _emailRe = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');
  final _email = TextEditingController(text: appState.email);
  bool _sent = false;

  bool _emailOk(String v) => _emailRe.hasMatch(v.trim());

  bool _busy = false;

  /// Réponse volontairement identique que le compte existe ou non (le serveur ne le révèle pas).
  Future<void> _send() async {
    setState(() => _busy = true);
    try {
      await backend.sendPasswordReset(_email.text.trim());
      if (mounted) setState(() => _sent = true);
    } on BackendFailure catch (e) {
      if (mounted) showWoofMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AccountScaffold(
        title: 'Mot de passe oublié',
        body: [
          const FadeSlideIn(child: IconTile(Icons.key_outlined)),
          const SizedBox(height: 26),
          const AccountHeading('On retrouve\nle bon chemin.',
              'Un oubli, ça arrive. Indiquez l’adresse e-mail associée à votre compte Woof.'),
          const SizedBox(height: 22),
          WoofField(
            label: 'Adresse e-mail',
            controller: _email,
            isValid: _emailOk,
            errorText: 'Cette adresse e-mail n’a pas l’air valide.',
            keyboard: TextInputType.emailAddress,
            action: TextInputAction.done,
            autofill: const [AutofillHints.email],
            onChanged: (_) => setState(() => _sent = false),
          ),
          const SizedBox(height: 18),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
                color: Colors.white, borderRadius: BorderRadius.circular(20), border: Border.all(color: C.line, width: 1.5)),
            child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Icon(Icons.mail_outline, color: C.green, size: 24),
                SizedBox(width: 12),
                Expanded(
                    child: Text('Un lien dans votre boîte mail',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16.5, color: C.ink))),
              ]),
              SizedBox(height: 10),
              Text('Si un compte existe à cette adresse, vous recevrez un lien pour choisir un nouveau mot de passe.',
                  style: TextStyle(fontSize: 15, color: C.grey, height: 1.4)),
              SizedBox(height: 10),
              Text('Le lien sera valable pendant 30 minutes.', style: TextStyle(fontSize: 13.5, color: C.green)),
            ]),
          ),
          const SizedBox(height: 14),
          const DogNote(
              title: 'Un coup d’œil aux indésirables ?',
              text: 'Le message peut s’y glisser. Vous n’avez pas besoin de créer un nouveau compte.'),
        ],
        bottom: [
          WoofButton(_sent ? 'Lien envoyé · regardez votre boîte mail' : 'Recevoir le lien',
              icon: _sent ? Icons.check : null,
              busy: _busy,
              onTap: _emailOk(_email.text) ? _send : null),
          LinkText('Revenir à la connexion', onTap: () => Navigator.maybePop(context)),
          if (!Config.hasBackend) const Center(child: Footnote('Mode démo · aucun e-mail n’est envoyé')),
        ],
      );
}
