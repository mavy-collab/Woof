import 'package:flutter/material.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';
import 'verify.dart';

const _ok = Color(0xFF1E9E5A);

class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});
  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _name = TextEditingController(),
      _email = TextEditingController(),
      _pass = TextEditingController();
  bool _accepted = false, _showPass = false;

  bool get _nameOk => _name.text.trim().isNotEmpty;
  bool get _emailOk => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(_email.text.trim());
  bool get _passOk => _pass.text.length >= 8 && RegExp(r'\d').hasMatch(_pass.text);
  bool get _valid => _nameOk && _emailOk && _passOk && _accepted;

  /// Force du mot de passe : 0 à 4.
  int get _strength {
    final p = _pass.text;
    if (p.isEmpty) return 0;
    var s = 0;
    if (p.length >= 8) s++;
    if (RegExp(r'\d').hasMatch(p)) s++;
    if (RegExp(r'[A-Z]').hasMatch(p) && RegExp(r'[a-z]').hasMatch(p)) s++;
    if (p.length >= 12 || RegExp(r'[^A-Za-z0-9]').hasMatch(p)) s++;
    return s;
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _pass.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
            child: Column(children: [
              Expanded(
                child: ListView(
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                    children: [
                      const RoundBack(),
                      const SizedBox(height: 20),
                      const FadeSlideIn(child: _Header()),
                      const SizedBox(height: 26),
                      FadeSlideIn(
                          delay: const Duration(milliseconds: 100),
                          child: _GoogleButton(onTap: () {} /* TODO: brancher Google Sign-In */)),
                      const FadeSlideIn(
                        delay: Duration(milliseconds: 160),
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 22),
                          child: Row(children: [
                            Expanded(child: Divider(color: Color(0xFFE3E7EF))),
                            Padding(
                                padding: EdgeInsets.symmetric(horizontal: 16),
                                child: Text('ou avec ton e-mail',
                                    style: TextStyle(color: C.grey, fontSize: 15))),
                            Expanded(child: Divider(color: Color(0xFFE3E7EF))),
                          ]),
                        ),
                      ),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 220),
                        child: _Field(
                          label: 'Prénom',
                          icon: Icons.person_outline,
                          controller: _name,
                          valid: _nameOk,
                          onChanged: () => setState(() {}),
                          capitalization: TextCapitalization.words,
                          hint: 'Ton prénom',
                          hints: const [AutofillHints.givenName],
                        ),
                      ),
                      const SizedBox(height: 18),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 280),
                        child: _Field(
                          label: 'E-mail',
                          icon: Icons.mail_outline,
                          controller: _email,
                          valid: _emailOk,
                          onChanged: () => setState(() {}),
                          keyboard: TextInputType.emailAddress,
                          hint: 'toi@exemple.com',
                          hints: const [AutofillHints.email],
                          error: _email.text.isNotEmpty && !_emailOk && !_emailTyping
                              ? "Cette adresse e-mail n'a pas l'air valide."
                              : null,
                        ),
                      ),
                      const SizedBox(height: 18),
                      FadeSlideIn(
                        delay: const Duration(milliseconds: 340),
                        child: _Field(
                          label: 'Mot de passe',
                          icon: Icons.lock_outline,
                          controller: _pass,
                          valid: _passOk,
                          onChanged: () => setState(() {}),
                          obscure: !_showPass,
                          hint: '••••••••',
                          hints: const [AutofillHints.newPassword],
                          trailing: IconButton(
                            onPressed: () => setState(() => _showPass = !_showPass),
                            icon: Icon(
                                _showPass ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                                color: C.grey),
                          ),
                          footer: _StrengthMeter(strength: _strength, ok: _passOk),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ]),
              ),
              // Hors de la liste : toujours visible, même clavier ouvert ou petit écran.
              const SizedBox(height: 8),
              _TermsCheck(value: _accepted, onChanged: (v) => setState(() => _accepted = v)),
              const SizedBox(height: 14),
              PrimaryButton('Continuer', onTap: _valid ? _submit : null),
            ]),
          ),
        ),
      );

  // On n'affiche pas l'erreur e-mail pendant que le champ vient d'être modifié
  // sans point/arobase (évite un message agressif à chaque lettre).
  bool get _emailTyping => !_email.text.contains('@') || !_email.text.contains('.');

  void _submit() {
    appState.update(() => appState.userName = _name.text.trim());
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => VerifyScreen(email: _email.text.trim())));
  }
}

/// Titre + chien assis dans un disque pêche.
class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
        const Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Crée ton compte', style: titleStyle),
            SizedBox(height: 8),
            Text("Ton chien t'attend déjà.", style: bodyGrey),
          ]),
        ),
        const SizedBox(width: 12),
        SizedBox(
          width: 92,
          height: 92,
          child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            Container(
              decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFFF6EC), Color(0xFFFFE0C0)])),
            ),
            Positioned(
              bottom: 6,
              child: Dog(
                  color: appState.breed.colorValue,
                  dark: appState.breed.darkValue,
                  size: 66,
                  sitting: true),
            ),
            Positioned(
              top: -4,
              right: -6,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                    color: C.navy,
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: softShadow),
                child: const Text('Ouaf !',
                    style: TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ),
      ]);
}

