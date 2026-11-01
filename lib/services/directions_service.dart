import 'dart:convert';
import 'dart:math' as math;
import 'package:http/http.dart' as http;
import '../config.dart';
import 'location_service.dart';

export 'location_service.dart' show GeoPoint, defaultStart;

/// Recherche de lieux et itinéraires à pied.
/// Avec une clé Google Maps (voir MAPS.md) : API Places et Routes. Sans clé : lieux factices.
enum PlaceKind { park, museum, station, restaurant, place }


/// Trajet à pied calculé par l'API : tracé, distance et durée.
class WalkRoute {
  final List<GeoPoint> points;
  final int meters, seconds;
  const WalkRoute(this.points, this.meters, this.seconds);

  /// Position à [progress] (0 → 1) de la distance totale, le long du tracé.
  GeoPoint pointAt(double progress) {
    if (points.length < 2) return points.isEmpty ? defaultStart : points.first;
    final lens = [for (var i = 0; i < points.length - 1; i++) _meters(points[i], points[i + 1])];
    var d = progress.clamp(0.0, 1.0) * lens.fold<double>(0, (a, b) => a + b);
    for (var i = 0; i < lens.length; i++) {
      if (d <= lens[i] || i == lens.length - 1) {
        final t = lens[i] == 0 ? 0.0 : (d / lens[i]).clamp(0.0, 1.0);
        return (
          lat: points[i].lat + (points[i + 1].lat - points[i].lat) * t,
          lng: points[i].lng + (points[i + 1].lng - points[i].lng) * t,
        );
      }
      d -= lens[i];
    }
    return points.last;
  }
}

class Place {
  final String name, address, tip;
  final double km;
  final double? lat, lng;
  final PlaceKind kind;

  /// Rempli par [DirectionsService.route] quand l'itinéraire réel est connu.
  final WalkRoute? route;

  /// Ce lieu est dans la même localité (ville) que l'utilisateur : il passe devant les autres.
  final bool local;

  /// [tip] : conseil du chien (à générer par l'IA plus tard).
  const Place(this.name, this.address, this.km, this.kind, this.tip,
      {this.lat, this.lng, this.route, this.local = false});

  Place withRoute(WalkRoute r) =>
      Place(name, address, km, kind, tip, lat: lat, lng: lng, route: r, local: local);

  /// Allure moyenne d'environ 4,5 km/h.
  int get minutes => route != null ? (route!.seconds / 60).round() : (km * 13.3).round();
  int get meters => route?.meters ?? (km * 1000).round();
}

/// Erreur lisible par l'utilisateur (réseau, clé refusée, quota…).
class DirectionsFailure implements Exception {
  final String message;
  const DirectionsFailure(this.message);
  @override
  String toString() => message;
}

abstract class DirectionsService {
  /// `false` : ne lancer la recherche qu'à la validation, pas à chaque lettre
  /// (règle d'usage du service public Nominatim).
  bool get searchWhileTyping => true;

  Future<List<Place>> search(String query);

  /// Itinéraire à pied depuis la position de l’utilisateur ; `null` si indisponible (mode démo).
  Future<WalkRoute?> route(Place place);
}

class MockDirectionsService implements DirectionsService {
  @override
  bool get searchWhileTyping => true;

  static const _places = [
    Place('Jardin du Luxembourg', 'Entrée Médicis · 75006 Paris', 1.2, PlaceKind.park,
        "Une pause au vert ? Je vous guide jusqu'à l'entrée Médicis du jardin.",
        lat: 48.8462, lng: 2.3372),
    Place('Musée du Luxembourg', '19 rue de Vaugirard · Paris 6e', 1.4, PlaceKind.museum,
        "Une expo ? Je vous guide jusqu'à l'entrée, côté rue de Vaugirard.",
        lat: 48.8485, lng: 2.3347),
    Place('Gare du Luxembourg', 'Place Edmond Rostand · Paris 5e', 1.5, PlaceKind.station,
        'Pas de panique, je connais le chemin le plus direct.',
        lat: 48.8402, lng: 2.3365),
  ];

