import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../app/config/supabase_config.dart';

/// ============================================================
/// RÉSULTAT DU CONTRÔLE SUPABASE
/// ============================================================

final class SupabaseAuthSettings {
  const SupabaseAuthSettings({
    required this.emailEnabled,
    required this.googleEnabled,
    required this.appleEnabled,
    required this.signUpEnabled,
    required this.emailConfirmationRequired,
  });

  // Une valeur absente reste inconnue.
  // On évite de transformer une information manquante
  // en fausse confirmation de disponibilité.
  final bool? emailEnabled;
  final bool? googleEnabled;
  final bool? appleEnabled;

  final bool? signUpEnabled;
  final bool? emailConfirmationRequired;

  // ==========================================================
  // CONVERSION DE LA RÉPONSE DU SERVEUR
  // ==========================================================

  factory SupabaseAuthSettings.fromJson(Object? data) {
    if (data is! Map<String, dynamic>) {
      throw const FormatException('Réponse Supabase invalide.');
    }

    final external = data['external'];

    if (external is! Map<String, dynamic>) {
      throw const FormatException(
        'Paramètres d’authentification indisponibles.',
      );
    }

    // Lire uniquement les booléens attendus.
    bool? readBool(Object? value) {
      return value is bool ? value : null;
    }

    final disableSignUp = readBool(data['disable_signup']);

    final autoConfirm = readBool(data['mailer_autoconfirm']);

    return SupabaseAuthSettings(
      emailEnabled: readBool(external['email']),
      googleEnabled: readBool(external['google']),
      appleEnabled: readBool(external['apple']),

      signUpEnabled: disableSignUp == null ? null : !disableSignUp,

      emailConfirmationRequired: autoConfirm == null ? null : !autoConfirm,
    );
  }
}

/// ============================================================
/// ERREURS CONTRÔLÉES
/// ============================================================

/// Ces erreurs possèdent uniquement des messages publics.
///
/// Aucune clé, réponse brute du serveur ou information
/// personnelle ne doit apparaître dans l'interface.
final class SupabaseConnectionException implements Exception {
  const SupabaseConnectionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// ============================================================
/// SERVICE CENTRAL SUPABASE
/// ============================================================

abstract final class RoLeapSupabase {
  // Limiter le temps d'attente sur les réseaux instables.
  static const Duration _timeout = Duration(seconds: 15);

  // Empêcher une seconde initialisation avec un autre projet.
  static String? _initializedProject;

  // ==========================================================
  // 1. VÉRIFIER LA CONNEXION
  // ==========================================================

  static Future<SupabaseAuthSettings> connect(SupabaseConfig config) async {
    // Ce diagnostic est réservé au développement.
    if (!kDebugMode) {
      throw const SupabaseConnectionException(
        'Diagnostic indisponible dans cette version.',
      );
    }

    if (_initializedProject != null &&
        _initializedProject != config.projectRef) {
      throw const SupabaseConnectionException(
        'Redémarrez l’application pour changer de projet.',
      );
    }

    try {
      // Vérifier que le serveur répond réellement
      // avant d'annoncer une connexion réussie.
      final settings = await readAuthSettings(config);

      // Initialiser ensuite le SDK officiel.
      if (_initializedProject == null) {
        await Supabase.initialize(
          url: config.url,
          publishableKey: config.publishableKey,

          // Éviter les journaux détaillés du SDK.
          debug: false,

          authOptions: const FlutterAuthClientOptions(
            // Aucune session persistante pendant cette étape.
            persistSession: false,

            // Aucun renouvellement automatique de jeton.
            autoRefreshToken: false,

            // Ne pas traiter les liens d'authentification
            // tant que leur vérification n'est pas intégrée.
            detectSessionInUri: false,
          ),
        );

        _initializedProject = config.projectRef;
      }

      // Aucune session utilisateur n'est attendue
      // pendant ce diagnostic.
      if (Supabase.instance.client.auth.currentSession != null) {
        throw const SupabaseConnectionException(
          'Une session inattendue a été détectée.',
        );
      }

      return settings;
    } on SupabaseConnectionException {
      rethrow;
    } on TimeoutException {
      throw const SupabaseConnectionException(
        'Le serveur met trop de temps à répondre.',
      );
    } on SocketException {
      throw const SupabaseConnectionException('Connexion réseau indisponible.');
    } on HandshakeException {
      throw const SupabaseConnectionException(
        'Impossible de vérifier la connexion sécurisée.',
      );
    } on FormatException {
      throw const SupabaseConnectionException(
        'Réponse du serveur non reconnue.',
      );
    } catch (_) {
      // Ne pas exposer le contenu d'une exception technique.
      throw const SupabaseConnectionException(
        'Impossible d’initialiser Supabase.',
      );
    }
  }

  // ==========================================================
  // 2. LECTURE DES PARAMÈTRES PUBLICS AUTH
  // ==========================================================

  // Utilisé également avant l'ouverture du navigateur, pour éviter
  // de diriger l'utilisateur vers un fournisseur désactivé.
  static Future<SupabaseAuthSettings> readAuthSettings(
    SupabaseConfig config,
  ) async {
    final client = HttpClient()..connectionTimeout = _timeout;

    try {
      return await _requestSettings(client, config).timeout(_timeout);
    } finally {
      // Fermer le client même en cas d'erreur réseau.
      client.close(force: true);
    }
  }

  static Future<SupabaseAuthSettings> _requestSettings(
    HttpClient client,
    SupabaseConfig config,
  ) async {
    // Requête GET en lecture seule.
    // Aucun compte et aucune donnée métier ne sont créés.
    final request = await client.getUrl(config.authSettingsUri);

    // Empêcher une redirection vers une autre destination.
    request.followRedirects = false;

    request.headers.set('apikey', config.publishableKey);

    request.headers.set(HttpHeaders.acceptHeader, 'application/json');

    final response = await request.close();

    // Refus de la clé ou de l'accès au projet.
    if (response.statusCode == 401 || response.statusCode == 403) {
      throw const SupabaseConnectionException(
        'Le projet a refusé la clé publiable. '
        'Vérifiez la configuration locale.',
      );
    }

    // Limitation temporaire de requêtes.
    if (response.statusCode == 429) {
      throw const SupabaseConnectionException(
        'Trop de tentatives. Réessayez plus tard.',
      );
    }

    // Seule une réponse HTTP 200 est acceptée.
    if (response.statusCode != HttpStatus.ok) {
      throw SupabaseConnectionException(
        'Supabase indisponible. Code HTTP '
        '${response.statusCode}.',
      );
    }

    // Limiter la quantité de données lues pour ce diagnostic.
    const maximumBytes = 128 * 1024;

    final bytes = <int>[];

    await for (final chunk in response) {
      if (bytes.length + chunk.length > maximumBytes) {
        throw const SupabaseConnectionException(
          'Réponse du serveur trop volumineuse.',
        );
      }

      bytes.addAll(chunk);
    }

    // Lire la réponse uniquement en mémoire.
    final decoded = jsonDecode(utf8.decode(bytes));

    return SupabaseAuthSettings.fromJson(decoded);
  }
}
