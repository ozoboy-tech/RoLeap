import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

// ============================================================
// CONFIGURATION DES ENVIRONNEMENTS SUPABASE
// ============================================================
//
// Cette classe centralise les paramètres nécessaires
// à l'initialisation du client Supabase.
//
// Les valeurs sont fournies par Flutter ou par le build Android
// de développement explicitement autorisé sur ce poste.
// Elles ne sont pas écrites directement dans le code source.

enum RoLeapEnvironment { development, testing }

final class SupabaseConfig {
  // Constructeur privé pour empêcher la création
  // d'une configuration qui n'a pas été vérifiée.
  const SupabaseConfig._({
    required this.environment,
    required this.projectRef,
    required this.publishableKey,
  });

  final RoLeapEnvironment environment;

  // Référence publique du projet Supabase.
  final String projectRef;

  // Seule une clé publiable est acceptée.
  final String publishableKey;

  // ==========================================================
  // 1. LECTURE DE LA CONFIGURATION FOURNIE PAR FLUTTER
  // ==========================================================

  /// Une cible passée à Flutter reste prioritaire, y compris si elle
  /// est erronée. Une faute dans TEST ne doit jamais ouvrir DEV.
  static Future<SupabaseConfig> load() async {
    const explicit =
        bool.hasEnvironment('ROLEAP_ENV') ||
        bool.hasEnvironment('SUPABASE_PROJECT_REF') ||
        bool.hasEnvironment('SUPABASE_PUBLISHABLE_KEY') ||
        bool.hasEnvironment('ROLEAP_TARGET');

    if (explicit ||
        !kDebugMode ||
        kIsWeb ||
        defaultTargetPlatform != TargetPlatform.android) {
      return SupabaseConfig.fromEnvironment();
    }

    // Un lancement Android sans arguments peut utiliser la configuration
    // locale vérifiée à la compilation. Aucun accès au disque du téléphone.
    const channel = MethodChannel('roleap/dev-config');
    final values = await channel.invokeMapMethod<String, String>('read');
    final target = values?['target'] ?? '';
    return SupabaseConfig.validate(
      environment: 'dev',
      projectRef: target.startsWith('dev:') ? target.substring(4) : '',
      publishableKey: values?['publishableKey'] ?? '',
      expectedTarget: target,
    );
  }

  factory SupabaseConfig.fromEnvironment() {
    // Valeurs provenant du fichier JSON local.
    const environment = String.fromEnvironment('ROLEAP_ENV');

    const projectRef = String.fromEnvironment('SUPABASE_PROJECT_REF');

    const publishableKey = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

    // Valeur fournie séparément dans la commande de lancement.
    // Elle permet de détecter une inversion des fichiers DEV/TEST.
    const expectedTarget = String.fromEnvironment('ROLEAP_TARGET');

    return SupabaseConfig.validate(
      environment: environment,
      projectRef: projectRef,
      publishableKey: publishableKey,
      expectedTarget: expectedTarget,
    );
  }

  // ==========================================================
  // 2. VALIDATION DES PARAMÈTRES
  // ==========================================================

  factory SupabaseConfig.validate({
    required String environment,
    required String projectRef,
    required String publishableKey,
    required String expectedTarget,
  }) {
    // Refuser un environnement inconnu ou manquant.
    // Aucun basculement automatique vers un serveur réel.
    final selectedEnvironment = switch (environment) {
      'dev' => RoLeapEnvironment.development,
      'test' => RoLeapEnvironment.testing,

      _ => throw const FormatException('Environnement absent ou invalide.'),
    };

    // Une référence de projet hébergé doit être composée
    // uniquement des caractères attendus.
    //
    // Cela empêche notamment d'utiliser une adresse arbitraire
    // à la place de la référence Supabase.
    final validReference = RegExp(r'^[a-z0-9]{20}$');

    if (projectRef.length != 20 || !validReference.hasMatch(projectRef)) {
      throw const FormatException('Référence du projet Supabase invalide.');
    }

    // Vérifier que le projet correspond exactement
    // à la cible demandée lors du lancement.
    if (expectedTarget != '$environment:$projectRef') {
      throw const FormatException(
        'Le projet sélectionné ne correspond pas '
        'à l’environnement demandé.',
      );
    }

    // Refuser les configurations sans clé.
    if (publishableKey.isEmpty) {
      throw const FormatException('Clé publiable Supabase manquante.');
    }

    // Autoriser exclusivement le format des clés publiables.
    // Les clés privilégiées et les anciens JWT sont refusés.
    final validKey = RegExp(r'^sb_publishable_[A-Za-z0-9_-]{16,}$');

    if (publishableKey != publishableKey.trim() ||
        !validKey.hasMatch(publishableKey)) {
      throw const FormatException(
        'La configuration doit contenir une clé publiable valide.',
      );
    }

    return SupabaseConfig._(
      environment: selectedEnvironment,
      projectRef: projectRef,
      publishableKey: publishableKey,
    );
  }

  // ==========================================================
  // 3. ADRESSES DU PROJET
  // ==========================================================

  // Construire l'adresse uniquement à partir
  // de la référence précédemment validée.
  String get host => '$projectRef.supabase.co';

  String get url => 'https://$host';

  // Point de lecture des paramètres publics d'authentification.
  Uri get authSettingsUri {
    return Uri.https(host, '/auth/v1/settings');
  }

  // ==========================================================
  // 4. INFORMATIONS AFFICHABLES
  // ==========================================================

  String get projectName => switch (environment) {
    RoLeapEnvironment.development => 'roleap-dev',
    RoLeapEnvironment.testing => 'roleap-test',
  };

  String get environmentLabel => switch (environment) {
    RoLeapEnvironment.development => 'Développement',
    RoLeapEnvironment.testing => 'Test',
  };

  bool get isDevelopment {
    return environment == RoLeapEnvironment.development;
  }

  bool get isTesting {
    return environment == RoLeapEnvironment.testing;
  }

  // Ne jamais afficher la clé dans les représentations
  // textuelles de cet objet.
  @override
  String toString() {
    return 'SupabaseConfig($projectName)';
  }
}
