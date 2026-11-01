import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/screens/legal.dart';
import 'package:projet/theme.dart';
import 'test_utils.dart';

void main() {
  test('le petit Markdown est lu en titres, puces, remarques et paragraphes', () {
    final blocks = parseLegal('# Titre\n\nDate\n\n> Note\n\n## Partie\n- une puce\n  - une sous-puce\nTexte **gras**.');
    expect(blocks.map((b) => b.kind), [
      LegalKind.title,
      LegalKind.paragraph,
      LegalKind.quote,
      LegalKind.heading,
      LegalKind.bullet,
      LegalKind.bullet,
      LegalKind.paragraph,
    ]);
    expect(blocks[5].text, '– une sous-puce');
  });

  for (final doc in LegalDoc.values) {
    testWidgets('« ${doc.title} » se charge et s’affiche', (t) async {
      setPhone(t);
      await loadFonts();
      await t.pumpWidget(MaterialApp(theme: buildTheme(), home: LegalScreen(doc: doc)));
      await t.pump(const Duration(milliseconds: 600));
      expect(find.text('Ce texte n’a pas pu être chargé.'), findsNothing);
      // Le titre de la barre du haut, et le grand titre du texte.
      expect(find.text(doc.title.replaceAll('’', "'")), findsWidgets);
    });
  }

  test('les textes contiennent les rubriques essentielles', () {
    String headings(String md) => parseLegal(md).where((b) => b.kind == LegalKind.heading).map((b) => b.text).join('|');

    final privacy = headings(File(LegalDoc.privacy.asset).readAsStringSync());
    for (final needed in ['Qui est responsable', 'données que nous collectons', 'Vos droits', 'Contact']) {
      expect(privacy, contains(needed));
    }
    final terms = headings(File(LegalDoc.terms.asset).readAsStringSync());
    for (final needed in ['Votre compte', 'Votre sécurité', "Rencontres avec d'autres utilisateurs", 'Droit applicable']) {
      expect(terms, contains(needed));
    }
  });
}