class _GoogleButton extends StatelessWidget {
  final VoidCallback onTap;
  const _GoogleButton({required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
        onTap: onTap,
        child: Container(
          height: 64,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: C.border, width: 1.5),
            boxShadow: softShadow,
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            // « G » aux 4 couleurs Google.
            ShaderMask(
              blendMode: BlendMode.srcIn,
              shaderCallback: (r) => const SweepGradient(
                colors: [
                  Color(0xFF4285F4),
                  Color(0xFF34A853),
                  Color(0xFFFBBC05),
                  Color(0xFFEA4335),
                  Color(0xFF4285F4),
                ],
                stops: [0.0, 0.3, 0.5, 0.75, 1.0],
              ).createShader(r),
              child: const Text('G',
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.w900, height: 1)),
            ),
            const SizedBox(width: 14),
            const Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Continuer avec Google',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: C.navy)),
              ),
            ),
          ]),
        ),
      );
}

/// Champ avec libellé, icône, coche verte quand valide, message d'erreur et pied de page.
class _Field extends StatelessWidget {
  final String label, hint;
  final IconData icon;
  final TextEditingController controller;
  final bool valid, obscure;
  final VoidCallback onChanged;
  final TextInputType? keyboard;
  final TextCapitalization capitalization;
  final Iterable<String>? hints;
  final Widget? trailing, footer;
  final String? error;

  const _Field({
    required this.label,
    required this.icon,
    required this.controller,
    required this.valid,
    required this.onChanged,
    required this.hint,
    this.obscure = false,
    this.keyboard,
    this.capitalization = TextCapitalization.none,
    this.hints,
    this.trailing,
    this.footer,
    this.error,
  });

  @override
  Widget build(BuildContext context) {
    final hasError = error != null;
    OutlineInputBorder border(Color c, [double w = 2]) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: c, width: w));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style: const TextStyle(fontWeight: FontWeight.w700, color: C.navy, fontSize: 16)),
      const SizedBox(height: 8),
      TextField(
        controller: controller,
        obscureText: obscure,
        keyboardType: keyboard,
        textCapitalization: capitalization,
        autofillHints: hints,
        textInputAction: TextInputAction.next,
        onChanged: (_) => onChanged(),
        style: const TextStyle(fontSize: 17, color: C.navy),
        decoration: InputDecoration(
          hintText: hint,
          filled: true,
          fillColor: C.bg,
          prefixIcon: Icon(icon, color: valid ? _ok : C.grey),
          suffixIcon: trailing ??
              (valid
                  ? const Padding(
                      padding: EdgeInsets.only(right: 4),
                      child: Icon(Icons.check_circle, color: _ok))
                  : null),
          enabledBorder: border(hasError ? C.red : Colors.transparent),
          focusedBorder: border(hasError ? C.red : C.blue),
        ),
      ),
      if (hasError)
        Padding(
          padding: const EdgeInsets.only(top: 8, left: 4),
          child: Row(children: [
            const Icon(Icons.error_outline, size: 16, color: C.red),
            const SizedBox(width: 6),
            Expanded(child: Text(error!, style: const TextStyle(color: C.red, fontSize: 14))),
          ]),
        ),
      ?footer,
    ]);
  }
}

/// Barre de force (4 segments) + rappel de la règle.
class _StrengthMeter extends StatelessWidget {
  final int strength;
  final bool ok;
  const _StrengthMeter({required this.strength, required this.ok});

  @override
  Widget build(BuildContext context) {
    const labels = ['', 'Faible', 'Moyen', 'Bon', 'Excellent'];
    final colors = [C.border, C.red, C.orange, const Color(0xFF8BC34A), _ok];
    final color = colors[strength];
    return Padding(
      padding: const EdgeInsets.only(top: 10, left: 2),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          for (var i = 0; i < 4; i++)
            Expanded(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                height: 5,
                margin: EdgeInsets.only(right: i == 3 ? 0 : 6),
                decoration: BoxDecoration(
                    color: i < strength ? color : const Color(0xFFE3E7EF),
                    borderRadius: BorderRadius.circular(3)),
              ),
            ),
          SizedBox(
            width: 78,
            child: Text(labels[strength],
                textAlign: TextAlign.right,
                style: TextStyle(color: color, fontSize: 13, fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Icon(ok ? Icons.check_circle : Icons.info_outline, size: 16, color: ok ? _ok : C.grey),
          const SizedBox(width: 6),
          Text('8 caractères minimum, dont un chiffre.',
              style: TextStyle(color: ok ? _ok : C.grey, fontSize: 14)),
        ]),
      ]),
    );
  }
}

/// Case « J'accepte les conditions » : grande zone tactile, coche navy animée.
class _TermsCheck extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  const _TermsCheck({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    const link = TextStyle(color: C.navy, decoration: TextDecoration.underline);
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: value ? C.navy : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: value ? C.navy : C.grey, width: 2),
            ),
            child: value ? const Icon(Icons.check, size: 20, color: Colors.white) : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text.rich(
              TextSpan(style: const TextStyle(color: C.grey, fontSize: 15, height: 1.35), children: [
                const TextSpan(text: "J'accepte les "),
                // TODO: ouvrir les vraies pages (conditions, confidentialité)
                const TextSpan(text: "conditions d'utilisation", style: link),
                const TextSpan(text: ' et la '),
                const TextSpan(text: 'politique de confidentialité', style: link),
                const TextSpan(text: '.'),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
