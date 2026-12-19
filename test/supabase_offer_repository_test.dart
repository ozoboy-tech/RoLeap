import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roleap/features/opportunities/data/supabase_offer_repository.dart';
import 'package:roleap/features/opportunities/domain/offer.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  // Le transport en mémoire intercepte aussi l'authentification. Aucun appel
  // externe, même en cas de changement accidentel du nom d'une procédure.
  const account = 'a';
  const stamp = '2026-12-16T08:11:15+00:00';
  const private = {
    'id': 'p',
    'personal': true,
    'title': 'Annonce privée',
    'version': 1,
    'source_note': 'Message',
    'url_text': null,
    'deadline': null,
    'created_at': stamp,
    'favorite_at': null,
  };
  const catalog = {
    'id': 'c',
    'personal': false,
    'title': 'Annonce',
    'category_code': 'employment',
    'pay_state': 'paid',
    'amount_min': 100000,
    'currency': 'XOF',
    'pay_period': 'month',
    'experience_min': 0,
    'occupation': 'Conseil',
    'state': 'open',
    'deadline': '2026-12-17',
    'created_at': stamp,
    'favorite_at': stamp,
    'sources': [
      {
        'source_name': 'Origine',
        'public_url': 'https://example.org/a',
        'available': true,
        'is_official': true,
      },
      {
        'source_name': 'Relais',
        'public_url': 'https://example.org/b',
        'available': false,
        'is_official': false,
      },
    ],
    'requirements': [
      {'kind': 'condition', 'label': 'Diplôme', 'necessity': 'required'},
    ],
  };
  late SupabaseClient client;
  late SupabaseOfferRepository repo;
  late List<({String name, Map<String, dynamic> params})> calls;
  String owner = account;
  String? error;
  setUp(() async {
    owner = account;
    error = null;
    calls = [];
    client = SupabaseClient(
      'https://example.invalid',
      'test',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      httpClient: MockClient((request) async {
        http.Response response(Map<String, dynamic> value, [int code = 200]) =>
            http.Response(
              jsonEncode(value),
              code,
              request: request,
              headers: {'content-type': 'application/json; charset=utf-8'},
            );
        if (request.url.path == '/auth/v1/token') {
          return response({
            'user': {'id': account, 'app_metadata': <String, dynamic>{}},
            'access_token': 'fictif',
            'refresh_token': 'test',
            'token_type': 'bearer',
            'expires_in': 3600,
          });
        }
        final name = request.url.pathSegments.last;
        final params = jsonDecode(request.body) as Map<String, dynamic>;
        calls.add((name: name, params: params));
        if (error != null) {
          return response({'message': 'interne', 'code': error}, 400);
        }
        return response({
          'owner_id': owner,
          ...switch (name) {
            'read_my_searches' || 'change_my_search' => {
              'searches': [],
              'health': {'enabled': 2, 'healthy': 1, 'last_check': stamp},
            },
            'read_my_offers' => {
              'server_time': stamp,
              'more': params['before_id'] == null,
              'offers': params['before_id'] == null ? [catalog] : [private],
            },
            'save_my_offer' => {'offer': private},
            'set_my_favorite' => {'favorite_at': null, 'removed': true},
            _ => throw StateError('Procédure inattendue'),
          },
        });
      }),
    );
    repo = SupabaseOfferRepository(client);
    await client.auth.signInWithPassword(
      email: 'test@example.com',
      password: 'fictif',
    );
  });
  tearDown(() async {
    await client.dispose();
  });

  test('RPC paginée, provenance et dates civiles conservées', () async {
    final data = await repo.load(account);
    expect(calls.last.params, {
      'expected_account': account,
      'before_time': stamp,
      'before_id': 'c',
    });
    expect(data.items.length, 2);
    final first = data.items.first;
    expect(first.added, DateTime.parse(stamp));
    expect(first.offer.payPeriod, PayPeriod.month);
    expect(first.offer.amountMin, 100000);
    expect(first.offer.experienceMin, 0);
    expect(first.offer.occupation, 'Conseil');
    expect(first.offer.deadline, DateTime.utc(2026, 12, 17));
    expect(first.offer.sources.length, 2);
    expect(first.offer.requirements.single.label, 'Diplôme');
    expect(data.items.last.offer.personal, isTrue);
  });

  test(
    'Recherches liées au compte, lecture et modification distinctes',
    () async {
      final library = await repo.searches(account);
      expect(library.partial, isTrue);
      expect(library.checked, DateTime.parse(stamp));
      expect(calls.single.name, 'read_my_searches');
      expect(calls.single.params, {'expected_account': account});
      const payload = {'id': 'id', 'version': 1, 'active': false};
      await repo.searches(account, change: payload);
      expect(calls.last.name, 'change_my_search');
      expect(calls.last.params, {
        'expected_account': account,
        'payload': payload,
      });
      owner = 'b';
      await expectLater(repo.searches(account), throwsA(OfferFailure.session));
      await expectLater(
        repo.searches('b', change: payload),
        throwsA(OfferFailure.session),
      );
      expect(calls.length, 3);
    },
  );

  test(
    'Création et retrait confirmé envoient la bonne cible et la bonne session',
    () async {
      const draft = {'id': null, 'version': 0, 'title': 'Annonce privée'};
      final result = await repo.save(account, draft);
      expect(calls.single.params, {
        'expected_account': account,
        'payload': draft,
      });
      final marked = await repo.mark(
        account,
        result.offer.key,
        false,
        acceptLoss: true,
      );
      expect(marked.removed, isTrue);
      expect(calls.last.params, {
        'expected_account': account,
        'target': 'p',
        'personal': true,
        'wanted': false,
        'accept_loss': true,
      });
    },
  );

  test('Refus d’une autre identité avant et après la requête', () async {
    await expectLater(repo.load('b'), throwsA(OfferFailure.session));
    expect(calls, isEmpty);
    owner = 'b';
    await expectLater(repo.load(account), throwsA(OfferFailure.session));
  });
  test(
    'Procédure absente, conflit et session refusée restent distincts',
    () async {
      for (final entry in const {
        'PGRST202': OfferFailure.setup,
        'PT409': OfferFailure.conflict,
        '42501': OfferFailure.session,
      }.entries) {
        error = entry.key;
        await expectLater(repo.load(account), throwsA(entry.value));
      }
    },
  );
}
