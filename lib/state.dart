import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;

/// Un compagnon : nom, trait de caractère et couleurs du pelage. [premium] : réservé aux abonnés Woof+.
class Companion {
  final String name, trait;
  final Color fur, cream, dark;
  final bool premium;
  const Companion(this.name, this.trait, this.fur, this.cream, this.dark, {this.premium = false});
}

/// Les compagnons gratuits viennent d'abord (leurs positions 0, 1, 2 sont aussi leurs numéros dans la base).
const companions = [
  Companion('Milo', 'Le curieux', Color(0xFFDCA15C), Color(0xFFF7E9CE), Color(0xFFB9763A)),
  Companion('Luna', 'La rêveuse', Color(0xFFA7B0B3), Color(0xFFF0F2F0), Color(0xFF7C878B)),
  Companion('Oscar', 'Le joyeux', Color(0xFF8A6048), Color(0xFFEBD8BD), Color(0xFF5E3F2E)),
  // Woof+ : trois compagnons de plus. Les noms doivent rester identiques dans supabase/woof_plus.sql.
  Companion('Nougat', 'Le gourmand', Color(0xFFF1E6D3), Color(0xFFFFFBF2), Color(0xFFD9C3A5), premium: true),
  Companion('Réglisse', 'Le mystérieux', Color(0xFF3B3A3F), Color(0xFFE9D3B0), Color(0xFF222226), premium: true),
  Companion('Cannelle', 'La câline', Color(0xFFB4532A), Color(0xFFF5E1C8), Color(0xFF7C3518), premium: true),
  // Woof+ : 44 autres compagnons (50 au total). Même règle : noms identiques dans supabase/chiens.sql.
  Companion('Biscotte', 'La gourmande', Color(0xFFF2C98A), Color(0xFFFFF3DC), Color(0xFFC99A52), premium: true),
  Companion('Pistache', 'Le farceur', Color(0xFFC9B88A), Color(0xFFF4EEDB), Color(0xFF9C8A5A), premium: true),
  Companion('Praline', 'La douce', Color(0xFFC8875A), Color(0xFFF6E4D0), Color(0xFF9A5C36), premium: true),
  Companion('Caramel', 'Le tendre', Color(0xFFD69A4E), Color(0xFFF8E7C8), Color(0xFFA8691F), premium: true),
  Companion('Truffe', 'Le discret', Color(0xFF4A3A33), Color(0xFFE8D6BE), Color(0xFF2B211D), premium: true),
  Companion('Ébène', 'Le fier', Color(0xFF2B2B30), Color(0xFFD9CBB4), Color(0xFF151518), premium: true),
  Companion('Charbon', 'Le rapide', Color(0xFF45474C), Color(0xFFE6E2DA), Color(0xFF232427), premium: true),
  Companion('Nuage', 'Le rêveur', Color(0xFFE9ECEE), Color(0xFFFFFFFF), Color(0xFFBCC3C8), premium: true),
  Companion('Neige', 'La sage', Color(0xFFF7F7F5), Color(0xFFFFFFFF), Color(0xFFD5D5D0), premium: true),
  Companion('Flocon', 'Le joueur', Color(0xFFEFF3F5), Color(0xFFFFFFFF), Color(0xFFC2CDD3), premium: true),
  Companion('Cacao', 'Le calme', Color(0xFF6B4A38), Color(0xFFEAD7BE), Color(0xFF46301F), premium: true),
  Companion('Noisette', 'La vive', Color(0xFFA2764F), Color(0xFFF1DFC4), Color(0xFF76502F), premium: true),
  Companion('Châtaigne', 'Le robuste', Color(0xFF7B4B32), Color(0xFFE8D2B4), Color(0xFF52301E), premium: true),
  Companion('Moka', 'La rusée', Color(0xFF8C6A55), Color(0xFFEFE0CC), Color(0xFF5F4231), premium: true),
  Companion('Café', 'Le matinal', Color(0xFF5F4636), Color(0xFFE6D2B8), Color(0xFF3A2A20), premium: true),
  Companion('Miel', 'La joyeuse', Color(0xFFE3AE55), Color(0xFFFBEBC6), Color(0xFFB97E24), premium: true),
  Companion('Safran', 'Le brave', Color(0xFFE39A2D), Color(0xFFFAE3B8), Color(0xFFB26B0C), premium: true),
  Companion('Paprika', 'Le fougueux', Color(0xFFC9622E), Color(0xFFF5DDC2), Color(0xFF954010), premium: true),
  Companion('Gingembre', 'Le malin', Color(0xFFD0813A), Color(0xFFF7E2C4), Color(0xFF9B5518), premium: true),
  Companion('Ambre', 'La lumineuse', Color(0xFFD9983F), Color(0xFFF8E6C4), Color(0xFFA56A1B), premium: true),
  Companion('Sésame', 'Le timide', Color(0xFFD8C29A), Color(0xFFF8F0DF), Color(0xFFA8905F), premium: true),
  Companion('Cookie', 'Le coquin', Color(0xFFB88A5E), Color(0xFFF3E3CB), Color(0xFF876036), premium: true),
  Companion('Brioche', 'La moelleuse', Color(0xFFE7BE82), Color(0xFFFBEFD4), Color(0xFFBC9150), premium: true),
  Companion('Poivre', 'Le grincheux', Color(0xFF6F7378), Color(0xFFE3E1DC), Color(0xFF454A4E), premium: true),
  Companion('Cendre', 'La paisible', Color(0xFF9A9EA2), Color(0xFFECECE9), Color(0xFF6C7074), premium: true),
  Companion('Orage', 'Le tonnerre', Color(0xFF5C6670), Color(0xFFDCE0E3), Color(0xFF363E46), premium: true),
  Companion('Brume', 'La discrète', Color(0xFFB7C0C4), Color(0xFFF1F3F3), Color(0xFF8A969C), premium: true),
  Companion('Étoile', 'La rêveuse', Color(0xFF8E8A99), Color(0xFFEDEAF1), Color(0xFF625E70), premium: true),
  Companion('Olive', 'Le zen', Color(0xFF8A8460), Color(0xFFEEE9D2), Color(0xFF5F5A3A), premium: true),
  Companion('Fauve', 'Le sauvage', Color(0xFFC0803C), Color(0xFFF4DFBD), Color(0xFF8A5214), premium: true),
  Companion('Cuivre', 'La flamboyante', Color(0xFFB8683A), Color(0xFFF4DAC0), Color(0xFF82401B), premium: true),
  Companion('Rubis', 'La passionnée', Color(0xFF9C3E2F), Color(0xFFF2D9C6), Color(0xFF6A2018), premium: true),
  Companion('Sable', 'Le voyageur', Color(0xFFDDC08E), Color(0xFFF8EEDA), Color(0xFFB09357), premium: true),
  Companion('Dune', 'La nomade', Color(0xFFD2AE76), Color(0xFFF6E8CF), Color(0xFFA27F46), premium: true),
  Companion('Marron', 'Le fidèle', Color(0xFF7A5238), Color(0xFFECD9C0), Color(0xFF51351F), premium: true),
  Companion('Taupe', 'Le sérieux', Color(0xFF8B7B72), Color(0xFFEBE3DC), Color(0xFF5E5049), premium: true),
  Companion('Perle', 'La précieuse', Color(0xFFE2DFDA), Color(0xFFFFFDF8), Color(0xFFB7B2AA), premium: true),
  Companion('Ivoire', 'Le noble', Color(0xFFEFE4CF), Color(0xFFFFFAEE), Color(0xFFCBB88F), premium: true),
  Companion('Coco', 'La tropicale', Color(0xFFCDB79A), Color(0xFFF7EFE0), Color(0xFF9C8662), premium: true),
  Companion('Muscade', 'Le chaleureux', Color(0xFFB58A5A), Color(0xFFF3E2C8), Color(0xFF85602F), premium: true),
  Companion('Cardamome', 'Le pétillant', Color(0xFFA89468), Color(0xFFEFE6CE), Color(0xFF7A6840), premium: true),
  Companion('Chocolat', 'Le gourmet', Color(0xFF5A3A2B), Color(0xFFE8D4BA), Color(0xFF361F15), premium: true),
  Companion('Ardoise', 'Le studieux', Color(0xFF5B6670), Color(0xFFDDE2E6), Color(0xFF38414A), premium: true),
  Companion('Rousseur', 'Le tacheté', Color(0xFFC4733A), Color(0xFFF6E0C6), Color(0xFF8F4818), premium: true),
];

