import 'package:flutter/material.dart';
import '../state.dart';
import '../theme.dart';
import 'dog.dart';

/// Ovale vert pâle, ombre au sol, chien animé et bulle de dialogue.
class DogHero extends StatelessWidget {
  final Companion dog;
  final double height;
  final String bubble;
  final bool dot; // petit point jaune décoratif (écran de présentation)
  const DogHero({super.key, required this.dog, required this.height, this.bubble = 'On y va ?', this.dot = false});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: height,
        child: Stack(alignment: Alignment.center, clipBehavior: Clip.none, children: [
          Positioned(
            left: 14,
            right: 14,
            bottom: 6,
            top: height * 0.34,
            child: Container(
                decoration: const BoxDecoration(
                    color: C.tint, borderRadius: BorderRadius.all(Radius.elliptical(220, 150)))),
          ),
          Positioned(
              left: 80,
              right: 80,
              bottom: 8,
              child: Container(
                  height: 12,
                  decoration: const BoxDecoration(
                      color: Color(0x22174D39), borderRadius: BorderRadius.all(Radius.elliptical(120, 6))))),
          Positioned(
            bottom: 4,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 300),
              transitionBuilder: (child, a) =>
                  ScaleTransition(scale: a, child: FadeTransition(opacity: a, child: child)),
              child: Dog(dog, key: ValueKey(dog.name), size: height * 0.84, animated: true),
            ),
          ),
          Positioned(
            right: 30,
            top: height * 0.1,
            child: Transform.rotate(
              angle: 0.12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), boxShadow: softShadow),
                child: Text(bubble, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: C.ink)),
              ),
            ),
          ),
          if (dot)
            Positioned(
                right: 40,
                top: height * 0.36,
                child: Container(
                    width: 14, height: 14, decoration: const BoxDecoration(color: Color(0xFFF2C14E), shape: BoxShape.circle))),
          Positioned(
              left: 30,
              top: height * 0.5,
              child: Transform.rotate(
                  angle: 0.6,
                  child: Container(
                      width: 11, height: 11, decoration: BoxDecoration(color: C.lime, borderRadius: BorderRadius.circular(3))))),
        ]),
      );
}
