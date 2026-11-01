import 'dart:async';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../state.dart';
import 'plan_service.dart';

/// Identifiant de l'icône de chaque compagnon. Doit rester identique dans MainActivity.kt (liste `iconIds`),
/// dans AndroidManifest.xml (alias `.IconMilo`, `.IconReglisse`…) et dans tool/icon_gen_test.dart.
const launcherIconIds = {
  'Milo': 'milo',
  'Luna': 'luna',
  'Oscar': 'oscar',
  'Nougat': 'nougat',
  'Réglisse': 'reglisse',
  'Cannelle': 'cannelle',
};

/// L'icône voulue : pour un abonné Woof+, le chien qu'il a choisi ; sinon l'icône habituelle (`default`).
String launcherIconFor(Companion dog, {required bool plus}) =>
    plus ? (launcherIconIds[dog.name] ?? 'default') : 'default';

/// Change l'icône de l'application sur le téléphone (Android).
///
/// L'icône voulue est annoncée à Android dès que le chien ou l'offre change ; Android ne la change qu'au moment où
/// l'appli quitte l'écran, car changer l'icône pendant que l'appli est affichée peut la fermer sur certains téléphones.
/// L'icône peut mettre quelques secondes à se rafraîchir sur l'écran d'accueil.
class LauncherIcon {
  static const _channel = MethodChannel('woof/launcher_icon');
  static const _key = 'launcher_icon_v1';

  String? _applied;
  AppLifecycleListener? _life;

  /// À appeler au démarrage : relit la dernière icône appliquée et surveille le passage en arrière-plan.
  Future<void> init() async {
    try {
      _applied = (await SharedPreferences.getInstance()).getString(_key);
    } catch (_) {
      _applied = null;
    }
    if (_life == null) {
      // Le téléphone applique le changement quand l'appli quitte l'écran (voir MainActivity.kt) ; Dart lui
      // annonce l'icône voulue dès qu'elle change, et encore à chaque départ de l'écran par sécurité.
      _life = AppLifecycleListener(onHide: apply, onPause: apply, onInactive: apply);
      appState.addListener(apply);
      planService.addListener(apply);
    }
    apply();
  }

  /// Applique l'icône qui correspond au compagnon choisi et à l'offre, si elle a changé.
  Future<void> apply() async {
    if (!planService.loaded) return; // offre pas encore connue : on ne touche pas à l'icône
    final want = launcherIconFor(appState.dog, plus: planService.isPlus);
    if (want == _applied) return;
    try {
      await _channel.invokeMethod<void>('set', {'id': want});
      _applied = want;
      try {
        await (await SharedPreferences.getInstance()).setString(_key, want);
      } catch (_) {}
    } on MissingPluginException {
      // Pas Android (ou test) : rien à faire.
    } on PlatformException {
      // Le téléphone a refusé : l'ancienne icône reste, on réessaiera la prochaine fois.
    }
  }

  /// Oublie la dernière icône appliquée (tests).
  @visibleForTesting
  void reset() => _applied = null;
}

final LauncherIcon launcherIcon = LauncherIcon();
