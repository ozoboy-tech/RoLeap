import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Le SDK conserve le jeton d'accès uniquement en mémoire.
/// Ce coffre conserve le strict nécessaire pour une réouverture à froid.
final class MobileAuthStore implements GotrueAsyncStorage {
  MobileAuthStore(String projectRef) : _prefix = 'roleap.auth.$projectRef.';

  final String _prefix;
  static const _storage = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.unlocked_this_device,
    ),
  );

  // Sérialiser les écritures évite qu'un ancien renouvellement rétablisse
  // le jeton après la demande de déconnexion.
  Future<void> _writes = Future.value();

  Future<void> saveRefreshToken(String? value) {
    final write = _writes.then(
      (_) => value == null
          ? _storage.delete(key: '${_prefix}refresh')
          : _storage.write(key: '${_prefix}refresh', value: value),
    );
    // Une erreur doit remonter à l'appelant sans bloquer les effacements suivants.
    _writes = write.catchError((Object _) {});
    return write;
  }

  Future<String?> readRefreshToken() async {
    await _writes;
    return _storage.read(key: '${_prefix}refresh');
  }

  // Le SDK GoTrue utilise un seul vérificateur PKCE actif par client.
  // L'intention et le vérificateur sont écrits ensemble et ne proviennent
  // jamais du lien reçu par le système.
  String? nextPurpose;
  String get _linkKey => '${_prefix}pkce';

  @override
  Future<void> setItem({required String key, required String value}) async {
    final purpose = nextPurpose;
    if (purpose == null) throw StateError('Demande de connexion absente.');
    await _storage.write(
      key: _linkKey,
      value: jsonEncode({
        'key': key,
        'verifier': value,
        'purpose': purpose,
        'created': DateTime.now().millisecondsSinceEpoch,
      }),
    );
  }

  Future<Map<String, dynamic>?> _readLink() async {
    final raw = await _storage.read(key: _linkKey);
    if (raw == null) return null;
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final age =
        DateTime.now().millisecondsSinceEpoch - (data['created'] as int);
    if (age < 0 || age > const Duration(hours: 1).inMilliseconds) {
      await clearLink();
      return null;
    }
    return data;
  }

  Future<String?> purpose() async => (await _readLink())?['purpose'] as String?;

  @override
  Future<String?> getItem({required String key}) async {
    final data = await _readLink();
    if (data == null || data['key'] != key) return null;
    return data['verifier'] as String?;
  }

  @override
  Future<void> removeItem({required String key}) => clearLink();

  Future<void> clearLink() => _storage.delete(key: _linkKey);
}
