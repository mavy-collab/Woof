/// Réglages de connexion à la base de données.
/// Les valeurs ne sont jamais écrites dans le code : elles viennent de `env.json`,
/// fourni au lancement avec `--dart-define-from-file=env.json` (voir SUPABASE.md).
class Config {
  static const supabaseUrl = String.fromEnvironment('SUPABASE_URL');

  /// Clé PUBLIQUE du projet (« publishable key » ou ancienne clé « anon »).
  /// Ne jamais utiliser la clé secrète / service_role dans l'application.
  static const supabaseKey = String.fromEnvironment('SUPABASE_KEY');

  /// Clé Google Maps Platform (Places, Routes, Maps SDK). Voir MAPS.md.
  static const googleMapsKey = String.fromEnvironment('GOOGLE_MAPS_KEY');

  /// Clé PUBLIQUE de Cloudflare Turnstile (anti-robots). Vide : pas de vérification côté appli.
  /// Si vous activez la protection dans Supabase, elle doit être renseignée (voir SECURITE.md).
  static const captchaSiteKey = String.fromEnvironment('CAPTCHA_SITE_KEY');
  static bool get hasCaptcha => captchaSiteKey.isNotEmpty;

  /// Longueur minimale d'un mot de passe (à garder identique dans Supabase → Authentication).
  static const minPassword = 12;

  /// `--dart-define=WOOF_PLUS_PREVIEW=true` : tout le monde est Woof+ sur ce téléphone, pour essayer l'écran et les
  /// avantages sans abonnement. NE JAMAIS l'activer dans l'APK publié : le serveur, lui, continue d'appliquer les limites.
  static const plusPreview = bool.fromEnvironment('WOOF_PLUS_PREVIEW');

  /// Filmer sa balade (caméra, « Mes vidéos », minutes gratuites). Mis de côté pour la première version :
  /// passer à `true` remet tout en place (et remettre la permission CAMERA dans AndroidManifest.xml).
  static const videoEnabled = false;

  /// Adresse de retour du lien « mot de passe oublié » (à déclarer dans Supabase → Redirect URLs).
  static const authRedirect = 'woof://reset-password';

  /// `"MAPS_PROVIDER": "osm"` dans env.json : OpenStreetMap, gratuit, sans compte ni clé.
  /// Ignoré si une clé Google est présente.
  static const mapsProvider = String.fromEnvironment('MAPS_PROVIDER');
  static bool get useOsm => !hasMaps && mapsProvider == 'osm';

  /// Vrais lieux et vraie carte (Google ou OpenStreetMap), sinon tout reste simulé.
  static bool get hasRealMaps => hasMaps || useOsm;

  /// Sans clés, l'application tourne en mode démo (rien n'est enregistré).
  static bool get hasBackend => supabaseUrl.isNotEmpty && supabaseKey.isNotEmpty;

  /// Sans clé Maps, lieux et carte restent simulés.
  static bool get hasMaps => googleMapsKey.isNotEmpty;
}
