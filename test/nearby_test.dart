import 'package:flutter_test/flutter_test.dart';
import 'package:projet/services/backend.dart';
import 'package:projet/services/demo_backend.dart';
import 'package:projet/services/location_service.dart';
import 'package:projet/services/nearby_service.dart';
import 'package:projet/state.dart';

/// Serveur factice : renvoie les chiens qu'on lui donne, et compte les appels.
class _Server extends DemoBackend {
  List<NearbyDog> near = const [];
  bool fail = false;
  int pings = 0, stops = 0;
  double? lastLat;
  String? lastDog;
  int? lastRadius;
  List<NearbyDog> bonesWaiting = const [];
  bool boneAccepted = true;
  final bonesSent = <String>[];
  final notesSent = <String>[];

  @override
  Future<List<NearbyDog>> pingNearby(
      {required double lat, required double lng, required String dog, required String companion, int radius = 50}) async {
    pings++;
    lastRadius = radius;
    lastLat = lat;
    lastDog = dog;
    if (fail) throw const BackendFailure('hors ligne');
    return near;
  }

  @override
  Future<bool> sendBone(String ref, {String note = ''}) async {
    bonesSent.add(ref);
    notesSent.add(note);
    if (fail) throw const BackendFailure('hors ligne');
    return boneAccepted;
  }

  @override
  Future<List<NearbyDog>> takeBones() async {
    final b = bonesWaiting;
    bonesWaiting = const [];
    return b;
  }

  @override
  Future<void> stopPresence() async => stops++;
}

