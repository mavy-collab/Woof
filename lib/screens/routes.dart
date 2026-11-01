import 'package:flutter/material.dart';
import '../services/plan_service.dart';
import 'concept.dart';

/// Fin du parcours de compte : on repart d'une pile vide sur l'écran « Qui vous accompagne ? ».
void goHome(BuildContext context) {
  planService.refresh(); // l'offre (gratuite ou Woof+) conditionne les compagnons proposés
  Navigator.pushAndRemoveUntil(
      context, MaterialPageRoute(builder: (_) => const ConceptScreen()), (_) => false);
}
