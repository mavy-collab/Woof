import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

class C {
  static const navy = Color(0xFF12223D);
  static const orange = Color(0xFFF28C28);
  static const orangeDark = Color(0xFFC9700F);
  static const peach = Color(0xFFFFF0E1);
  static const blue = Color(0xFF2F6FED);
  static const blueSoft = Color(0xFFE6EEFD);
  static const grey = Color(0xFF6B7487);
  static const border = Color(0xFFCBD3E1);
  static const bg = Color(0xFFF2F4F8);
  static const red = Color(0xFFB42318);
}

const bodyFont = 'DMSans';
const displayFont = 'Baloo2';

ThemeData buildTheme() => ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: C.navy, primary: C.navy),
      scaffoldBackgroundColor: Colors.white,
      fontFamily: bodyFont,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
      }),
      navigationBarTheme: NavigationBarThemeData(
        height: 76,
        labelTextStyle: WidgetStateProperty.resolveWith((s) => TextStyle(
            fontFamily: bodyFont,
            fontSize: 14,
            fontWeight: s.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w400,
            color: s.contains(WidgetState.selected) ? C.navy : C.grey)),
        iconTheme: WidgetStateProperty.resolveWith((s) => IconThemeData(
            size: 28, color: s.contains(WidgetState.selected) ? C.navy : C.grey)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        hintStyle: const TextStyle(color: Color(0xFF9AA2B3)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 22, vertical: 22),
        enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(22),
            borderSide: const BorderSide(color: C.border, width: 2)),
        focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(22),
            borderSide: const BorderSide(color: C.blue, width: 2)),
      ),
    );

/// Titres arrondis (Baloo 2, variable : l'axe de graisse est fixé explicitement).
const titleStyle = TextStyle(
    fontFamily: displayFont,
    fontSize: 34,
    fontWeight: FontWeight.w800,
    fontVariations: [FontVariation('wght', 800)],
    color: C.navy,
    height: 1.1);
const bodyGrey = TextStyle(fontSize: 17, color: C.grey, height: 1.45);

/// Ombres douces utilisées par les cartes, la recherche et les boutons.
const softShadow = [
  BoxShadow(color: Color(0x1412223D), blurRadius: 24, offset: Offset(0, 10)),
  BoxShadow(color: Color(0x0A12223D), blurRadius: 4, offset: Offset(0, 1)),
];

BoxDecoration card({Color color = Colors.white, double radius = 24}) => BoxDecoration(
    color: color, borderRadius: BorderRadius.circular(radius), boxShadow: softShadow);