void main() {
  late _Server server;
  late Backend previous;
  late DateTime clock;
  final heard = <NearbyDog>[];

  setUp(() async {
    previous = backend;
    backend = server = _Server();
    await server.signIn(email: 'a@b.fr', password: 'x');
    userLocation.real = true;
    userLocation.point = (lat: 14.69, lng: -17.44);
    clock = DateTime(2026, 1, 1, 12);
    nearby.now = () => clock;
    nearby.reset();
    userLocation.accuracy = null;
    nearby.enabled = true; // sans passer par setEnabled : pas de minuteur ni de réglage enregistré
    heard.clear();
  });
  tearDown(() {
    backend = previous;
    nearby.enabled = false;
  });

  Future<void> listenWhile(Future<void> Function() run) async {
    final sub = nearby.meetings.listen(heard.add);
    await run();
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
  }

  test('rien n’est envoyé tant que le mode rencontre est coupé', () async {
    nearby.enabled = false;
    server.near = const [NearbyDog('r1', 'Ani', 'Luna')];
    await listenWhile(nearby.tick);
    expect(server.pings, 0);
    expect(heard, isEmpty);
  });

  test('rien n’est envoyé sans compte connecté, ni sans position réelle', () async {
    await server.signOut();
    await nearby.tick();
    expect(server.pings, 0);
    await server.signIn(email: 'a@b.fr', password: 'x');
    userLocation.real = false;
    await nearby.tick();
    expect(server.pings, 0);
  });

  test('un GPS trop imprécis n’annonce pas la position (rayon de 50 m oblige)', () async {
    userLocation.accuracy = 120; // ±120 m : inutilisable
    await nearby.tick();
    expect(server.pings, 0);
    userLocation.accuracy = 8;
    await nearby.tick();
    expect(server.pings, 1);
  });

  test('un chien croisé déclenche une notification, avec ma position et mon chien envoyés au serveur', () async {
    server.near = const [NearbyDog('r1', 'Ani', 'Luna')];
    await listenWhile(nearby.tick);
    expect(heard.map((d) => d.name), ['Ani']);
    expect(server.lastLat, 14.69);
    expect(server.lastDog, 'Milo'); // le compagnon choisi par défaut
  });

  test('le même chien ne prévient qu’une fois par demi-heure', () async {
    server.near = const [NearbyDog('r1', 'Ani', 'Luna')];
    await listenWhile(() async {
      await nearby.tick();
      clock = clock.add(const Duration(minutes: 5));
      await nearby.tick(); // toujours là, mais déjà annoncé
      expect(heard, hasLength(1));
      clock = clock.add(const Duration(minutes: 31));
      await nearby.tick(); // trop longtemps après : on prévient de nouveau
    });
    expect(heard, hasLength(2));
  });

  test('deux chiens différents préviennent chacun', () async {
    server.near = const [NearbyDog('r1', 'Ani', 'Luna'), NearbyDog('r2', 'Oscar', 'Oscar')];
    await listenWhile(nearby.tick);
    expect(heard.map((d) => d.ref), ['r1', 'r2']);
  });

  test('une panne du serveur ne casse rien : on réessaie au prochain battement', () async {
    server.fail = true;
    await nearby.tick(); // ne doit pas lever d'erreur
    server.fail = false;
    server.near = const [NearbyDog('r1', 'Ani', 'Luna')];
    await listenWhile(nearby.tick);
    expect(heard, hasLength(1));
  });

  test('les phrases rigolotes contiennent les deux noms et aucun trou', () {
    for (var i = 0; i < meetingLines.length; i++) {
      final text = meetingMessage(mine: 'Choupi', other: 'Ani', pick: i);
      expect(text, contains('Ani'));
      expect(text.contains('{'), isFalse, reason: text);
    }
    // La phrase 0 nomme les deux chiens ; les autres au moins l'autre.
    expect(meetingMessage(mine: 'Choupi', other: 'Ani', pick: 0), contains('Choupi'));
  });

  group('os', () {
    test('on envoie un os au chien croisé, avec son identifiant jetable', () async {
      expect(await nearby.sendBone(const NearbyDog('r1', 'Ani', 'Luna')), isTrue);
      expect(server.bonesSent, ['r1']);
    });

    test('chien parti ou os déjà envoyé : refusé, sans plantage', () async {
      server.boneAccepted = false;
      expect(await nearby.sendBone(const NearbyDog('r1', 'Ani', 'Luna')), isFalse);
    });

    test('sans réseau : l’envoi échoue proprement', () async {
      server.fail = true;
      expect(await nearby.sendBone(const NearbyDog('r1', 'Ani', 'Luna')), isFalse);
    });

    test('les os reçus sont annoncés une seule fois', () async {
      final got = <NearbyDog>[];
      final sub = nearby.bones.listen(got.add);
      server.bonesWaiting = const [NearbyDog('', 'Zed', 'Oscar')];
      await nearby.tick();
      await nearby.tick(); // la liste a été vidée par le serveur
      await Future<void>.delayed(Duration.zero);
      await sub.cancel();
      expect(got.map((d) => d.name), ['Zed']);
    });
  });

  group('ce que dit l’écran', () {
    test('une vérification réussie sans personne : « aucun chien » et pas de problème', () async {
      nearby.setEnabled(false);
      nearby.enabled = true;
      await nearby.tick();
      expect(nearby.problem, isNull);
      expect(nearby.lastCheck, isNotNull);
      expect(nearby.lastFound, 0);
    });

    test('un chien trouvé est compté', () async {
      server.near = const [NearbyDog('r1', 'Ani', 'Luna')];
      await nearby.tick();
      expect(nearby.lastFound, 1);
    });

    test('un échec du serveur est dit, au lieu d’être avalé en silence', () async {
      server.fail = true;
      await nearby.tick();
      expect(nearby.problem, 'hors ligne');
    });

    test('sans position réelle ou position floue : le problème est expliqué', () async {
      userLocation.real = false;
      await nearby.tick();
      expect(nearby.problem, contains('Position introuvable'));
      userLocation.real = true;
      userLocation.accuracy = 120;
      await nearby.tick();
      expect(nearby.problem, contains('imprécise'));
    });
  });

  group('nom montré aux autres', () {
    tearDown(appState.reset);

    test('c’est le prénom de l’utilisateur, pas le nom de son chien', () async {
      appState.update(() => appState.userName = 'Awa');
      await nearby.tick();
      expect(server.lastDog, 'Awa');
      expect(nearby.messageFor(const NearbyDog('r', 'Ani', 'Luna')), contains('Awa'));
    });

    test('sans prénom, à défaut, le nom du chien ; et jamais plus de 30 caractères', () {
      expect(nearby.myName, appState.dog.name);
      appState.update(() => appState.userName = 'A' * 50);
      expect(nearby.myName.length, 30);
    });
  });
}
