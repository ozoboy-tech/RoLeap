import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';

import 'app/config/supabase_config.dart';
import 'app/theme/roleap_theme.dart';
import 'core/supabase/roleap_supabase.dart';
import 'main.dart' as application;
import 'shared/widgets/roleap_background.dart';
import 'shared/widgets/roleap_primary_button.dart';

/// Point d'entrée réservé aux vérifications Supabase.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Aucune exposition du diagnostic dans une version distribuée.
  if (!kDebugMode) {
    await application.main();
    return;
  }

  runApp(const SupabaseDiagnosticApp());
}

/// ============================================================
/// APPLICATION DE DIAGNOSTIC
/// ============================================================

class SupabaseDiagnosticApp extends StatelessWidget {
  const SupabaseDiagnosticApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'RoLeap — Diagnostic',

      debugShowCheckedModeBanner: false,

      theme: RoLeapTheme.light,
      darkTheme: RoLeapTheme.dark,

      themeMode: ThemeMode.system,
      themeAnimationStyle: AnimationStyle.noAnimation,

      home: const SupabaseDiagnosticScreen(),
    );
  }
}

/// ============================================================
/// ÉCRAN DE CONTRÔLE
/// ============================================================

class SupabaseDiagnosticScreen extends StatefulWidget {
  const SupabaseDiagnosticScreen({super.key});

  @override
  State<SupabaseDiagnosticScreen> createState() {
    return _SupabaseDiagnosticScreenState();
  }
}

class _SupabaseDiagnosticScreenState extends State<SupabaseDiagnosticScreen> {
  SupabaseConfig? _config;

  SupabaseAuthSettings? _settings;

