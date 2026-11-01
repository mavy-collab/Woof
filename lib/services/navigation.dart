import 'package:flutter/material.dart';

/// Permet d'ouvrir un écran depuis un service (lien reçu par e-mail, vérification anti-robots…).
final navigatorKey = GlobalKey<NavigatorState>();

/// Permet d'afficher un message (par exemple « un chien est tout près ») quel que soit l'écran ouvert.
final messengerKey = GlobalKey<ScaffoldMessengerState>();
