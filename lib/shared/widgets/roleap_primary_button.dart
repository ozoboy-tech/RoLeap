
import 'package:material_ui/material_ui.dart';

import '../../app/theme/roleap_colors.dart';
import '../../app/theme/roleap_theme.dart';

/// Bouton principal réutilisable de RoLeap.
///
/// Il reprend le dégradé, les dimensions et la typographie
/// des maquettes validées du parcours d'accès.
///
/// Il pourra servir notamment pour :
/// - Créer mon compte ;
/// - Se connecter ;
/// - Envoyer un lien de récupération ;
/// - Enregistrer un nouveau mot de passe.
class RoLeapPrimaryButton extends StatelessWidget {
  const RoLeapPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.showArrow = false,
  });

  /// Texte affiché à l'intérieur du bouton.
  final String label;

  /// Action à exécuter lorsque l'utilisateur appuie.
  final VoidCallback onPressed;

  /// Afficher éventuellement une flèche après le texte.
  final bool showArrow;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    final bool isDark = theme.brightness == Brightness.dark;

    return SizedBox(
      // Occuper toute la largeur accordée par l'écran.
      width: double.infinity,

      child: DecoratedBox(
        // ====================================================
        // 1. APPARENCE EXTÉRIEURE
        // ====================================================

        decoration: BoxDecoration(
          // Réutiliser le rayon officiel de notre thème.
          borderRadius: BorderRadius.circular(
            RoLeapTheme.buttonRadius,
          ),

          // Dégradé indigo du bouton principal de la maquette.
          // Il reste indigo dans les deux modes d'affichage.
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.centerRight,

            colors: [
              Color(0xFF5E53F0),
              RoLeapColors.indigo,
              Color(0xFF4035BC),
            ],

            stops: [
              0,
              0.5,
              1,
            ],
          ),

          // Légère lumière autour du bouton.
          // Son intensité augmente en mode sombre.
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF4940DE).withValues(
                alpha: isDark ? 0.38 : 0.23,
              ),

              blurRadius: 16,
              offset: const Offset(0, 4),
            ),
          ],
        ),

        // ====================================================
        // 2. COMPORTEMENT DU BOUTON
        // ====================================================

        // FilledButton conserve la gestion native de l'appui,
        // de l'accessibilité et de la navigation au clavier.
        child: FilledButton(
          onPressed: onPressed,

          style: FilledButton.styleFrom(
            // Laisser apparaître le dégradé situé derrière.
            backgroundColor: Colors.transparent,

            // Le texte et la flèche restent blancs,
            // y compris lorsque le thème sombre est actif.
            foregroundColor: RoLeapColors.white,
            iconColor: RoLeapColors.white,

            // Retour visuel discret lors d'un appui.
            overlayColor: RoLeapColors.white,

            // Éviter de superposer une deuxième ombre Material.
            elevation: 0,
            shadowColor: Colors.transparent,
            surfaceTintColor: Colors.transparent,

            // Conserver une hauteur confortable sur téléphone.
            // Le bouton peut grandir si le texte est agrandi.
            minimumSize: const Size(
              RoLeapTheme.touchTarget,
              RoLeapTheme.buttonHeight,
            ),

            padding: const EdgeInsets.symmetric(
              horizontal: 24,
              vertical: 16,
            ),

            // Bordure lumineuse relevée dans le SVG original.
            side: const BorderSide(
              color: Color(0x669C96FF),
              width: 1,
            ),

            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(
                RoLeapTheme.buttonRadius,
              ),
            ),

            // Typographie Inter du bouton principal.
            textStyle: theme.textTheme.labelLarge?.copyWith(
              fontSize: 16.2,
              fontWeight: const FontWeight(660),
              letterSpacing: -0.31,
              height: 20 / 16.2,
            ),
          ),

          // ==================================================
          // 3. CONTENU DU BOUTON
          // ==================================================

          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,

            children: [
              // Autoriser le texte à s'adapter aux petits écrans.
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                ),
              ),

              // Ajouter la flèche uniquement sur les écrans
              // qui la prévoient dans leur maquette.
              if (showArrow) ...[
                const SizedBox(width: 14),

                const Icon(
                  Icons.arrow_forward_rounded,
                  size: 21,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}