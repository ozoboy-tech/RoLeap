import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:roleap/core/supabase/mobile_auth_store.dart';
import 'package:roleap/core/supabase/mobile_http_client.dart';
import 'package:roleap/core/supabase/roleap_supabase.dart';
import 'package:roleap/features/auth/data/supabase_auth_service.dart';
import 'package:roleap/features/auth/domain/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // L'authentification utilise ici le vrai SDK et un transport en mémoire.
  // Les adresses et valeurs sont fictives, aucun message ne peut sortir.
  final user = <String, dynamic>{
    'id': 'fictif',
    'email': 'test@example.com',
    'email_confirmed_at': '2026-01-01T00:00:00Z',
    'app_metadata': {'provider': 'email'},
  };
  final session = <String, dynamic>{
    'user': user,
    'access_token': 'jeton-de-test',
    'token_type': 'bearer',
    'refresh_token': 'renouvellement-fictif',
  };
  late SupabaseAuthService service;
  late MobileAuthStore store;
  late GoTrueClient auth;
  late List<http.Request> requests;
  bool deny = false;
  bool providers = false;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    requests = [];
    deny = false;
    providers = false;
    store = MobileAuthStore('dev');
    auth = GoTrueClient(
      url: 'https://example.invalid/auth/v1',
      asyncStorage: store,
      autoRefreshToken: false,
      httpClient: MockClient((request) async {
        requests.add(request);
        if (deny) {
          return http.Response(
            '{"code":"invalid_credentials","msg":"détail privé"}',
            400,
            headers: {
              'x-supabase-api-version': '2024-01-01',
              'content-type': 'application/json; charset=utf-8',
            },
          );
        }
        final response = switch (request.url.pathSegments.last) {
          'signup' || 'user' => user,
          'token' => session,
          _ => <String, dynamic>{},
        };
        return http.Response(
          jsonEncode(response),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    service = SupabaseAuthService(
      auth,
      store,
      () async => SupabaseAuthSettings(
        emailEnabled: true,
        googleEnabled: providers,
        appleEnabled: providers,
        signUpEnabled: true,
        emailConfirmationRequired: true,
      ),
      appleEnabled: true,
    );
  });
  tearDown(() async {
    await service.dispose();
    auth.dispose();
  });

  for (final provider in ProviderChoice.values) {
    test(
      'Connexion ${provider.label} avec PKCE sans accès aux messages',
      () async {
        providers = true;
        // Intercepter l'ouverture du navigateur. Aucune connexion extérieure.
        const channel = MethodChannel('plugins.flutter.io/url_launcher');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        Uri? launched;
        messenger.setMockMethodCallHandler(channel, (call) async {
          launched = Uri.parse(call.arguments['url'] as String);
          return true;
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
        await service.openProvider(provider);
        expect(launched?.host, 'example.invalid');
        final query = launched!.queryParameters;
        expect(query['provider'], provider.name);
        expect(query['redirect_to'], authCallback);
        expect(query['flow_type'], 'pkce');
        expect(query['code_challenge'], isNotEmpty);
        expect(query['scopes'], isNull);
        expect(await store.purpose(), provider.name);
        expect(await store.readRefreshToken(), isNull);
        await service.cancelLink();
        expect(await store.purpose(), isNull);
        await expectLater(
          service.exchange('annulé'),
          throwsA(AccessError.invalidLink),
        );
        expect(requests, isEmpty);
      },
    );
  }

  test(
    'Inscription, renvoi PKCE, échange confirmé et suppression du jeton',
    () async {
      expect(await service.register('test@example.com', 'mot-de-test'), isNull);
      expect(requests.single.url.queryParameters['redirect_to'], authCallback);
      expect(await store.purpose(), 'registration');
      expect(await store.readRefreshToken(), isNull);
      final first = jsonDecode(requests.single.body)['code_challenge'];
      expect(first, isNotEmpty);
      await service.sendLink('test@example.com', registration: true);
      expect(requests.last.url.path, endsWith('/resend'));
      expect(jsonDecode(requests.last.body)['code_challenge'], isNot(first));
      final result = await service.exchange('code-de-test');
      expect(result.recovery, isFalse);
      expect(result.account.email, 'test@example.com');
      expect(requests.last.url.queryParameters['grant_type'], 'pkce');
      expect(jsonDecode(requests.last.body)['code_verifier'], isNotEmpty);
      expect(await store.purpose(), isNull);
      expect(await store.readRefreshToken(), session['refresh_token']);
      expect(await MobileAuthStore('test').readRefreshToken(), isNull);
      await service.logout();
      expect(await store.readRefreshToken(), isNull);
      expect(auth.currentSession, isNull);
      expect(requests.last.url.queryParameters['scope'], 'local');
    },
  );

  test(
    'Le SDK reconnaît la récupération à froid sans enregistrer sa session',
    () async {
      await service.sendLink('test@example.com', registration: false);
      expect(requests.single.url.queryParameters['redirect_to'], authCallback);
      expect(await MobileAuthStore('dev').purpose(), 'recovery');
      final result = await service.exchange('code-de-test');
      expect(result.recovery, isTrue);
      expect(await store.readRefreshToken(), isNull);
      await service.changePassword('mot-fictif-modifié');
      expect(requests.last.method, 'PUT');
      expect(requests.last.url.path, endsWith('/user'));
      await service.logout();
      await expectLater(
        service.changePassword('autre-valeur'),
        throwsA(AccessError.expired),
      );
      await expectLater(
        service.exchange('code-de-test'),
        throwsA(AccessError.invalidLink),
      );
    },
  );

  test(
    'Un accès normal ne permet pas d’utiliser le formulaire de récupération',
    () async {
      final result = await service.login('test@example.com', 'mot-de-test');
      expect(result.providers, ['email']);
      expect(await store.readRefreshToken(), session['refresh_token']);
      await expectLater(
        service.changePassword('autre-valeur'),
        throwsA(AccessError.expired),
      );
      expect(requests, hasLength(1));
    },
  );

  test('Restauration confirmée par le serveur et rotation locale', () async {
    await store.saveRefreshToken('ancienne-valeur');
    expect((await service.restore())?.email, 'test@example.com');
    expect(requests.single.url.queryParameters['grant_type'], 'refresh_token');
    expect(await store.readRefreshToken(), session['refresh_token']);
  });

  test('Jeton révoqué et lien annulé ne donnent aucun accès', () async {
    deny = true;
    await store.saveRefreshToken('valeur-révoquée');
    expect(await service.restore(), isNull);
    expect(await store.readRefreshToken(), isNull);
    await service.cancelLink();
    await expectLater(
      service.exchange('autre-code'),
      throwsA(AccessError.invalidLink),
    );
    expect(requests, hasLength(1));
  });

  test('Le message brut du serveur ne sort jamais du service', () async {
    deny = true;
    await expectLater(
      service.login('test@example.com', 'invalide'),
      throwsA(isA<AccessError>()),
    );
    expect(
      SupabaseAuthService.describeError(
        const AuthException('privé', code: 'invalid_credentials'),
      ),
      AccessError.credentials,
    );
    expect(
      SupabaseAuthService.describeError(
        const AuthException('privé', statusCode: '429'),
      ),
      AccessError.rateLimit,
    );
    expect(await store.readRefreshToken(), isNull);
  });

  test('Un fournisseur inactif n’ouvre aucun navigateur', () async {
    await expectLater(
      service.openProvider(ProviderChoice.apple),
      throwsA(AccessError.unavailable),
    );
    expect(requests, isEmpty);
    expect(await store.purpose(), isNull);
  });

  test(
    'Le transport refuse les autres hôtes et HTTP avant toute requête',
    () async {
      final client = MobileHttpClient('example.invalid');
      addTearDown(client.close);
      for (final url in [
        'https://autre.invalid',
        'http://example.invalid',
        'https://example.invalid:8080',
        'https://user@example.invalid',
      ]) {
        await expectLater(
          client.get(Uri.parse(url)),
          throwsA(isA<http.ClientException>()),
        );
      }
    },
  );
}
