import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

/// Palette « Woof » relevée sur le modèle.
class C {
  static const cream = Color(0xFFFAF8F0); // fond des écrans
  static const green = Color(0xFF246B4E); // boutons, accents
  static const deep = Color(0xFF174D39); // panneaux sombres
  static const ink = Color(0xFF1F372F); // texte principal
  static const tint = Color(0xFFEAF0DF); // fonds vert clair
  static const amber = Color(0xFFFFF2CE); // avertissements
  static const amberInk = Color(0xFF5B4A1E);
  static const ocre = Color(0xFFF0E3C6); // conseil de l'IA
  static const lime = Color(0xFFD6EE8D); // flèche de guidage
  static const grey = Color(0xFF6E7B74); // texte secondaire
  static const line = Color(0xFFE4E6DA); // filets
  static const mapBg = Color(0xFFEBEDE3);
  static const mapBlock = Color(0xFFE2E4D8);
  static const park = Color(0xFFD3E1BC);
  static const pond = Color(0xFFC5DCDD);
  static const red = Color(0xFFB42318);
  static const plus = Color(0xFFD62F2F); // logo « Woof+ » sur fond clair
  static const plusOnDark = Color(0xFFFF6B5E); // logo « Woof+ » sur fond sombre
}

const bodyFont = 'DMSans';

ThemeData buildTheme() => ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: C.green, primary: C.green, surface: C.cream),
      scaffoldBackgroundColor: C.cream,
      fontFamily: bodyFont,
      splashFactory: NoSplash.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      }),
    );

/// Grands titres (DM Sans extra-gras, serré).
const titleStyle = TextStyle(
    fontSize: 36,
    fontWeight: FontWeight.w800,
    fontVariations: [FontVariation('wght', 800)],
    letterSpacing: -0.8,
    height: 1.08,
    color: C.ink);

const bodyStyle = TextStyle(fontSize: 17, color: C.ink, height: 1.4);
const mutedStyle = TextStyle(fontSize: 15, color: C.grey, height: 1.35);

/// Ombre douce des cartes blanches.
const softShadow = [
  BoxShadow(color: Color(0x14174D39), blurRadius: 22, offset: Offset(0, 8)),
  BoxShadow(color: Color(0x0A174D39), blurRadius: 3, offset: Offset(0, 1)),
];