  @override
  Future<List<Place>> search(String query) async {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return _places;
    return _places.where((p) => p.name.toLowerCase().contains(q)).toList();
  }

  @override
  Future<WalkRoute?> route(Place place) async => null;
}

/// Google Places API (New) + Routes API.
/// La clé est dans `env.json` (GOOGLE_MAPS_KEY). Voir MAPS.md pour la restreindre.
class GoogleDirectionsService implements DirectionsService {
  final http.Client _http;
  final String _key;
  GoogleDirectionsService(this._key, [http.Client? client]) : _http = client ?? http.Client();

  static const _timeout = Duration(seconds: 12);

  @override
  bool get searchWhileTyping => true;

  Map<String, String> _headers(String fields) => {
        'Content-Type': 'application/json',
        'X-Goog-Api-Key': _key,
        'X-Goog-FieldMask': fields,
      };

  Map<String, dynamic> _latLng(GeoPoint p) => {'latitude': p.lat, 'longitude': p.lng};

  @override
  Future<List<Place>> search(String query) async {
    final q = query.trim();
    final routing = {'origin': _latLng(userLocation.point), 'travelMode': 'WALK'};
    Map<String, dynamic> circle(double radius) => {
          'circle': {'center': _latLng(userLocation.point), 'radius': radius}
        };
    final Uri url;
    final Map<String, dynamic> body;
    if (q.isEmpty) {
      url = Uri.parse('https://places.googleapis.com/v1/places:searchNearby');
      body = {
        'includedTypes': ['park', 'museum', 'train_station', 'restaurant'],
        'maxResultCount': 8,
        'rankPreference': 'DISTANCE',
        'languageCode': 'fr',
        'locationRestriction': circle(2500.0),
        'routingParameters': routing,
      };
    } else {
      url = Uri.parse('https://places.googleapis.com/v1/places:searchText');
      body = {
        'textQuery': q,
        'maxResultCount': 8,
        'languageCode': 'fr',
        'locationBias': circle(4000.0),
        'routingParameters': routing,
      };
    }
    final json = await _post(
        url, body, 'places.id,places.displayName,places.formattedAddress,places.location,places.types,routingSummaries');

    final places = (json['places'] as List? ?? const []).cast<Map<String, dynamic>>();
    final summaries = (json['routingSummaries'] as List? ?? const []).cast<Map<String, dynamic>>();
    return [
      for (var i = 0; i < places.length; i++) _toPlace(places[i], i < summaries.length ? summaries[i] : null),
    ];
  }

  Place _toPlace(Map<String, dynamic> p, Map<String, dynamic>? summary) {
    final name = (p['displayName']?['text'] as String?) ?? 'Lieu';
    final address = ((p['formattedAddress'] as String?) ?? '').replaceFirst(RegExp(r', France$'), '').replaceAll(', ', ' · ');
    final loc = p['location'] as Map<String, dynamic>?;
    final lat = (loc?['latitude'] as num?)?.toDouble();
    final lng = (loc?['longitude'] as num?)?.toDouble();
    final types = ((p['types'] as List?) ?? const []).cast<String>();
    final kind = types.any((t) => t.contains('museum') || t == 'art_gallery')
        ? PlaceKind.museum
        : types.any((t) => t.contains('station') || t.contains('transit'))
            ? PlaceKind.station
            : types.contains('park')
                ? PlaceKind.park
                : types.any((t) => t.contains('restaurant') || t == 'cafe')
                    ? PlaceKind.restaurant
                    : PlaceKind.place;

    // Distance à pied fournie par l'API ; à défaut, vol d'oiseau majoré de 30 %.
    final legs = summary?['legs'] as List?;
    final walked = legs == null || legs.isEmpty ? null : (legs.first['distanceMeters'] as num?)?.toDouble();
    final km = walked != null
        ? walked / 1000
        : (lat != null && lng != null ? _meters(userLocation.point, (lat: lat, lng: lng)) * 1.3 / 1000 : 1.0);
    return Place(name, address.isEmpty ? name : address, double.parse(km.toStringAsFixed(1)), kind,
        'Allons-y, je vous guide jusqu’à $name.',
        lat: lat, lng: lng);
  }

