import 'package:supabase_flutter/supabase_flutter.dart';

import '../domain/profile.dart';

/// Les deux opérations utilisent le client déjà configuré par Accès.
/// Aucune copie du profil ou du jeton dans le stockage du téléphone.
final class SupabaseProfileRepository implements ProfileRepository {
  SupabaseProfileRepository(this._client);
  final SupabaseClient _client;

  @override
  Future<Profile?> load(String accountId) => _request(accountId);

  @override
  Future<Profile> save(String accountId, Profile draft) async {
    final saved = await _request(accountId, draft);
    if (saved == null || saved.version != draft.version + 1) {
      throw ProfileFailure.unavailable;
    }
    return saved;
  }

  Future<Profile?> _request(String accountId, [Profile? draft]) async {
    // L'identifiant est une précondition. Seul le serveur décide du propriétaire.
    void checkSession() {
      if (_client.auth.currentUser?.id != accountId) {
        throw ProfileFailure.session;
      }
    }

    checkSession();
    try {
      final response = await _client.rpc<Map<String, dynamic>>(
        draft == null ? 'read_my_profile' : 'save_my_profile',
        params: {
          'expected_account': accountId,
          if (draft != null) 'payload': encode(draft),
        },
      );
      checkSession();
      return decode(accountId, response);
    } on ProfileFailure {
      rethrow;
    } on PostgrestException catch (error) {
      // Ne pas recopier des valeurs rejetées dans un message ou un journal.
      throw switch (error.code) {
        'PT409' => ProfileFailure.conflict,
        '42501' || 'PGRST301' || 'PGRST303' => ProfileFailure.session,
        'PGRST202' => ProfileFailure.setup,
        '22023' || '23514' || '22P02' => ProfileFailure.invalid,
        _ => ProfileFailure.unavailable,
      };
    } catch (_) {
      throw ProfileFailure.unavailable;
    }
  }

  static Map<String, dynamic> encode(Profile profile) => {
    'version': profile.version,
    'goals': profile.goals.map((g) => g.name).toList(),
    'exploration': profile.exploring,
    'mobility': profile.mobility.name,
    'places': profile.places,
    'include_remote': profile.includeRemote,
    'urgency': profile.urgency?.name,
    'show_help': profile.showHelp,
    'details': {for (final e in profile.details.entries) e.key.name: e.value},
  };

  static Profile? decode(String accountId, Map<String, dynamic> response) {
    if (response['owner_id'] != accountId) throw ProfileFailure.session;
    // Une réponse tronquée ne doit jamais déclencher une nouvelle création.
    if (!response.containsKey('profile')) throw ProfileFailure.unavailable;
    final row = response['profile'] as Map<String, dynamic>?;
    if (row == null) return null;
    final goals = (row['goals'] as List)
        .cast<String>()
        .map(Goal.values.byName)
        .toList();
    if (row['exploration'] != goals.isEmpty || (row['version'] as int) < 1) {
      throw ProfileFailure.unavailable;
    }
    return Profile(
      goals: goals,
      version: row['version'] as int,
      mobility: Mobility.values.byName(row['mobility'] as String),
      includeRemote: row['include_remote'] as bool,
      places: (row['places'] as List).cast<String>(),
      urgency: row['urgency'] == null
          ? null
          : Urgency.values.byName(row['urgency'] as String),
      showHelp: row['show_help'] as bool,
      details: (row['details'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(Detail.values.byName(k), v as String),
      ),
    );
  }
}
