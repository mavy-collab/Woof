import 'package:flutter/material.dart';
import '../config.dart';
import '../services/backend.dart';
import '../theme.dart';
import '../widgets/account.dart';
import '../widgets/common.dart';
import 'routes.dart';

/// Écran ouvert par le lien « mot de passe oublié » reçu par e-mail : on choisit un nouveau mot de passe.
class NewPasswordScreen extends StatefulWidget {
  const NewPasswordScreen({super.key});
  @override
  State<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends State<NewPasswordScreen> {
  final _pass = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;

  bool _passOk(String v) => v.length >= Config.minPassword;
  bool _sameOk(String v) => v == _pass.text && v.isNotEmpty;
  bool get _valid => _passOk(_pass.text) && _sameOk(_confirm.text);

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      await backend.setNewPassword(_pass.text);
      if (!mounted) return;
      showWoofMessage(context, 'Mot de passe modifié. Vous êtes connecté.', error: false);
      goHome(context);
    } on BackendFailure catch (e) {
      if (mounted) showWoofMessage(context, e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _pass.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AccountScaffold(
        title: 'Nouveau mot de passe',
        body: [
          const FadeSlideIn(child: IconTile(Icons.lock_reset_outlined)),
          const SizedBox(height: 26),
          const AccountHeading('Choisissez\nun nouveau départ.',
              'Un mot de passe que vous n’utilisez nulle part ailleurs.'),
          const SizedBox(height: 22),
          WoofField(
            label: 'Nouveau mot de passe',
            controller: _pass,
            isValid: _passOk,
            errorText: 'Au moins ${Config.minPassword} caractères.',
            password: true,
            action: TextInputAction.next,
            autofill: const [AutofillHints.newPassword],
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          WoofField(
            label: 'Confirmez le mot de passe',
            controller: _confirm,
            isValid: _sameOk,
            errorText: 'Les deux mots de passe ne sont pas identiques.',
            password: true,
            action: TextInputAction.done,
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 14),
          Text('Au moins ${Config.minPassword} caractères. Évitez un mot de passe déjà utilisé.',
              style: const TextStyle(fontSize: 14, color: C.grey, height: 1.4)),
        ],
        bottom: [
          WoofButton('Enregistrer', icon: Icons.check, busy: _busy, onTap: _valid ? _save : null),
        ],
      );
}