  @override
  Future<WalkRoute?> route(Place place) async {
    if (place.lat == null || place.lng == null) return null;
    final json = await _post(
      Uri.parse('https://routes.googleapis.com/directions/v2:computeRoutes'),
      {
        'origin': {'location': {'latLng': _latLng(userLocation.point)}},
        'destination': {'location': {'latLng': _latLng((lat: place.lat!, lng: place.lng!))}},
        'travelMode': 'WALK',
        'languageCode': 'fr',
      },
      'routes.duration,routes.distanceMeters,routes.polyline.encodedPolyline',
    );
    final routes = json['routes'] as List?;
    if (routes == null || routes.isEmpty) return null;
    final r = routes.first as Map<String, dynamic>;
    final encoded = r['polyline']?['encodedPolyline'] as String?;
    if (encoded == null) return null;
    final seconds = int.tryParse(((r['duration'] as String?) ?? '').replaceAll('s', '')) ?? 0;
    return WalkRoute(decodePolyline(encoded), (r['distanceMeters'] as num?)?.toInt() ?? 0, seconds);
  }

  Future<Map<String, dynamic>> _post(Uri url, Map<String, dynamic> body, String fields) async {
    final http.Response res;
    try {
      res = await _http.post(url, headers: _headers(fields), body: jsonEncode(body)).timeout(_timeout);
    } on Exception {
      throw const DirectionsFailure('Connexion impossible. Vérifiez votre réseau et réessayez.');
    }
    if (res.statusCode == 200) return jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode == 429) {
      throw const DirectionsFailure('Trop de recherches. Patientez un instant.');
    }
    if (res.statusCode == 400 || res.statusCode == 403) {
      // Clé absente, API non activée ou clé mal restreinte : détail utile au développeur.
      throw const DirectionsFailure('La recherche de lieux est indisponible (clé Maps refusée).');
    }
    throw const DirectionsFailure('Le service de cartes est indisponible. Réessayez dans un instant.');
  }
}

/// OpenStreetMap : Nominatim (recherche), Overpass (lieux proches), routeur piéton FOSSGIS.
/// Gratuit et sans clé, mais ce sont des serveurs communautaires : usage léger seulement
/// (voir MAPS.md pour la suite avant une vraie publication).
class OsmDirectionsService implements DirectionsService {
  final http.Client _http;
  OsmDirectionsService([http.Client? client]) : _http = client ?? http.Client();

  static const _timeout = Duration(seconds: 15);
  // Les serveurs OSM exigent une identification de l'application.
  static const _headers = {'User-Agent': 'woof-app/1.0 (Flutter)', 'Accept-Language': 'fr'};

  /// Photon (OpenStreetMap) est fait pour la recherche pendant la frappe, contrairement à Nominatim.
  @override
  bool get searchWhileTyping => true;

  @override
  Future<List<Place>> search(String query) async {
    final q = query.trim();
    if (q.isEmpty) {
      final nearby = await _nearby();
      nearby.sort((a, b) => a.km.compareTo(b.km));
      return nearby;
    }
    return _text(q); // l'ordre de Photon (pertinence, avec un biais vers votre position) est conservé
  }

  // Localité de l'utilisateur (ville), déterminée une fois par zone d'environ 1 km.
  String? _userCity;
  String? _localityKey;

  static String _norm(Object? s) => '${s ?? ''}'.trim().toLowerCase();

