import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme.dart';
import '../widgets/common.dart';

/// Les textes juridiques de l'appli. Ils vivent dans assets/legal/*.md : la même source sert à l'écran
/// ci-dessous et à la page publique que Google Play exige pour la politique de confidentialité.
enum LegalDoc {
  terms('Conditions d’utilisation', 'assets/legal/conditions-utilisation.md'),
  privacy('Politique de confidentialité', 'assets/legal/politique-confidentialite.md');

  final String title, asset;
  const LegalDoc(this.title, this.asset);
}

void openLegal(BuildContext context, LegalDoc doc) => go(context, LegalScreen(doc: doc));

enum LegalKind { title, heading, bullet, quote, paragraph }

class LegalBlock {
  final LegalKind kind;
  final String text;
  const LegalBlock(this.kind, this.text);
}

/// Lit le petit Markdown des textes : `#` titre, `##` sous-titre, `-` puce, `>` remarque, le reste en paragraphes.
List<LegalBlock> parseLegal(String markdown) {
  final out = <LegalBlock>[];
  for (final raw in markdown.split('\n')) {
    final line = raw.trimRight();
    if (line.trim().isEmpty) continue;
    if (line.startsWith('## ')) {
      out.add(LegalBlock(LegalKind.heading, line.substring(3)));
    } else if (line.startsWith('# ')) {
      out.add(LegalBlock(LegalKind.title, line.substring(2)));
    } else if (line.startsWith('- ')) {
      out.add(LegalBlock(LegalKind.bullet, line.substring(2)));
    } else if (line.startsWith('  - ')) {
      out.add(LegalBlock(LegalKind.bullet, '– ${line.substring(4)}')); // sous-puce
    } else if (line.startsWith('> ')) {
      out.add(LegalBlock(LegalKind.quote, line.substring(2)));
    } else {
      out.add(LegalBlock(LegalKind.paragraph, line));
    }
  }
  return out;
}

/// Mots entre `**…**` en gras.
TextSpan _inline(String text, TextStyle base) {
  final parts = text.split('**');
  return TextSpan(style: base, children: [
    for (var i = 0; i < parts.length; i++)
      TextSpan(text: parts[i], style: i.isOdd ? const TextStyle(fontWeight: FontWeight.w800) : null),
  ]);
}

/// Affiche un texte juridique.
class LegalScreen extends StatelessWidget {
  final LegalDoc doc;
  const LegalScreen({super.key, required this.doc});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Column(children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: TopBar('Informations légales')),
            Expanded(
              child: FutureBuilder<String>(
                future: rootBundle.loadString(doc.asset),
                builder: (context, snap) {
                  if (snap.hasError) {
                    return const Center(child: Text('Ce texte n’a pas pu être chargé.', style: mutedStyle));
                  }
                  if (!snap.hasData) return const Center(child: CircularProgressIndicator(color: C.green));
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
                    children: [for (final b in parseLegal(snap.data!)) _block(b)],
                  );
                },
              ),
            ),
          ]),
        ),
      );

  Widget _block(LegalBlock b) => switch (b.kind) {
        LegalKind.title => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(b.text, style: titleStyle.copyWith(fontSize: 28)),
          ),
        LegalKind.heading => Padding(
            padding: const EdgeInsets.only(top: 22, bottom: 8),
            child: Text(b.text,
                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: C.green, height: 1.25)),
          ),
        LegalKind.bullet => Padding(
            padding: const EdgeInsets.only(left: 6, bottom: 6),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const Padding(
                padding: EdgeInsets.only(top: 8, right: 10),
                child: Icon(Icons.circle, size: 6, color: C.green),
              ),
              Expanded(child: Text.rich(_inline(b.text, bodyStyle.copyWith(fontSize: 15.5)))),
            ]),
          ),
        LegalKind.quote => Container(
            margin: const EdgeInsets.symmetric(vertical: 8),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: C.amber, borderRadius: BorderRadius.circular(14)),
            child: Text(b.text, style: const TextStyle(fontSize: 14, color: C.amberInk, height: 1.4)),
          ),
        LegalKind.paragraph => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text.rich(_inline(b.text, bodyStyle.copyWith(fontSize: 15.5))),
          ),
      };
}
