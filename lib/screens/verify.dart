import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/account.dart';
import '../widgets/common.dart';
import '../services/backend.dart';
import 'profile.dart';

/// Vérification de l'e-mail — étape 2 sur 3.
class VerifyScreen extends StatefulWidget {
  const VerifyScreen({super.key});
  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen> {
  static const _cooldown = 45;
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  int _left = _cooldown;
  bool _busy = false;
  String? _error;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() => setState(() {}));
    _startTimer();
  }

  void _startTimer() {
    _left = _cooldown;
    _t?.cancel();
    _t = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_left == 0) {
        t.cancel();
      } else {
        setState(() => _left--);
      }
    });
  }

  Future<void> _verify() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await backend.verifySignupCode(email: appState.email, code: _ctrl.text);
      if (mounted) go(context, const ProfileScreen());
    } on BackendFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resend() async {
    try {
      await backend.resendSignupCode(appState.email);
      if (!mounted) return;
      setState(_startTimer);
      showWoofMessage(context, 'Un nouveau code vient d’être envoyé.', error: false);
    } on BackendFailure catch (e) {
      if (mounted) showWoofMessage(context, e.message);
    }
  }

  @override
  void dispose() {
    _t?.cancel();
    _ctrl.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final code = _ctrl.text;
    final remaining = 6 - code.length;
    return AccountScaffold(
      title: 'Vérifier mon e-mail',
      body: [
        const FadeSlideIn(child: IconTile(Icons.mark_email_read_outlined)),
        const SizedBox(height: 22),
        const Eyebrow('VOTRE COMPTE · 2 SUR 3'),
        const SizedBox(height: 12),
        const AccountHeading('Un petit code,\net c’est à vous.',
            'Saisissez le code à 6 chiffres envoyé à votre adresse e-mail pour valider votre compte.'),
        const SizedBox(height: 22),
        Text(appState.email.isEmpty ? 'camille.martin@email.fr' : appState.email,
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: C.ink)),
        LinkText('Modifier mon adresse e-mail', center: false, onTap: () => Navigator.maybePop(context)),
        const SizedBox(height: 14),
        const Text('Code à 6 chiffres', style: TextStyle(fontWeight: FontWeight.w700, color: C.ink, fontSize: 16)),
        const SizedBox(height: 10),
        GestureDetector(
          onTap: _focus.requestFocus,
          child: SizedBox(
            height: 62,
            child: Stack(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                for (var i = 0; i < 6; i++)
                  _CodeBox(
                    error: _error != null,
                    char: i < code.length ? code[i] : null,
                    active: i == code.length && _focus.hasFocus,
                  ),
              ]),
              // Champ invisible qui capte la saisie (clavier, collage, SMS).
              Positioned.fill(
                child: Opacity(
                  opacity: 0,
                  child: TextField(
                    controller: _ctrl,
                    focusNode: _focus,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    autofillHints: const [AutofillHints.oneTimeCode],
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
                    onChanged: (_) => setState(() => _error = null),
                  ),
                ),
              ),
            ]),
          ),
        ),
        const SizedBox(height: 10),
        Text(
          _error ?? (remaining == 0
              ? 'Code complet · le code expire dans 10 minutes.'
              : 'Encore $remaining chiffre${remaining > 1 ? 's' : ''} · le code expire dans 10 minutes.'),
          style: TextStyle(fontSize: 14, color: _error != null ? C.red : C.grey),
        ),
        const SizedBox(height: 8),
        Center(
          child: LinkText(
            _left == 0
                ? 'Vous n’avez rien reçu ? Renvoyer le code'
                : 'Renvoyer le code dans 0:${_left.toString().padLeft(2, '0')}',
            onTap: _left == 0 ? _resend : null,
          ),
        ),
        const SizedBox(height: 8),
        const DogNote(
            title: 'Votre compagnon vous attend sagement.',
            text: 'Pensez à vérifier les courriers indésirables si le message n’arrive pas.'),
      ],
      bottom: [
        WoofButton('Vérifier mon e-mail', busy: _busy, onTap: remaining == 0 ? _verify : null),
        const SizedBox(height: 10),
        const Center(child: Footnote('Code et vérification simulés')),
      ],
    );
  }
}

/// Une case du code : vide (tiret), active (bord vert + curseur) ou remplie.
class _CodeBox extends StatelessWidget {
  final String? char;
  final bool active;
  final bool error;
  const _CodeBox({this.char, this.active = false, this.error = false});

  @override
  Widget build(BuildContext context) {
    final filled = char != null;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: 50,
      height: 62,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: error ? C.red : (active ? C.green : C.line), width: active || error ? 2.5 : 1.5),
      ),
      child: filled
          ? TweenAnimationBuilder<double>(
              key: ValueKey(char),
              tween: Tween(begin: 0.6, end: 1),
              duration: const Duration(milliseconds: 240),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Text(char!, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700, color: C.ink)),
            )
          : active
              ? const _Caret()
              : const Text('–', style: TextStyle(fontSize: 22, color: Color(0xFFCBD2C8))),
    );
  }
}

class _Caret extends StatefulWidget {
  const _Caret();
  @override
  State<_Caret> createState() => _CaretState();
}

class _CaretState extends State<_Caret> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 600))..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _c,
        child: Container(width: 2.5, height: 28, decoration: BoxDecoration(color: C.green, borderRadius: BorderRadius.circular(2))),
      );
}
