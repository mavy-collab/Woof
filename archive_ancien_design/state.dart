import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;

class DogBreed {
  final String name, trait;
  final int color, dark;
  const DogBreed(this.name, this.trait, this.color, this.dark);
}

const breeds = [
  DogBreed('Rocky', 'Joueur', 0xFFF28C28, 0xFFC9700F),
  DogBreed('Nuage', 'Doux', 0xFFE8E4DA, 0xFFB5A998),
  DogBreed('Réglisse', 'Rapide', 0xFF3F424D, 0xFF22242B),
  DogBreed('Caramel', 'Patient', 0xFFB87A45, 0xFF7E4D26),
];

enum WalkSpeed { calme, normale, rapide }

class AppState extends ChangeNotifier {
  String userName = 'Mavhy';
  int breedIndex = 0;
  String dogName = 'Rocky';
  WalkSpeed speed = WalkSpeed.normale;
  bool camera = true, location = true, voice = false;

  DogBreed get breed => breeds[breedIndex];

  void pickBreed(int i) {
    breedIndex = i;
    dogName = breeds[i].name;
    notifyListeners();
  }

  void update(void Function() f) {
    f();
    notifyListeners();
  }
}

final appState = AppState();

extension DogBreedColors on DogBreed {
  Color get colorValue => Color(color);
  Color get darkValue => Color(dark);
}