  String? _error;

  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _readConfig();
  }

  Future<void> _readConfig() async {
    // Lire uniquement la configuration locale.
    // Aucun contact réseau pendant l'ouverture de l'écran.
    try {
      final config = await SupabaseConfig.load();
      if (mounted) setState(() => _config = config);
    } on FormatException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Configuration de lancement indisponible.');
      }
    }
  }

  // ==========================================================
  // 1. DÉCLENCHEMENT MANUEL DU DIAGNOSTIC
  // ==========================================================

  Future<void> _connect() async {
    final config = _config;

    // Bloquer les appels multiples.
    if (_loading || config == null) {
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
      _settings = null;
    });

    try {
      final result = await RoLeapSupabase.connect(config);

      if (!mounted) {
        return;
      }

      setState(() {
        _settings = result;
      });
    } on SupabaseConnectionException catch (error) {
      if (!mounted) {
        return;
      }

      setState(() {
        _error = error.message;
      });
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  // Afficher une valeur compréhensible sans exposer
  // le contenu de la réponse brute du serveur.
  String _status(bool? value) {
    return switch (value) {
      true => 'Oui',
      false => 'Non',
      null => 'Non indiqué',
    };
  }

  // ==========================================================
  // 2. INTERFACE
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    final dark = theme.brightness == Brightness.dark;

    final config = _config;
    final settings = _settings;

    final connected = settings != null;

    final successColor = dark
        ? const Color(0xFF69DEB9)
        : const Color(0xFF08785B);

    final iconColor = _error != null
        ? colors.error
        : connected
        ? successColor
        : colors.primary;

    return Scaffold(
      body: RoLeapBackground(
        lightOpacity: 0.26,
        darkOpacity: 0.24,

        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 35, 24, 36),

            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),

                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,

                  children: [
                    // Logo officiel déjà intégré.
                    Center(
                      child: Image.asset(
                        dark
                            ? 'assets/roleap/horizontal_sombre.png'
                            : 'assets/roleap/horizontal_clair.png',

                        width: 150,
                        height: 40,
                        fit: BoxFit.contain,
                        semanticLabel: 'RoLeap',
                      ),
                    ),

                    const SizedBox(height: 38),

                    // Icône d'état statique.
                    Center(
                      child: Container(
                        width: 86,
                        height: 86,

                        decoration: BoxDecoration(
                          shape: BoxShape.circle,

                          color: iconColor.withValues(alpha: 0.12),
                        ),

                        child: Icon(
                          _error != null
                              ? Icons.cloud_off_outlined
                              : connected
                              ? Icons.cloud_done_outlined
                              : Icons.cloud_outlined,

                          size: 42,
                          color: iconColor,
                        ),
                      ),
                    ),

                    const SizedBox(height: 23),

                    Text(
                      'Connexion Supabase',
                      textAlign: TextAlign.center,

                      style: theme.textTheme.headlineLarge?.copyWith(
                        fontSize: 29,
                        height: 1.2,
                      ),
                    ),

                    const SizedBox(height: 10),

                    Text(
                      'Environnement de développement RoLeap',
                      textAlign: TextAlign.center,

                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),

                    const SizedBox(height: 28),

                    // ----------------------------------------
                    // CONFIGURATION LOCALE
                    // ----------------------------------------
                    if (config != null)
                      _DiagnosticCard(
                        children: [
                          _DiagnosticRow(
                            label: 'Projet',
                            value: config.projectName,
                          ),

                          const Divider(),

                          _DiagnosticRow(
                            label: 'Environnement',
                            value: config.environmentLabel,
                          ),

                          const Divider(),

                          const _DiagnosticRow(
                            label: 'Configuration locale',
                            value: 'Valide',
                          ),
                        ],
                      ),

                    const SizedBox(height: 18),

                    // ----------------------------------------
                    // RÉSULTAT DU CONTRÔLE
                    // ----------------------------------------
                    if (settings != null) ...[
                      Semantics(
                        liveRegion: true,

                        child: Text(
                          'Connexion établie',
                          textAlign: TextAlign.center,

                          style: TextStyle(
                            color: successColor,
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      _DiagnosticCard(
                        children: [
                          const _DiagnosticRow(
                            label: 'Service Auth',
                            value: 'Accessible',
                          ),

                          const Divider(),

                          _DiagnosticRow(
                            label: 'Connexion par e-mail',
                            value: _status(settings.emailEnabled),
                          ),

                          const Divider(),

                          _DiagnosticRow(
                            label: 'Inscriptions autorisées',
                            value: _status(settings.signUpEnabled),
                          ),

                          const Divider(),

                          _DiagnosticRow(
                            label: 'Confirmation e-mail requise',
                            value: _status(settings.emailConfirmationRequired),
                          ),

                          const Divider(),

                          _DiagnosticRow(
                            label: 'Google activé',
                            value: _status(settings.googleEnabled),
                          ),

                          const Divider(),

                          _DiagnosticRow(
                            label: 'Apple activé',
                            value: _status(settings.appleEnabled),
                          ),

                          const Divider(),

                          const _DiagnosticRow(
                            label: 'Session utilisateur',
                            value: 'Aucune',
                          ),
                        ],
                      ),
                    ],

                    // Afficher une erreur compréhensible.
                    if (_error != null)
                      Semantics(
                        liveRegion: true,

                        child: Container(
                          padding: const EdgeInsets.all(18),

                          decoration: BoxDecoration(
                            color: colors.error.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(16),
                          ),

                          child: Text(
                            _error!,
                            textAlign: TextAlign.center,

                            style: TextStyle(
                              color: colors.error,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),

                    const SizedBox(height: 24),

                    // ----------------------------------------
                    // ACTION MANUELLE
                    // ----------------------------------------
                    if (config != null)
                      if (_loading)
                        const SizedBox(
                          height: 56,

                          child: Center(
                            child: Text(
                              'Vérification en cours…',
                              textAlign: TextAlign.center,
                            ),
                          ),
                        )
                      else
                        RoLeapPrimaryButton(
                          label: connected
                              ? 'Vérifier à nouveau'
                              : 'Tester la connexion',

                          onPressed: _connect,
                        ),

                    const SizedBox(height: 18),

                    Text(
                      'Diagnostic en lecture seule. '
                      'Aucun compte créé et aucun e-mail envoyé.',

                      textAlign: TextAlign.center,

                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// ============================================================
/// CARTE DE DIAGNOSTIC
/// ============================================================

class _DiagnosticCard extends StatelessWidget {
  const _DiagnosticCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),

      decoration: BoxDecoration(
        color: colors.surfaceContainerLow.withValues(alpha: 0.88),

        borderRadius: BorderRadius.circular(20),

        border: Border.all(color: colors.outlineVariant),
      ),

      child: Column(children: children),
    );
  }
}

/// ============================================================
/// LIGNE D'INFORMATION
/// ============================================================

class _DiagnosticRow extends StatelessWidget {
  const _DiagnosticRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),

      child: Row(
        children: [
          Expanded(
            flex: 3,

            child: Text(
              label,

              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: 14.5,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),

          const SizedBox(width: 10),

          Flexible(
            flex: 2,

            child: Align(
              alignment: Alignment.centerRight,

              child: Text(
                value,
                textAlign: TextAlign.right,

                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