  /// Trouve la ville et le quartier de l'utilisateur (géocodage inverse) pour classer les résultats.
  /// Silencieux en cas d'échec : sans localité, l'ordre de la recherche reste inchangé.
  Future<void> _ensureLocality() async {
    final p = userLocation.point;
    final key = '${p.lat.toStringAsFixed(2)},${p.lng.toStringAsFixed(2)}';
    if (key == _localityKey) return;
    try {
      final json = await _get(Uri.https('photon.komoot.io', '/reverse', {
        'lat': '${p.lat}',
        'lon': '${p.lng}',
        'lang': 'fr',
      })) as Map<String, dynamic>;
      final features = (json['features'] as List?) ?? const [];
      final props = features.isEmpty ? const <String, dynamic>{} : (features.first['properties'] as Map<String, dynamic>);
      final city = (props['city'] ?? props['town'] ?? props['county'] ?? props['state']) as String?;
      final quarter = (props['locality'] ?? props['district']) as String?;
      _userCity = city == null ? null : _norm(city);
      _localityKey = key;
      userLocation.setLocality([quarter, city].whereType<String>().where((s) => s.isNotEmpty).toSet().join(', '));
    } on DirectionsFailure {
      // Pas de localité : la recherche fonctionne quand même.
    }
  }

  Future<List<Place>> _text(String q) async {
    await _ensureLocality();
    final url = Uri.https('photon.komoot.io', '/api/', {
      'q': q,
      'limit': '15', // plus que ce qu'on affiche : on écarte ensuite ce qui n'est pas dans la localité
      'lang': 'fr',
      'lat': '${userLocation.point.lat}',
      'lon': '${userLocation.point.lng}',
      'location_bias_scale': '0.6', // favorise nettement les lieux proches
      // Zone d'environ 28 km autour de l'utilisateur : rien d'une autre région ne revient.
      'bbox': '${userLocation.point.lng - _zone},${userLocation.point.lat - _zone},'
          '${userLocation.point.lng + _zone},${userLocation.point.lat + _zone}',
    });
    final json = await _get(url) as Map<String, dynamic>;
    final out = <Place>[];
    final seen = <String>{};
    for (final f in ((json['features'] as List?) ?? const []).cast<Map<String, dynamic>>()) {
      final p = (f['properties'] as Map<String, dynamic>?) ?? const {};
      final coords = (f['geometry']?['coordinates'] as List?) ?? const [];
      final name = p['name'] as String?;
      if (name == null || name.isEmpty || coords.length < 2) continue;
      final street = [p['housenumber'], p['street']].whereType<String>().join(' ');
      final where = [street, p['district'], p['city'] ?? p['county'], p['country']]
          .where((s) => s != null && '$s'.isNotEmpty && s != name)
          .join(', ');
      // Photon renvoie parfois le même lieu plusieurs fois (par exemple en tant que point et en tant que zone).
      if (!seen.add('$name|$where')) continue;
      final city = p['city'] ?? p['town'] ?? p['county'] ?? p['state'];
      out.add(_place(
        name: name,
        display: where.isEmpty ? name : '$name, $where',
        lat: (coords[1] as num).toDouble(),
        lng: (coords[0] as num).toDouble(),
        tags: ['${p['osm_key']}=${p['osm_value']}'],
        local: _userCity != null && _norm(city) == _userCity,
      ));
    }
    // Seuls les lieux liés à la position de l'utilisateur sont gardés : ceux de sa ville si elle est connue,
    // sinon ceux situés à moins de 30 km. L'ordre de pertinence du service est conservé.
    return out.where((p) => _userCity != null ? p.local : p.km <= _maxKm).take(10).toList();
  }

  /// Demi-côté de la zone de recherche, en degrés (≈ 28 km), et distance maximale sans localité connue.
  static const _zone = 0.25;
  static const _maxKm = 30;

