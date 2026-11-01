import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/directions_service.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets/common.dart';
import '../widgets/dog.dart';
import 'arrival.dart';

enum Phase { walking, redLight }

/// Écran de guidage en réalité augmentée.
/// Pour l'instant la scène est dessinée et le déroulé est simulé :
/// TODO: remplacer le fond par CameraPreview, placer le chien via ARCore/ARKit,
/// et piloter [_phase] avec VisionService (détection des feux) + position GPS.
class GuidanceScreen extends StatefulWidget {
  final WalkRoute route;
  const GuidanceScreen({super.key, required this.route});
  @override
  State<GuidanceScreen> createState() => _GuidanceScreenState();
}

class _GuidanceScreenState extends State<GuidanceScreen> {
  final _timers = <Timer>[];
  Phase _phase = Phase.walking;
  bool _sound = true;
  late int _minutes = (widget.route.minutes * 0.7).round();
  late int _meters = (widget.route.meters * 0.73).round();

  @override
  void initState() {
    super.initState();
    _timers
      ..add(Timer(const Duration(seconds: 6), () => setState(() => _phase = Phase.redLight)))
      ..add(Timer(const Duration(seconds: 12), _green))
      ..add(Timer(const Duration(seconds: 17), _arrive));
  }

  void _green() {
    HapticFeedback.heavyImpact(); // le téléphone vibre quand le feu passe au vert
    setState(() {
      _phase = Phase.walking;
      _minutes = 3;
      _meters = 240;
    });
  }

  void _arrive() => Navigator.pushReplacement(
      context, MaterialPageRoute(builder: (_) => ArrivalScreen(route: widget.route)));

  @override
  void dispose() {
    for (final t in _timers) {
      t.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final red = _phase == Phase.redLight;
    final b = appState.breed;
    return Scaffold(
      backgroundColor: const Color(0xFFBCD0E2),
      body: Stack(children: [
        Positioned.fill(child: red ? const _CrossingScene() : const _StreetScene()),
        if (!red)
          Positioned.fill(
            child: Align(
              alignment: const Alignment(0.05, 0.35),
              child: FadeSlideIn(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Bubble('Par ici !', light: true),
                  const SizedBox(height: 70),
                  Stack(alignment: Alignment.bottomCenter, children: [
                    Container(
                      width: 150,
                      height: 22,
                      margin: const EdgeInsets.only(bottom: 4),
                      decoration: const BoxDecoration(
                          color: Color(0x33000000), borderRadius: BorderRadius.all(Radius.elliptical(75, 11))),
                    ),
                    WalkingDog(color: Color(b.color), dark: Color(b.dark), size: 170),
                  ]),
                ]),
              ),
            ),
          ),
        if (red)
          Positioned.fill(
            child: Align(
              alignment: const Alignment(0, 0.62),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                const Bubble("Je t'attends !"),
                const SizedBox(height: 16),
                Dog(color: Color(b.color), dark: Color(b.dark), size: 130, sitting: true),
              ]),
            ),
          ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(children: [
              red ? _redBanner() : _turnBanner(),
              const Spacer(),
              red ? _warning() : _bottomBar(),
            ]),
          ),
        ),
      ]),
    );
  }

  Widget _turnBanner() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: C.navy, borderRadius: BorderRadius.circular(30)),
        child: Row(children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(color: C.blue, borderRadius: BorderRadius.circular(18)),
            child: const Icon(Icons.turn_right, color: Colors.white, size: 32),
          ),
          const SizedBox(width: 16),
          const Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('40 m', style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w800)),
              Text('puis tourne à droite, rue de Rivoli',
                  style: TextStyle(color: Color(0xFFC3CCE0), fontSize: 16)),
            ]),
          ),
        ]),
      );

  Widget _redBanner() => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(30),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 16)]),
        child: Row(children: [
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(color: const Color(0xFFFFE5E3), borderRadius: BorderRadius.circular(18)),
            child: const Icon(Icons.traffic, color: C.red, size: 32),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Text('Feu rouge, on attend',
                  style: TextStyle(color: C.navy, fontSize: 22, fontWeight: FontWeight.w800)),
              Text("${appState.dogName} s'assoit jusqu'au feu vert.",
                  style: const TextStyle(color: C.grey, fontSize: 16)),
            ]),
          ),
        ]),
      );

  Widget _warning() => Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(color: C.navy, borderRadius: BorderRadius.circular(30)),
        child: const Row(children: [
          Icon(Icons.error_outline, color: Colors.white, size: 30),
          SizedBox(width: 16),
          Expanded(
              child: Text(
                  'Regarde la route avant de traverser. Ton téléphone vibre quand le feu passe au vert.',
                  style: TextStyle(color: Colors.white, fontSize: 17, height: 1.35))),
        ]),
      );

  Widget _bottomBar() => Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(34)),
        child: Row(children: [
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text.rich(TextSpan(children: [
                TextSpan(text: '$_minutes min', style: const TextStyle(fontWeight: FontWeight.w900, color: C.navy)),
                TextSpan(text: ' · $_meters m', style: const TextStyle(color: C.grey)),
              ], ), style: const TextStyle(fontSize: 24)),
              Text('Arrivée ${_fmt(widget.route.arrival)} · ${appState.dogName} te guide',
                  style: const TextStyle(color: C.grey, fontSize: 14)),
            ]),
          ),
          IconButton.filled(
            onPressed: () => setState(() => _sound = !_sound),
            style: IconButton.styleFrom(
                backgroundColor: C.bg, foregroundColor: C.navy, fixedSize: const Size(60, 60)),
            icon: Icon(_sound ? Icons.volume_up_outlined : Icons.volume_off_outlined),
          ),
          const SizedBox(width: 10),
          IconButton.filled(
            onPressed: () => Navigator.pop(context),
            style: IconButton.styleFrom(
                backgroundColor: C.red, foregroundColor: Colors.white, fixedSize: const Size(60, 60)),
            icon: const Icon(Icons.close),
          ),
        ]),
      );

  String _fmt(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}

