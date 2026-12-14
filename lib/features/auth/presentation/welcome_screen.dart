import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/roleap_background.dart';
import 'widgets/welcome_actions.dart';
import 'widgets/welcome_illustration.dart';

/// Premier écran du parcours d'accès à RoLeap.
///
/// Référence graphique : lot 02, vue 01.
/// Direction artistique G.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    final bool isDark = theme.brightness == Brightness.dark;

    // Sélection automatique du logo officiel.
    final String logo = isDark
        ? 'assets/roleap/horizontal_sombre.png'
        : 'assets/roleap/horizontal_clair.png';

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Adapter les icônes système au thème du téléphone.
      value: isDark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,

      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,

        // ====================================================
        // 1. FOND GRAPHIQUE OFFICIEL
        // ====================================================

        body: RoLeapBackground(
          // Valeurs exactes relevées dans les maquettes
          // Bienvenue en mode clair et sombre.
          lightOpacity: 0.43,
          darkOpacity: 0.39,

          child: SafeArea(
            // Le fond s'étend jusqu'aux bords du téléphone.
            // Seul le contenu est protégé des encoches.
            minimum: const EdgeInsets.only(top: 63),

            child: SingleChildScrollView(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: 430,
                  ),

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,

                    children: [
                      // ========================================
                      // 2. LOGO OFFICIEL
                      // ========================================

                      Center(
                        child: Image.asset(
                          logo,
                          width: 164,
                          height: 44,
                          fit: BoxFit.contain,
                          semanticLabel: 'RoLeap',
                        ),
                      ),

                      const SizedBox(height: 3),

                      // ========================================
                      // 3. ILLUSTRATION PRINCIPALE
                      // ========================================

                      // Conserver l'illustration validée
                      // pendant le bloc précédent.
                      const WelcomeIllustration(),

                      // ========================================
                      // 4. SIGNATURE ET DESCRIPTION
                      // ========================================

                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 24,
                        ),

                        child: _WelcomeMessage(),
                      ),

                      // ========================================
// 5. ACTIONS D'INSCRIPTION ET DE CONNEXION
// ========================================

// Conserver l'espacement prévu entre la
// description et le bouton principal.
                      const SizedBox(height: 48),

// Les deux boutons utilisent les mêmes
// marges horizontales que la maquette.
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 24,
                        ),

                        child: WelcomeActions(),
                      ),

// Conserver un espace confortable avant
// la zone de navigation du téléphone.
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// TEXTES DE BIENVENUE
// ============================================================

/// Signature de marque et présentation de RoLeap.
///
/// Les textes restent de véritables composants Flutter.
/// Ils pourront ainsi respecter les préférences de lecture
/// et être traduits dans les futures versions.
class _WelcomeMessage extends StatelessWidget {
  const _WelcomeMessage();

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    final TextTheme text = theme.textTheme;

    final bool isDark = theme.brightness == Brightness.dark;

    // Couleurs spécifiques de la maquette Bienvenue.
    final Color titleColor = isDark
        ? const Color(0xFFFAFAFF)
        : const Color(0xFF101128);

    final Color accentColor = isDark
        ? const Color(0xFFB9BFFF)
        : const Color(0xFF483DD6);

    final Color descriptionColor = isDark
        ? const Color(0xFFC9CBE6)
        : const Color(0xFF545572);

    return LayoutBuilder(
      builder: (context, constraints) {
        // La maquette utilise un titre de 36,2 pixels logiques.
        //
        // Adapter légèrement cette taille sur les téléphones
        // étroits pour limiter les retours à la ligne imprévus.
        //
        // Les préférences d'agrandissement du texte du système
        // restent entièrement actives.
        final double titleSize = (constraints.maxWidth / 9.3)
            .clamp(26.0, 36.2)
            .toDouble();

        return Column(
          children: [
            // ==================================================
            // 1. SIGNATURE OFFICIELLE
            // ==================================================

            // Indiquer aux lecteurs d'écran qu'il s'agit
            // du titre principal de la page.
            Semantics(
              header: true,

              child: Text.rich(
                TextSpan(
                  children: [
                    // Première ligne de la signature.
                    const TextSpan(
                      text: 'Trouvez votre place.\n',
                    ),

                    // Deuxième ligne mise en valeur
                    // avec la couleur d'accent de RoLeap.
                    TextSpan(
                      text: 'Osez la suite.',

                      style: TextStyle(
                        color: accentColor,
                      ),
                    ),
                  ],
                ),

                textAlign: TextAlign.center,

                // Réutiliser Space Grotesk depuis notre thème.
                style: text.headlineLarge?.copyWith(
                  fontSize: titleSize,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -1.26,
                  height: 42 / 36.2,
                  color: titleColor,
                ),
              ),
            ),

            const SizedBox(height: 18),

            // ==================================================
            // 2. DESCRIPTION DU SERVICE
            // ==================================================

            // Limiter la largeur du paragraphe afin de retrouver
            // les proportions de lecture de la maquette.
            ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 328,
              ),

              child: Text(
                'Repérez les offres qui vous correspondent '
                    'et suivez chaque candidature, du premier '
                    'contact à la réponse.',

                textAlign: TextAlign.center,

                // Réutiliser Inter depuis notre thème.
                style: text.bodyLarge?.copyWith(
                  fontSize: 16.3,
                  fontWeight: const FontWeight(460),
                  letterSpacing: -0.22,
                  height: 24 / 16.3,
                  color: descriptionColor,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}