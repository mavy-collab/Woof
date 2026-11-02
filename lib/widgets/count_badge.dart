import 'dart:async';
import 'package:flutter/material.dart';
import '../services/alerts.dart';
import '../services/chat_service.dart';
import '../theme.dart';

/// Texte de la bulle : le nombre, ou « 99+ » au-delà.
String badgeText(int count) => count > 99 ? '99+' : '$count';

/// Pose une bulle rouge avec un nombre sur le coin de [child]. Rien ne s'affiche à zéro.
class CountBadge extends StatelessWidget {
  final int count;
  final Widget child;
  const CountBadge({super.key, required this.count, required this.child});

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return child;
    return Semantics(
      label: '$count notification${count > 1 ? 's' : ''}',
      child: Stack(clipBehavior: Clip.none, children: [
        child,
        Positioned(
          top: -4,
          right: -4,
          child: ExcludeSemantics(
            child: Container(
              constraints: const BoxConstraints(minWidth: 20, minHeight: 20),
              padding: const EdgeInsets.symmetric(horizontal: 5),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: C.red,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Text(badgeText(count),
                  style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w800, height: 1.1)),
            ),
          ),
        ),
      ]),
    );
  }
}

/// La bulle des notifications de l'appli (messages non lus + os reçus), qui se tient à jour toute seule tant que
/// l'écran est ouvert : la liste des discussions est relue toutes les 30 secondes.
class AlertBadge extends StatefulWidget {
  final Widget child;
  const AlertBadge({super.key, required this.child});

  @override
  State<AlertBadge> createState() => _AlertBadgeState();
}

class _AlertBadgeState extends State<AlertBadge> {
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _poll = Timer.periodic(const Duration(seconds: 30), (_) => chats.refresh());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: alerts,
        builder: (_, _) => CountBadge(count: alerts.total, child: widget.child),
      );
}
