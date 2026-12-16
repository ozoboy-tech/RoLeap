import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roleap/features/profile/data/supabase_profile_repository.dart';
import 'package:roleap/features/profile/domain/profile.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  // Le vrai client Dart ne peut contacter que ce transport en mémoire.
  // Le serveur fictif vérifie les noms et arguments exacts des deux RPC.
  late SupabaseClient client;
  late SupabaseProfileRepository repository;
  late List<http.Request> calls;
  const account = 'test-a';
  final draft = Profile(goals: [Goal.employment], mobility: Mobility.anywhere);
  final headers = {'content-type': 'application/json; charset=utf-8'};
  String? failureCode;

  setUp(() async {
    failureCode = null;
    calls = [];
    client = SupabaseClient(
      'https://example.invalid',
      'test',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        if (request.url.path == '/auth/v1/token') {
          return http.Response(
            jsonEncode({
              'user': {'id': account, 'app_metadata': <String, dynamic>{}},
              'access_token': 'jeton-de-test',
              'refresh_token': 'test',
              'token_type': 'bearer',
              'expires_in': 3600,
            }),
            200,
            headers: headers,
          );
        }
        calls.add(request);
        if (failureCode != null) {
          return http.Response(
            jsonEncode({'code': failureCode, 'message': 'détail interne'}),
            400,
            request: request,
            headers: headers,
          );
        }
        final params = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'owner_id': params['expected_account'],
            'profile': params['payload'] == null
                ? null
                : {...params['payload'] as Map, 'version': 1},
          }),
          200,
          request: request,
          headers: headers,
        );
      }),
    );
    repository = SupabaseProfileRepository(client);
    await client.auth.signInWithPassword(
      email: 'test@example.com',
      password: 'fictif',
    );
  });

  tearDown(() async {
    await client.dispose();
  });

  test(
    'Lecture puis création via les deux RPC prévues dans la migration',
    () async {
      expect(await repository.load(account), isNull);
      final saved = await repository.save(account, draft);
      expect(calls.map((r) => r.url.path), [
        '/rest/v1/rpc/read_my_profile',
        '/rest/v1/rpc/save_my_profile',
      ]);
      expect(calls.every((r) => r.method == 'POST'), isTrue);
      expect(jsonDecode(calls.last.body), {
        'expected_account': account,
        'payload': SupabaseProfileRepository.encode(draft),
      });
      expect(saved.version, 1);
      expect(saved.goals, [Goal.employment]);
    },
  );

  test('Compte différent refusé avant le réseau', () async {
    await expectLater(
      repository.save('test-b', draft),
      throwsA(ProfileFailure.session),
    );
    expect(calls, isEmpty);
  });

  test(
    'Les réponses du serveur restent distinctes et sans détail privé',
    () async {
      for (final item in {
        'PT409': ProfileFailure.conflict,
        'PGRST202': ProfileFailure.setup,
        '23514': ProfileFailure.invalid,
        '42501': ProfileFailure.session,
        'inconnu': ProfileFailure.unavailable,
      }.entries) {
        failureCode = item.key;
        await expectLater(repository.save(account, draft), throwsA(item.value));
      }
    },
  );
}
