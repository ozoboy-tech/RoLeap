import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roleap/app/config/supabase_config.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('roleap/dev-config');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final reference = List.filled(20, 'a').join();
  final fakeKey = 'sb_publishable_${List.filled(24, 'x').join()}';
  late Map<String, String> response;
  late int reads;

  setUp(() {
    reads = 0;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    response = {'target': 'dev:$reference', 'publishableKey': fakeKey};
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'read');
      reads++;
      return response;
    });
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    debugDefaultTargetPlatformOverride = null;
  });

  // Le même fichier de tests sert également à contrôler une compilation
  // avec une cible TEST explicite, valide ou incomplète.
  const explicit =
      bool.hasEnvironment('ROLEAP_ENV') ||
      bool.hasEnvironment('SUPABASE_PROJECT_REF') ||
      bool.hasEnvironment('SUPABASE_PUBLISHABLE_KEY') ||
      bool.hasEnvironment('ROLEAP_TARGET');

  if (explicit) {
    test('Les paramètres de Flutter excluent toute lecture locale', () async {
      SupabaseConfig? expected;
      try {
        expected = SupabaseConfig.fromEnvironment();
      } on FormatException {
        // Un seul paramètre absent doit bloquer le lancement.
      }
      if (expected == null) {
        await expectLater(SupabaseConfig.load(), throwsFormatException);
      } else {
        final config = await SupabaseConfig.load();
        expect(config.environment, expected.environment);
        expect(config.projectRef == expected.projectRef, isTrue);
      }
      expect(reads, 0);
    });
    return;
  }

  test(
    'Flutter sans arguments utilise la cible Android de développement',
    () async {
      final config = await SupabaseConfig.load();
      expect(config.isDevelopment, isTrue);
      expect(config.projectRef, reference);
      expect(config.toString(), isNot(contains(fakeKey)));
      expect(reads, 1);
    },
  );

  test(
    'Android refuse une cible TEST ou un projet mal formé sur le canal local',
    () async {
      for (final target in ['test:$reference', 'dev:invalide', '']) {
        response['target'] = target;
        await expectLater(SupabaseConfig.load(), throwsFormatException);
      }
    },
  );

  test('Aucune clé invalide ou absente ne permet le démarrage', () async {
    response['publishableKey'] = 'refusée';
    await expectLater(SupabaseConfig.load(), throwsFormatException);
    response.remove('publishableKey');
    await expectLater(SupabaseConfig.load(), throwsFormatException);
  });

  test('Sans autorisation locale, aucun projet de secours', () async {
    messenger.setMockMethodCallHandler(channel, null);
    await expectLater(
      SupabaseConfig.load(),
      throwsA(isA<MissingPluginException>()),
    );
  });

  test('Le canal de développement Android ne s’ouvre pas sur iOS', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    await expectLater(SupabaseConfig.load(), throwsFormatException);
    expect(reads, 0);
  });
}