  Future<List<Place>> _nearby() async {
    final around = 'around:2500,${userLocation.point.lat},${userLocation.point.lng}';
    final data = '[out:json][timeout:15];('
        'nwr($around)[leisure=park][name];'
        'nwr($around)[tourism=museum][name];'
        'nwr($around)[railway=station][name];'
        'nwr($around)[amenity~"^(restaurant|cafe)\$"][name];'
        ');out center 60;';
    final json = await _get(Uri.https('overpass-api.de', '/api/interpreter', {'data': data})) as Map<String, dynamic>;
    final seen = <String>{};
    final out = <Place>[];
    for (final e in (json['elements'] as List).cast<Map<String, dynamic>>()) {
      final tags = (e['tags'] as Map<String, dynamic>?) ?? const {};
      final name = tags['name'] as String?;
      if (name == null || !seen.add(name)) continue;
      final c = e['center'] as Map<String, dynamic>?;
      final street = [tags['addr:housenumber'], tags['addr:street']].whereType<String>().join(' ');
      out.add(_place(
        name: name,
        display: [name, street, tags['addr:postcode']].where((s) => s != null && '$s'.isNotEmpty).join(', '),
        lat: ((c?['lat'] ?? e['lat']) as num?)?.toDouble(),
        lng: ((c?['lon'] ?? e['lon']) as num?)?.toDouble(),
        tags: [for (final k in ['leisure', 'tourism', 'railway', 'amenity']) if (tags[k] != null) '$k=${tags[k]}'],
        local: true, // dans un rayon de 2,5 km
      ));
    }
    // Les restaurants sont nombreux : on en garde 4 (les plus proches) pour ne pas chasser les parcs et musées.
    out.sort((a, b) => a.km.compareTo(b.km));
    final others = out.where((p) => p.kind != PlaceKind.restaurant).take(6);
    final food = out.where((p) => p.kind == PlaceKind.restaurant).take(4);
    return [...others, ...food];
  }

  Place _place(
      {required String name,
      required String display,
      double? lat,
      double? lng,
      required List<String> tags,
      bool local = false}) {
    final kind = tags.any((t) => t.contains('museum') || t.contains('gallery'))
        ? PlaceKind.museum
        : tags.any((t) => t.contains('station') || t.startsWith('railway') || t.startsWith('public_transport'))
            ? PlaceKind.station
            : tags.any((t) => t.startsWith('leisure=park') || t.startsWith('leisure=garden'))
                ? PlaceKind.park
                : tags.any((t) => t == 'amenity=restaurant' || t == 'amenity=cafe' || t == 'amenity=fast_food')
                    ? PlaceKind.restaurant
                    : PlaceKind.place;
    final parts = display.split(', ').where((s) => s != name).take(3).toList();
    // Pas de distance à pied par résultat (un appel chacun serait trop lourd) : vol d'oiseau + 30 %.
    final km = lat != null && lng != null ? _meters(userLocation.point, (lat: lat, lng: lng)) * 1.3 / 1000 : 1.0;
    return Place(name, parts.isEmpty ? name : parts.join(' · '), double.parse(km.toStringAsFixed(1)), kind,
        'Allons-y, je vous guide jusqu’à $name.',
        lat: lat, lng: lng, local: local);
  }

  @override
  Future<WalkRoute?> route(Place place) async {
    if (place.lat == null || place.lng == null) return null;
    final url = Uri.parse('https://routing.openstreetmap.de/routed-foot/route/v1/foot/'
        '${userLocation.point.lng},${userLocation.point.lat};${place.lng},${place.lat}?overview=full&geometries=polyline');
    final json = await _get(url) as Map<String, dynamic>;
    final routes = json['routes'] as List?;
    if (routes == null || routes.isEmpty) return null;
    final r = routes.first as Map<String, dynamic>;
    return WalkRoute(
        decodePolyline(r['geometry'] as String), (r['distance'] as num).round(), (r['duration'] as num).round());
  }