/// Rue en perspective (placeholder du flux caméra).
class _StreetScene extends StatelessWidget {
  const _StreetScene();
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _StreetPainter());
}

void _sky(Canvas canvas, Size s) {
  canvas.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFF9DBBDA), Color(0xFFD6E4F0)])
            .createShader(Offset.zero & s));
  canvas.drawCircle(Offset(s.width * 0.78, s.height * 0.12), 38,
      Paint()..color = const Color(0x66FFFFFF)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));
}

void _windows(Canvas canvas, Rect area, {int cols = 3, int rows = 4}) {
  final p = Paint()..color = const Color(0xFF7D8FA6);
  final cw = area.width / (cols * 2 - 1), ch = area.height / (rows * 2 - 1);
  for (var r = 0; r < rows; r++) {
    for (var c = 0; c < cols; c++) {
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTWH(area.left + c * cw * 2, area.top + r * ch * 2, cw, ch), const Radius.circular(3)),
          p);
    }
  }
}

void _vignette(Canvas canvas, Size s) {
  canvas.drawRect(
      Offset.zero & s,
      Paint()
        ..shader = RadialGradient(
                center: const Alignment(0, 0.1),
                radius: 1.1,
                colors: [Colors.transparent, Colors.black.withValues(alpha: 0.22)])
            .createShader(Offset.zero & s));
}

