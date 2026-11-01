import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:projet/services/directions_service.dart';
import 'package:projet/services/location_service.dart';

void main() {
  test('décode un tracé encodé (exemple officiel Google)', () {
    final pts = decodePolyline('_p~iF~ps|U_ulLnnqC_mqNvxq`@');
    expect(pts, hasLength(3));
    expect(pts.first.lat, closeTo(38.5, 1e-6));
    expect(pts.first.lng, closeTo(-120.2, 1e-6));
    expect(pts.last.lat, closeTo(43.252, 1e-6));
    expect(pts.last.lng, closeTo(-126.453, 1e-6));
  });

  test('pointAt suit le tracé du début à la fin', () {
    const r = WalkRoute([(lat: 0.0, lng: 0.0), (lat: 0.0, lng: 1.0), (lat: 1.0, lng: 1.0)], 200000, 3600);
    expect(r.pointAt(0).lng, 0);
    expect(r.pointAt(1).lat, closeTo(1, 1e-9));
    expect(r.pointAt(0.5).lng, closeTo(1, 0.02)); // au milieu : près du coude
  });

  test('un lieu avec tracé utilise la durée et la distance de l’API', () {
    const p = Place('Parc', 'Paris', 1.0, PlaceKind.park, '');
    final withRoute = p.withRoute(const WalkRoute([(lat: 0.0, lng: 0.0)], 1234, 960));
    expect(withRoute.meters, 1234);
    expect(withRoute.minutes, 16);
  });

  test('la recherche convertit la réponse Places en lieux', () async {
    late http.Request seen;
    final client = MockClient((req) async {
      seen = req;
      return http.Response(
          jsonEncode({
            'places': [
              {
                'displayName': {'text': 'Jardin du Luxembourg'},
                'formattedAddress': 'Rue de Médicis, 75006 Paris, France',
                'location': {'latitude': 48.846, 'longitude': 2.337},
                'types': ['park', 'tourist_attraction'],
              }
            ],
            'routingSummaries': [
              {
                'legs': [
                  {'duration': '900s', 'distanceMeters': 1180}
                ]
              }
            ],
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });
    final res = await GoogleDirectionsService('KEY', client).search('jardin');
    expect(res, hasLength(1));
    expect(res.first.name, 'Jardin du Luxembourg');
    expect(res.first.kind, PlaceKind.park);
    expect(res.first.km, 1.2);
    expect(res.first.address, 'Rue de Médicis · 75006 Paris');
    expect(seen.headers['X-Goog-Api-Key'], 'KEY');
  });

  test('OpenStreetMap : Photon devient des lieux (dont un lieu quelconque), le routeur piéton un tracé', () async {
    late Uri seen;
    final client = MockClient((req) async {
      seen = req.url.host == 'photon.komoot.io' ? req.url : seen;
      final body = req.url.path == '/reverse'
          ? jsonEncode({
              'features': [
                {
                  'properties': {'city': 'Paris', 'district': '6e Arrondissement', 'locality': 'Odéon'}
                }
              ]
            })
          : req.url.host == 'photon.komoot.io'
          ? jsonEncode({
              'features': [
                // Hors de la localité de l'utilisateur, mais en tête des résultats : doit passer en dernier.
                {
                  'geometry': {'coordinates': [4.83, 45.76]},
                  'properties': {'name': 'Café Lointain', 'city': 'Lyon', 'osm_key': 'amenity', 'osm_value': 'cafe'},
                },
                {
                  'geometry': {'coordinates': [2.3347, 48.8485]},
                  'properties': {
                    'name': 'Musée du Luxembourg',
                    'housenumber': '19',
                    'street': 'Rue de Vaugirard',
                    'city': 'Paris',
                    'osm_key': 'tourism',
                    'osm_value': 'museum',
                  },
                },
                {
                  'geometry': {'coordinates': [2.34, 48.85]},
                  'properties': {'name': 'Banque Test', 'city': 'Paris', 'osm_key': 'amenity', 'osm_value': 'bank'},
                },
                // Doublon (même nom et même endroit) et résultat sans nom : ignorés.
                {
                  'geometry': {'coordinates': [2.34, 48.85]},
                  'properties': {'name': 'Banque Test', 'city': 'Paris', 'osm_key': 'building', 'osm_value': 'yes'},
                },
                {
                  'geometry': {'coordinates': [2.0, 48.0]},
                  'properties': {'osm_key': 'highway', 'osm_value': 'residential'},
                },
              ]
            })
          : jsonEncode({
              'routes': [
                {'distance': 1530.4, 'duration': 1100.0, 'geometry': '_p~iF~ps|U_ulLnnqC'}
              ]
            });
      return http.Response(body, 200, headers: {'content-type': 'application/json; charset=utf-8'});
    });
    final osm = OsmDirectionsService(client);
    expect(osm.searchWhileTyping, isTrue); // la liste se met à jour pendant la frappe
    final res = await osm.search('mus');
    expect(seen.queryParameters['q'], 'mus');
    // Seuls les lieux de la ville de l'utilisateur (Paris) sont gardés : le café de Lyon disparaît.
    expect(res.map((p) => p.name), ['Musée du Luxembourg', 'Banque Test']);
    expect(res.every((p) => p.local), isTrue);
    expect(seen.queryParameters['bbox'], isNotNull); // recherche limitée à la zone de l'utilisateur
    expect(userLocation.localityLabel, 'Odéon, Paris');
    expect(res.first.kind, PlaceKind.museum);
    expect(res.first.address, startsWith('19 Rue de Vaugirard'));
    expect(res[1].kind, PlaceKind.place);
    final route = await osm.route(res.first);
    expect(route!.meters, 1530);
    expect(route.points, hasLength(2));
  });

  test('sans localité connue, seuls les lieux à moins de 30 km sont gardés', () async {
    final client = MockClient((req) async {
      if (req.url.path == '/reverse') return http.Response('panne', 500); // géocodage inverse en échec
      return http.Response(
          jsonEncode({
            'features': [
              {
                'geometry': {'coordinates': [4.83, 45.76]}, // Lyon : à ~390 km
                'properties': {'name': 'Café Lointain', 'city': 'Lyon', 'osm_key': 'amenity', 'osm_value': 'cafe'},
              },
              {
                'geometry': {'coordinates': [2.34, 48.85]}, // Paris, tout près
                'properties': {'name': 'Café Proche', 'city': 'Paris', 'osm_key': 'amenity', 'osm_value': 'cafe'},
              },
            ]
          }),
          200,
          headers: {'content-type': 'application/json; charset=utf-8'});
    });
    final res = await OsmDirectionsService(client).search('café');
    expect(res.map((p) => p.name), ['Café Proche']);
  });

  test('une clé refusée donne un message lisible, sans détail technique', () async {
    final client = MockClient((_) async => http.Response('{"error":{"message":"API key not valid"}}', 403));
    expect(
      GoogleDirectionsService('BAD', client).search('x'),
      throwsA(isA<DirectionsFailure>().having((e) => e.message, 'message', isNot(contains('API key')))),
    );
  });

  group('GuardedDirectionsService', () {
    test('une même recherche n’appelle le réseau qu’une fois', () async {
      final inner = _CountingService();
      final g = GuardedDirectionsService(inner);
      await Future.wait([g.search('Jardin'), g.search(' jardin ')]); // simultanées, casse et espaces ignorés
      await g.search('jardin');
      expect(inner.searches, 1);
      await g.search('musée');
      expect(inner.searches, 2);
    });

    test('un échec n’est pas mémorisé : le nouvel essai refait l’appel', () async {
      final inner = _CountingService()..failNext = true;
      final g = GuardedDirectionsService(inner);
      await expectLater(g.search('x'), throwsA(isA<DirectionsFailure>()));
      expect((await g.search('x')).length, 1);
      expect(inner.searches, 2);
    });

    test('le plafond d’appels bloque les rafales, puis se libère avec le temps', () async {
      var now = DateTime(2026, 1, 1, 12);
      final inner = _CountingService();
      final g = GuardedDirectionsService(inner, maxCalls: 3, window: const Duration(minutes: 10), now: () => now);
      for (final q in ['a', 'b', 'c']) {
        await g.search(q);
      }
      await expectLater(g.search('d'), throwsA(isA<DirectionsFailure>()));
      expect(inner.searches, 3); // le 4e n'est jamais parti
      now = now.add(const Duration(minutes: 11));
      await g.search('d');
      expect(inner.searches, 4);
    });
  });
}

class _CountingService implements DirectionsService {
  int searches = 0;
  bool failNext = false;

  @override
  bool get searchWhileTyping => true;

  @override
  Future<List<Place>> search(String query) async {
    searches++;
    if (failNext) {
      failNext = false;
      throw const DirectionsFailure('en panne');
    }
    return [const Place('Lieu', 'Adresse', 1, PlaceKind.place, '')];
  }

  @override
  Future<WalkRoute?> route(Place place) async => null;
}
