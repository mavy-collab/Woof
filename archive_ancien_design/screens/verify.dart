import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import '../widgets/common.dart';
import 'permissions.dart';

class VerifyScreen extends StatefulWidget {
  final String email;
  const VerifyScreen({super.key, required this.email});
  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen> {
  static const _cooldown = 45;
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  int _left = _cooldown;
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
    final complete = code.length == 6;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          child: Column(children: [
            const RoundBack(),
            Expanded(
              child: SingleChildScrollView(
                child: Column(children: [
                  const SizedBox(height: 12),
                  const FadeSlideIn(child: _MailHero()),
                  const SizedBox(height: 24),
                  const FadeSlideIn(
                      delay: Duration(milliseconds: 100),
                      child: Text('Vérifie ton e-mail',
                          textAlign: TextAlign.center, style: titleStyle)),
                  const SizedBox(height: 12),
                  const FadeSlideIn(
                      delay: Duration(milliseconds: 180),
                      child: Text("On t'a envoyé un code à 6 chiffres à",
                          textAlign: TextAlign.center, style: bodyGrey)),
                  const SizedBox(height: 12),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 240),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                      decoration: BoxDecoration(
                          color: C.blueSoft, borderRadius: BorderRadius.circular(30)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        const Icon(Icons.alternate_email, size: 18, color: C.blue),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(widget.email,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, color: C.navy, fontSize: 16)),
                        ),
                      ]),
                    ),
                  ),
                  const SizedBox(height: 32),
                  FadeSlideIn(
                    delay: const Duration(milliseconds: 320),
                    child: GestureDetector(
                      onTap: _focus.requestFocus,
                      child: SizedBox(
                        height: 72,
                        child: Stack(children: [
                          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                            for (var i = 0; i < 6; i++)
                              _CodeBox(
                                  char: i < code.length ? code[i] : null,
                                  active: i == code.length && _focus.hasFocus),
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
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                  LengthLimitingTextInputFormatter(6)
                                ],
                                onChanged: (_) => setState(() {}),
                              ),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  _ResendRow(
                    seconds: _left,
                    cooldown: _cooldown,
                    // TODO: renvoyer le code via le backend
                    onResend: () => setState(_startTimer),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 12),
            PrimaryButton('Valider',
                // TODO: vérifier le code côté serveur
                onTap: complete
                    ? () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => const PermissionsScreen()))
                    : null),
          ]),
        ),
      ),
    );
  }
}

/// Une case du code : vide, active (bord bleu + curseur) ou remplie (pop).
class _CodeBox extends StatelessWidget {
  final String? char;
  final bool active;
  const _CodeBox({this.char, this.active = false});

  @override
  Widget build(BuildContext context) {
    final filled = char != null;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      width: 48,
      height: 72,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: filled ? Colors.white : C.bg,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
            color: filled ? C.navy : (active ? C.blue : Colors.transparent), width: 2),
        boxShadow: filled
            ? softShadow
            : active
                ? [BoxShadow(color: C.blue.withValues(alpha: 0.22), blurRadius: 14)]
                : null,
      ),
      child: filled
          ? TweenAnimationBuilder<double>(
              key: ValueKey(char),
              tween: Tween(begin: 0.5, end: 1),
              duration: const Duration(milliseconds: 260),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Text(char!,
                  style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800, color: C.navy)),
            )
          : (active ? const _Caret() : null),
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
      AnimationController(vsync: this, duration: const Duration(milliseconds: 600))
        ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _c,
        child: Container(
            width: 2.5,
            height: 30,
            decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(2))),
      );
}

class _ResendRow extends StatelessWidget {
  final int seconds, cooldown;
  final VoidCallback onResend;
  const _ResendRow({required this.seconds, required this.cooldown, required this.onResend});

  @override
  Widget build(BuildContext context) {
    final ready = seconds == 0;
    return Column(children: [
      const Text('Pas reçu ?', style: TextStyle(color: C.grey, fontSize: 16)),
      const SizedBox(height: 10),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: ready
            ? Pressable(
                key: const ValueKey('ready'),
                onTap: onResend,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 12),
                  decoration:
                      BoxDecoration(color: C.navy, borderRadius: BorderRadius.circular(30)),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.refresh, size: 18, color: Colors.white),
                    SizedBox(width: 8),
                    Text('Renvoyer le code',
                        style: TextStyle(
                            color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)),
                  ]),
                ),
              )
            : Container(
                key: const ValueKey('wait'),
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                decoration:
                    BoxDecoration(color: C.bg, borderRadius: BorderRadius.circular(30)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        value: seconds / cooldown,
                        strokeWidth: 3,
                        color: C.navy,
                        backgroundColor: C.border),
                  ),
                  const SizedBox(width: 10),
                  Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text('Renvoyer le code dans 0:${seconds.toString().padLeft(2, '0')}',
                      style: const TextStyle(color: C.grey, fontSize: 15)))),
                ]),
              ),
      ),
    ]);
  }
}

/// Enveloppe flottante sur un disque pêche, avec une pastille patte.
class _MailHero extends StatefulWidget {
  const _MailHero();
  @override
  State<_MailHero> createState() => _MailHeroState();
}

class _MailHeroState extends State<_MailHero> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2400))
        ..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 190,
        height: 190,
        child: Stack(alignment: Alignment.center, children: [
          Container(
              width: 190,
              height: 190,
              decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFFF6EC), Color(0xFFFFE3C7)]))),
          AnimatedBuilder(
            animation: _c,
            builder: (_, child) => Transform.translate(
                offset: Offset(0, -7 * Curves.easeInOut.transform(_c.value)), child: child),
            child: SizedBox(width: 118, height: 86, child: CustomPaint(painter: _EnvelopePainter())),
          ),
          Positioned(
            right: 22,
            top: 30,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 700),
              curve: Curves.elasticOut,
              builder: (_, v, child) => Transform.scale(scale: v, child: child),
              child: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                    color: C.orange,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 3),
                    boxShadow: [BoxShadow(color: C.orange.withValues(alpha: 0.4), blurRadius: 12)]),
                child: const Icon(Icons.pets, size: 18, color: Colors.white),
              ),
            ),
          ),
        ]),
      );
}

class _EnvelopePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final r = RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(16));
    canvas.drawRRect(
        r.shift(const Offset(0, 10)),
        Paint()
          ..color = const Color(0x2212223D)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10));
    canvas.drawRRect(r, Paint()..color = Colors.white);
    canvas.drawRRect(
        r,
        Paint()
          ..color = C.navy
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4);
    canvas.drawPath(
        Path()
          ..moveTo(10, 14)
          ..lineTo(s.width / 2, s.height * 0.58)
          ..lineTo(s.width - 10, 14),
        Paint()
          ..color = C.navy
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round);
    canvas.drawLine(
        Offset(s.width * 0.22, s.height * 0.8),
        Offset(s.width * 0.5, s.height * 0.8),
        Paint()
          ..color = C.border
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_) => false;
}
