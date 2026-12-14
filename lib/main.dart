import 'package:material_ui/material_ui.dart';

import 'app/theme/roleap_theme.dart';
import 'features/auth/presentation/welcome_screen.dart';

// ============================================================
// 1. POINT D'ENTRÉE DE ROLEAP
// ============================================================

/// Démarrer l'application.
void main() {
  runApp(const RoLeapApp());
}

// ============================================================
// 2. APPLICATION PRINCIPALE
// ============================================================

/// Configuration générale de RoLeap.
///
/// La prévisualisation temporaire de l'étape 14.2
/// est remplacée par le premier écran du parcours d'accès.
class RoLeapApp extends StatelessWidget {
  const RoLeapApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // Nom officiel de l'application.
      title: 'RoLeap',

      // Masquer le bandeau DEBUG.
      debugShowCheckedModeBanner: false,

      // Conserver les deux thèmes validés à l'étape 14.2.
      theme: RoLeapTheme.light,
      darkTheme: RoLeapTheme.dark,

      // Suivre automatiquement le thème du téléphone.
      themeMode: ThemeMode.system,

      // Conserver le changement immédiat de thème.
      themeAnimationStyle: AnimationStyle.noAnimation,

      // Premier écran du module Accès.
      // La gestion des sessions sera intégrée ultérieurement.
      home: const WelcomeScreen(),
    );
  }
}