import 'package:flutter_test/flutter_test.dart';

import 'package:roleap/app/config/supabase_config.dart';
import 'package:roleap/core/supabase/roleap_supabase.dart';

void main() {
  // Toutes les données de cette suite de tests sont fictives.
  // Aucun fichier de configuration réel n'est chargé.
  // Aucun appel réseau n'est effectué.

  final reference = List.filled(20, 'a').join();

  // Construire une valeur fictive respectant uniquement
  // la structure attendue par notre validateur local.
  final fakeKey = 'sb_publishable_${List.filled(32, 'x').join()}';

  SupabaseConfig createConfig({
    String environment = 'dev',
    String? projectRef,
    String? key,
    String? target,
  }) {
    return SupabaseConfig.validate(
      environment: environment,
      projectRef: projectRef ?? reference,
      publishableKey: key ?? fakeKey,
      expectedTarget: target ?? '$environment:$reference',
    );
  }

  group('Configuration Supabase', () {
    // TEST 9
    test('Accepter une configuration DEV valide', () {
      final config = createConfig();

      expect(config.isDevelopment, isTrue);
      expect(config.isTesting, isFalse);
      expect(config.projectName, 'roleap-dev');

      expect(config.authSettingsUri.scheme, 'https');

      expect(config.authSettingsUri.path, '/auth/v1/settings');
    });

    // TEST 10
    test('Accepter une configuration TEST valide', () {
      final config = createConfig(environment: 'test');

      expect(config.isTesting, isTrue);
      expect(config.isDevelopment, isFalse);
      expect(config.projectName, 'roleap-test');
    });

    // TEST 11
    test('Refuser un environnement inconnu', () {
      expect(() => createConfig(environment: 'inconnu'), throwsFormatException);
    });

    // TEST 12
    test('Empêcher une inversion DEV et TEST', () {
      expect(
        () => createConfig(environment: 'dev', target: 'test:$reference'),
        throwsFormatException,
      );
    });

    // TEST 13
    test('Refuser une référence de projet invalide', () {
      expect(
        () => createConfig(projectRef: 'reference-invalide'),
        throwsFormatException,
      );
    });

    // TEST 14
    test('Refuser les clés absentes ou non publiables', () {
      expect(() => createConfig(key: ''), throwsFormatException);

      expect(
        () => createConfig(key: 'valeur-fictive-invalide'),
        throwsFormatException,
      );

      final config = createConfig();

      // La représentation textuelle ne contient pas la clé.
      expect(config.toString(), isNot(contains(fakeKey)));
    });
  });

  group('Paramètres Supabase Auth', () {
    // TEST 15
    test('Interpréter les paramètres publics du serveur', () {
      final settings = SupabaseAuthSettings.fromJson({
        'disable_signup': false,
        'mailer_autoconfirm': false,

        'external': <String, dynamic>{
          'email': true,
          'google': false,
          'apple': false,
        },
      });

      expect(settings.emailEnabled, isTrue);
      expect(settings.signUpEnabled, isTrue);
      expect(settings.emailConfirmationRequired, isTrue);

      expect(settings.googleEnabled, isFalse);
      expect(settings.appleEnabled, isFalse);
    });

    // TEST 16
    test('Refuser une réponse serveur incorrecte', () {
      expect(() => SupabaseAuthSettings.fromJson(null), throwsFormatException);

      expect(
        () => SupabaseAuthSettings.fromJson({'external': 'format incorrect'}),
        throwsFormatException,
      );

      // Une information absente reste inconnue.
      final settings = SupabaseAuthSettings.fromJson({
        'external': <String, dynamic>{},
      });

      expect(settings.googleEnabled, isNull);
      expect(settings.signUpEnabled, isNull);
    });
  });
}