class _StreetPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    _sky(canvas, s);
    // immeubles latéraux
    canvas.drawPath(
        Path()..moveTo(0, h * 0.12)..lineTo(w * 0.38, h * 0.36)..lineTo(w * 0.38, h * 0.46)..lineTo(0, h * 0.5)..close(),
        Paint()..color = const Color(0xFF9A8774));
    canvas.drawPath(
        Path()..moveTo(w, h * 0.08)..lineTo(w * 0.62, h * 0.36)..lineTo(w * 0.62, h * 0.46)..lineTo(w, h * 0.5)..close(),
        Paint()..color = const Color(0xFFCDBDA7));
    _windows(canvas, Rect.fromLTWH(w * 0.04, h * 0.27, w * 0.24, h * 0.14), rows: 3);
    _windows(canvas, Rect.fromLTWH(w * 0.72, h * 0.24, w * 0.22, h * 0.16), rows: 3);
    // sol : trottoirs puis chaussée piétonne
    canvas.drawRect(Rect.fromLTWH(0, h * 0.46, w, h * 0.54), Paint()..color = const Color(0xFFA9ABB1));
    final vx = w * 0.5, vy = h * 0.42;
    canvas.drawPath(
        Path()..moveTo(vx - 36, vy + h * 0.04)..lineTo(vx + 36, vy + h * 0.04)..lineTo(w * 0.88, h)..lineTo(w * 0.12, h)..close(),
        Paint()
          ..shader = const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0xFFD2D0CA), Color(0xFFC0BEB7)])
              .createShader(Offset.zero & s));
    for (final left in [true, false]) {
      canvas.drawPath(
          Path()
            ..moveTo(left ? 0 : w, h * 0.7)
            ..lineTo(left ? w * 0.1 : w * 0.9, h)
            ..lineTo(left ? 0 : w, h)
            ..close(),
          Paint()..color = const Color(0xFF8A9871));
    }
    // points de guidage lumineux
    for (var i = 0; i < 6; i++) {
      final t = i / 5;
      final c = Offset(w * (0.55 - 0.05 * t), h * (0.47 + 0.4 * t * t + 0.1 * t));
      final r = 5 + 8 * t;
      canvas.drawCircle(c, r * 2, Paint()..color = C.blue.withValues(alpha: 0.2));
      canvas.drawCircle(c, r, Paint()..color = C.blue);
      canvas.drawCircle(c.translate(-r * 0.25, -r * 0.25), r * 0.3, Paint()..color = Colors.white.withValues(alpha: 0.6));
    }
    _vignette(canvas, s);
  }

  @override
  bool shouldRepaint(_) => false;
}

class _CrossingScene extends StatelessWidget {
  const _CrossingScene();
  @override
  Widget build(BuildContext context) => CustomPaint(painter: _CrossingPainter());
}

class _CrossingPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    _sky(canvas, s);
    canvas.drawRect(Rect.fromLTWH(0, h * 0.21, w, h * 0.27), Paint()..color = const Color(0xFFBBAA96));
    _windows(canvas, Rect.fromLTWH(w * 0.07, h * 0.27, w * 0.6, h * 0.12), cols: 4, rows: 2);
    canvas.drawRect(Rect.fromLTWH(0, h * 0.47, w, h * 0.24), Paint()..color = const Color(0xFF6E7178));
    canvas.drawRect(Rect.fromLTWH(0, h * 0.71, w, h * 0.29), Paint()..color = const Color(0xFFC9C8C3));
    final stripe = Paint()..color = const Color(0xFFF2F2EE);
    for (var i = 0; i < 4; i++) {
      final y = h * (0.485 + i * 0.045);
      final inset = w * (0.24 - i * 0.04);
      canvas.drawRRect(
          RRect.fromRectAndRadius(Rect.fromLTWH(inset, y, w - 2 * inset, h * 0.03), const Radius.circular(3)),
          stripe);
    }
    // feu rouge avec halo
    canvas.drawRect(Rect.fromLTWH(w * 0.82, h * 0.3, w * 0.04, h * 0.25), Paint()..color = const Color(0xFF3D414B));
    canvas.drawRRect(
        RRect.fromRectAndRadius(Rect.fromLTWH(w * 0.78, h * 0.29 - 20, w * 0.09, h * 0.1), const Radius.circular(10)),
        Paint()..color = const Color(0xFF22252C));
    final red = Offset(w * 0.825, h * 0.29 + 8);
    canvas.drawCircle(red, 26, Paint()..color = const Color(0x55E5484D)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
    canvas.drawCircle(red, 14, Paint()..color = const Color(0xFFE5484D));
    canvas.drawCircle(Offset(w * 0.825, h * 0.29 + 44), 14, Paint()..color = const Color(0xFF3D414B));
    _vignette(canvas, s);
  }

  @override
  bool shouldRepaint(_) => false;
}