  Future<dynamic> _get(Uri url) async {
    final http.Response res;
    try {
      res = await _http.get(url, headers: _headers).timeout(_timeout);
    } on Exception {
      throw const DirectionsFailure('Connexion impossible. Vérifiez votre réseau et réessayez.');
    }
    if (res.statusCode == 200) return jsonDecode(utf8.decode(res.bodyBytes));
    if (res.statusCode == 429) throw const DirectionsFailure('Trop de recherches. Patientez un instant.');
    throw const DirectionsFailure('Le service de cartes est indisponible. Réessayez dans un instant.');
  }
}

/// Décode un tracé « encoded polyline » de Google (précision 1e-5).
List<GeoPoint> decodePolyline(String encoded) {
  final out = <GeoPoint>[];
  var i = 0, lat = 0, lng = 0;
  int next() {
    var shift = 0, result = 0, b = 0;
    do {
      b = encoded.codeUnitAt(i++) - 63;
      result |= (b & 0x1f) << shift;
      shift += 5;
    } while (b >= 0x20);
    return (result & 1) != 0 ? ~(result >> 1) : result >> 1;
  }

  while (i < encoded.length) {
    lat += next();
    lng += next();
    out.add((lat: lat / 1e5, lng: lng / 1e5));
  }
  return out;
}

/// Distance à vol d'oiseau en mètres (formule de haversine).
double _meters(GeoPoint a, GeoPoint b) {
  const r = 6371000.0;
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(b.lat - a.lat), dLng = rad(b.lng - a.lng);
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(a.lat)) * math.cos(rad(b.lat)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * r * math.asin(math.sqrt(h));
}

/// Protège les services de cartes (et la facture, avec Google) : mémorise les résultats récents et
/// plafonne le nombre d'appels réseau. Une même recherche ou un même trajet n'est demandé qu'une fois.
class GuardedDirectionsService implements DirectionsService {
  final DirectionsService _inner;
  final Duration ttl;

  /// Au plus [maxCalls] appels réseau par fenêtre de [window].
  final int maxCalls;
  final Duration window;
  final DateTime Function() _now;

  GuardedDirectionsService(this._inner,
      {this.ttl = const Duration(minutes: 5),
      this.maxCalls = 60,
      this.window = const Duration(minutes: 10),
      DateTime Function()? now})
      : _now = now ?? DateTime.now;

  static const _maxEntries = 60;
  final _cache = <String, ({DateTime at, Future<Object?> value})>{};
  final _calls = <DateTime>[];

  @override
  bool get searchWhileTyping => _inner.searchWhileTyping;

  /// Position arrondie à ~100 m : bouger un peu ne relance pas toutes les recherches.
  String get _where => '${userLocation.point.lat.toStringAsFixed(3)},${userLocation.point.lng.toStringAsFixed(3)}';

  Future<T> _guard<T>(String key, Future<T> Function() fetch) {
    final now = _now();
    final hit = _cache[key];
    if (hit != null && now.difference(hit.at) < ttl) return hit.value as Future<T>;

    _calls.removeWhere((t) => now.difference(t) > window);
    if (_calls.length >= maxCalls) {
      return Future.error(const DirectionsFailure('Trop de recherches. Patientez quelques minutes.'));
    }
    _calls.add(now);

    final value = fetch();
    if (_cache.length >= _maxEntries) _cache.remove(_cache.keys.first);
    _cache[key] = (at: now, value: value);
    // Un échec n'est pas mémorisé : le prochain essai refait l'appel.
    value.then<void>((_) {}, onError: (Object _) => _cache.remove(key));
    return value;
  }

  @override
  Future<List<Place>> search(String query) =>
      _guard('s|${query.trim().toLowerCase()}|$_where', () => _inner.search(query));

  @override
  Future<WalkRoute?> route(Place place) =>
      _guard('r|${place.lat},${place.lng}|$_where', () => _inner.route(place));
}

final DirectionsService directions = Config.hasMaps
    ? GuardedDirectionsService(GoogleDirectionsService(Config.googleMapsKey))
    : Config.useOsm
        ? GuardedDirectionsService(OsmDirectionsService())
        : MockDirectionsService();