/// Les compagnons offerts à tous.
final freeCompanions = companions.where((c) => !c.premium).toList();

/// Profil enregistré dans la base de données (table `profiles`).
class Profile {
  final String firstName, companion;
  final bool avatarIsInitial, cameraEnabled;
  const Profile({
    required this.firstName,
    required this.companion,
    required this.avatarIsInitial,
    required this.cameraEnabled,
  });
}

/// État de l'application (ce que l'utilisateur voit et a choisi).
class AppState extends ChangeNotifier {
  int _selected = 0;
  String userName = '';
  String email = '';
  bool cameraEnabled = false; // autorisation caméra (facultative)
  bool avatarIsInitial = true; // avatar = initiale ou tête du chien

  Companion get dog => companions[_selected];
  int get selected => _selected;

  void select(int i) {
    if (i == _selected) return;
    _selected = i;
    notifyListeners();
  }

  /// Appelé quand l'utilisateur choisit un compagnon lui-même (pas quand le profil est relu) : sert à l'enregistrer.
  void Function(Companion dog)? onChosen;

  /// Choix du compagnon par l'utilisateur : le change, puis le fait enregistrer.
  void choose(int i) {
    if (i == _selected) return;
    select(i);
    onChosen?.call(dog);
  }

  void update(void Function() change) {
    change();
    notifyListeners();
  }

  Profile toProfile() => Profile(
        firstName: userName,
        companion: dog.name,
        avatarIsInitial: avatarIsInitial,
        cameraEnabled: cameraEnabled,
      );

  void applyProfile(Profile p) {
    final i = companions.indexWhere((c) => c.name == p.companion);
    update(() {
      userName = p.firstName;
      avatarIsInitial = p.avatarIsInitial;
      cameraEnabled = p.cameraEnabled;
      if (i >= 0) _selected = i;
    });
  }

  /// Retour à zéro (déconnexion).
  void reset() => update(() {
        _selected = 0;
        userName = '';
        email = '';
        cameraEnabled = false;
        avatarIsInitial = true;
      });
}

final appState = AppState();
