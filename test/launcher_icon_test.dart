import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:projet/services/launcher_icon.dart';
import 'package:projet/services/plan_service.dart';
import 'package:projet/state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('woof/launcher_icon');
  final calls = <String>[];
  Object? failWith;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    calls.clear();
    failWith = null;
    launcherIcon.reset();
    planService.setForTest();
    appState.select(0);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      if (failWith != null) throw failWith!;
      calls.add(call.arguments['id'] as String);
      return null;
    });
  });
  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
    planService.setForTest();
    appState.select(0);
  });

  int indexOf(String name) => companions.indexWhere((c) => c.name == name);

  group('quelle icône ?', () {
    test('offre gratuite : toujours l’icône habituelle, quel que soit le chien', () {
      for (final c in companions) {
        expect(launcherIconFor(c, plus: false), 'default');
      }
    });

    test('Woof+ : le chien choisi', () {
      expect(launcherIconFor(companions[indexOf('Milo')], plus: true), 'milo');
      expect(launcherIconFor(companions[indexOf('Réglisse')], plus: true), 'reglisse'); // sans accent dans l'identifiant
      expect(launcherIconFor(companions[indexOf('Cannelle')], plus: true), 'cannelle');
    });

    test('chaque icône de chien appartient à un compagnon ; les autres gardent l’icône habituelle', () {
      for (final c in companions) {
        // Les chiens sans icône propre gardent l'icône habituelle.
        expect(launcherIconFor(c, plus: true), launcherIconIds[c.name] ?? 'default', reason: c.name);
      }
    });
  });

  group('application de l’icône', () {
    testWidgets('Woof+ : l’icône prend le chien choisi, puis revient à la normale si l’abonnement s’arrête', (t) async {
      planService.setForTest(plus: true);
      appState.select(indexOf('Réglisse'));
      await launcherIcon.apply();
      expect(calls, ['reglisse']);

      appState.select(indexOf('Nougat'));
      await launcherIcon.apply();
      expect(calls, ['reglisse', 'nougat']);

      planService.setForTest(); // abonnement terminé
      await launcherIcon.apply();
      expect(calls.last, 'default');
    });

    test('le choix du compagnon par l’utilisateur est signalé pour être enregistré, pas celui du profil relu', () {
      final saved = <String>[];
      appState.onChosen = (d) => saved.add(d.name);
      appState.choose(indexOf('Luna'));
      appState.choose(indexOf('Luna')); // même choix : rien
      appState.applyProfile(Profile(firstName: 'A', companion: 'Oscar', avatarIsInitial: true, cameraEnabled: false));
      appState.onChosen = null;
      expect(saved, ['Luna']);
      expect(appState.dog.name, 'Oscar');
    });

    testWidgets('rien n’est envoyé au téléphone quand l’icône n’a pas changé', (t) async {
      await launcherIcon.apply();
      await launcherIcon.apply();
      await launcherIcon.apply();
      expect(calls, ['default']);
    });

    testWidgets('si le téléphone refuse, l’appli ne plante pas et réessaiera', (t) async {
      planService.setForTest(plus: true);
      failWith = PlatformException(code: 'denied');
      await launcherIcon.apply(); // ne doit pas lever d'erreur
      failWith = null;
      await launcherIcon.apply();
      expect(calls, ['milo']); // la 2e tentative a réussi : la 1re n'avait donc rien mémorisé
    });
  });

  group('cohérence entre le code, le manifeste et les images', () {
    const res = 'android/app/src/main/res';
    final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
    final kotlin = File('android/app/src/main/kotlin/com/example/projet/MainActivity.kt').readAsStringSync();

    test('chaque icône a son alias, ses images et sa place dans le code Android', () {
      for (final id in ['default', ...launcherIconIds.values]) {
        final alias = 'Icon${id[0].toUpperCase()}${id.substring(1)}';
        expect(manifest, contains('android:name=".$alias"'), reason: 'alias $alias');
        expect(kotlin, contains('"$id"'), reason: 'identifiant $id dans MainActivity.kt');
      }
      for (final id in launcherIconIds.values) {
        for (final path in [
          '$res/mipmap-xxxhdpi/ic_dog_$id.png',
          '$res/mipmap-anydpi-v26/ic_dog_$id.xml',
          '$res/drawable-nodpi/ic_dog_${id}_foreground.png',
        ]) {
          expect(File(path).existsSync(), isTrue, reason: path);
        }
      }
    });

    test('un seul alias est activé au départ : l’icône habituelle', () {
      final aliases = RegExp(r'<activity-alias[\s\S]*?</activity-alias>').allMatches(manifest).map((m) => m.group(0)!);
      final enabled = aliases.where((a) => a.contains('android:enabled="true"')).toList();
      expect(enabled, hasLength(1));
      expect(enabled.single, contains('.IconDefault'));
    });

    test('les icônes de chiens s’appellent « Woof+ » (sans contour rouge) ; l’icône normale reste « Woof »', () {
      final aliases = {
        for (final m in RegExp(r'<activity-alias[\s\S]*?</activity-alias>').allMatches(manifest))
          RegExp(r'android:name="\.(Icon\w+)"').firstMatch(m.group(0)!)!.group(1)!: m.group(0)!,
      };
      expect(aliases['IconDefault'], contains('android:label="Woof"'));
      for (final id in launcherIconIds.values) {
        final name = 'Icon${id[0].toUpperCase()}${id.substring(1)}';
        expect(aliases[name], contains('android:label="Woof+"'), reason: name);
        // Même fond que l'icône normale : pas de contour rouge.
        expect(File('$res/mipmap-anydpi-v26/ic_dog_$id.xml').readAsStringSync(), contains('ic_launcher_background'));
      }
    });

    test('l’activité principale n’est plus un point d’entrée « icône » (les alias s’en chargent)', () {
      final main = RegExp(r'<activity\b[\s\S]*?</activity>').firstMatch(manifest)!.group(0)!;
      expect(main.contains('android.intent.category.LAUNCHER'), isFalse);
    });
  });
}
