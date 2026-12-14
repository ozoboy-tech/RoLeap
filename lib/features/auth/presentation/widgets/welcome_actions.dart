import 'package:material_ui/material_ui.dart';

import '../../../../app/navigation/auth_navigation.dart';
import '../../../../app/theme/roleap_theme.dart';
import '../../../../shared/widgets/roleap_primary_button.dart';

/// Actions disponibles sur l'écran Bienvenue.
///
/// Les deux boutons ouvrent désormais les véritables
/// destinations du parcours d'accès.
class WelcomeActions extends StatelessWidget {
  const WelcomeActions({super.key});

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    final bool isDark = theme.brightness == Brightness.dark;

    // ========================================================
    // 1. COULEURS DU BOUTON SECONDAIRE
    // ========================================================

    final Color secondaryText = isDark
        ? const Color(0xFFB9BFFF)
        : const Color(0xFF483DD6);

    final Color secondaryBackground = isDark
        ? const Color(0xE0242646)
        : const Color(0xE0FFFFFF);

    final Color secondaryBorder = isDark
        ? const Color(0xFF505189)
        : const Color(0xFFC6C8EA);

    final Color captionColor = isDark
        ? const Color(0xFFC9CBE6)
        : const Color(0xFF545572);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        // ====================================================
        // 2. CRÉER MON COMPTE
        // ====================================================

        RoLeapPrimaryButton(
          label: 'Créer mon compte',
          showArrow: true,

          onPressed: () {
            // Ouvrir le parcours d'inscription.
            AuthNavigation.openSignUp(context);
          },
        ),

        const SizedBox(height: 14),

        // ====================================================
        // 3. SE CONNECTER
        // ====================================================

        OutlinedButton(
          onPressed: () {
            // Ouvrir le parcours de connexion.
            AuthNavigation.openSignIn(context);
          },

          style: OutlinedButton.styleFrom(
            foregroundColor: secondaryText,
            backgroundColor: secondaryBackground,
            overlayColor: secondaryText,

            elevation: 0,
            shadowColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,

            minimumSize: const Size(
              RoLeapTheme.touchTarget,
              55,
            ),

            padding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 16,
            ),

            side: BorderSide(
              color: secondaryBorder,
              width: 1.1,
            ),

            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                RoLeapTheme.buttonRadius,
              ),
            ),

            textStyle: theme.textTheme.labelLarge?.copyWith(
              fontSize: 16.2,
              fontWeight: const FontWeight(640),
              letterSpacing: -0.22,
              height: 20 / 16.2,
            ),
          ),

          child: const Text(
            'Se connecter',
            textAlign: TextAlign.center,
          ),
        ),

        const SizedBox(height: 24),

        // ====================================================
        // 4. INFORMATION CONCERNANT LE CV
        // ====================================================

        Text(
          'Aucun CV nécessaire pour commencer.',

          textAlign: TextAlign.center,

          style: theme.textTheme.bodySmall?.copyWith(
            color: captionColor,
            fontSize: 13.5,
            fontWeight: const FontWeight(495),
            letterSpacing: -0.22,
            height: 20 / 13.5,
          ),
        ),
      ],
    );
  }
}