import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Stockage CHIFFRÉ de la session de connexion (Android Keystore / Keychain iOS), à la place des
/// préférences en clair utilisées par défaut : un téléphone perdu, rooté ou sauvegardé ne livre plus
/// le jeton de connexion.
const _secure = FlutterSecureStorage();
const _sessionKey = 'woof_supabase_session';

class SecureSessionStorage extends LocalStorage {
  const SecureSessionStorage();

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() async => (await _secure.read(key: _sessionKey)) != null;

  @override
  Future<String?> accessToken() => _secure.read(key: _sessionKey);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _secure.write(key: _sessionKey, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => _secure.delete(key: _sessionKey);
}

/// Même chose pour le « code verifier » du lien de réinitialisation (flux PKCE), qui prouve que
/// le lien reçu par e-mail revient bien sur CET appareil.
class SecurePkceStorage extends GotrueAsyncStorage {
  const SecurePkceStorage();

  String _k(String key) => 'woof_pkce_$key';

  @override
  Future<String?> getItem({required String key}) => _secure.read(key: _k(key));

  @override
  Future<void> setItem({required String key, required String value}) => _secure.write(key: _k(key), value: value);

  @override
  Future<void> removeItem({required String key}) => _secure.delete(key: _k(key));
}
