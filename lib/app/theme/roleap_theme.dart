import 'package:material_ui/material_ui.dart';

import 'roleap_colors.dart';
import 'roleap_typography.dart';

/// Thème graphique central de l'application RoLeap.
///
/// Ce fichier rassemble les couleurs, la typographie et
/// les styles communs des composants de l'application.
///
/// Les deux thèmes utilisent la même structure afin de conserver
/// une expérience cohérente en mode clair et en mode sombre.
abstract final class RoLeapTheme {
  // ============================================================
  // 1. THÈMES DISPONIBLES
  // ============================================================

  /// Thème clair de RoLeap.
  static final ThemeData light = _buildTheme(Brightness.light);

  /// Thème sombre de RoLeap.
  static final ThemeData dark = _buildTheme(Brightness.dark);

  // ============================================================
  // 2. DIMENSIONS COMMUNES
  // ============================================================

  /// Rayon des champs de saisie défini dans le kit de marque.
  static const double inputRadius = 12;

  /// Rayon des boutons principaux des maquettes d'accès.
  static const double buttonRadius = 16;

  /// Rayon des cartes standards.
  static const double cardRadius = 18;

  /// Rayon supérieur des panneaux glissants.
  static const double sheetRadius = 28;

  /// Hauteur minimale des boutons principaux.
  /// Une hauteur minimale permet au bouton de grandir
  /// si l'utilisateur augmente la taille du texte.
  static const double buttonHeight = 56;

  /// Dimension minimale d'une zone tactile.
  static const double touchTarget = 48;

  // ============================================================
  // 3. CONSTRUCTION DU THÈME
  // ============================================================

  /// Construit un thème en fonction de la luminosité demandée.
  ///
  /// Cette méthode évite de dupliquer toute la configuration
  /// pour les deux modes d'affichage.
  static ThemeData _buildTheme(Brightness brightness) {
    final bool isDark = brightness == Brightness.dark;

    // ----------------------------------------------------------
    // 3.1. Couleurs principales
    // ----------------------------------------------------------

    // Fond général des écrans.
    final Color background = isDark ? RoLeapColors.ink : RoLeapColors.mist;

    // Fond des cartes, formulaires et panneaux.
    final Color panel = isDark ? RoLeapColors.surface : RoLeapColors.white;

    // Couleur des actions principales.
    final Color primary = isDark ? RoLeapColors.lilac : RoLeapColors.indigo;

    // Couleur du texte placé sur un bouton principal.
    final Color onPrimary = isDark ? RoLeapColors.ink : RoLeapColors.white;

    // Titres et textes principaux.
    final Color mainText = isDark ? RoLeapColors.white : RoLeapColors.ink;

    // Descriptions et informations complémentaires.
    final Color secondaryText = isDark
        ? RoLeapColors.muted
        : RoLeapColors.slate;

    // Séparateurs et bordures décoratives.
    final Color divider = isDark
        ? RoLeapColors.borderDark
        : RoLeapColors.border;

    // Messages d'erreur et champs invalides.
    final Color error = isDark
        ? RoLeapColors.failureDark
        : RoLeapColors.failure;

    // ----------------------------------------------------------
    // 3.2. Palette Material 3
    // ----------------------------------------------------------

    // Flutter génère les nuances complémentaires à partir
    // de notre indigo officiel.
    //
    // Les couleurs principales sont ensuite renseignées
    // explicitement pour respecter l'identité de RoLeap.
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: RoLeapColors.indigo,
      brightness: brightness,

      // Actions principales.
      primary: primary,
      onPrimary: onPrimary,

      // Surfaces et contenus.
      surface: background,
      onSurface: mainText,
      onSurfaceVariant: secondaryText,
      surfaceContainerLow: panel,
      surfaceContainer: panel,

      // Bordures secondaires.
      outlineVariant: divider,

      // Gestion des erreurs.
      error: error,
      onError: isDark ? RoLeapColors.ink : RoLeapColors.white,
    );

    // ----------------------------------------------------------
    // 3.3. Typographie adaptée au thème
    // ----------------------------------------------------------

    // Appliquer les couleurs du thème aux styles définis
    // dans roleap_typography.dart.
    final TextTheme textTheme = RoLeapTypography.textTheme
        .apply(displayColor: mainText, bodyColor: mainText)
        .copyWith(
          // Les informations secondaires sont volontairement
          // moins visibles que les titres et textes principaux.
          bodySmall: RoLeapTypography.caption.copyWith(color: secondaryText),
          labelMedium: RoLeapTypography.caption.copyWith(color: secondaryText),
        );

    // ----------------------------------------------------------
    // 3.4. Forme commune des champs de saisie
    // ----------------------------------------------------------

    const OutlineInputBorder inputBorder = OutlineInputBorder(
      borderRadius: BorderRadius.all(Radius.circular(inputRadius)),
    );

    // ----------------------------------------------------------
    // 3.5. Style commun des boutons
    // ----------------------------------------------------------

    // Les boutons principaux et secondaires partagent
    // les mêmes dimensions et la même typographie.
    //
    // Material conserve la gestion des états d'appui,
    // de désactivation et de sélection.
    const ButtonStyle buttonStyle = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(touchTarget, buttonHeight)),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 24, vertical: 16),
      ),
      textStyle: WidgetStatePropertyAll(RoLeapTypography.action),
      shape: WidgetStatePropertyAll(
        RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(buttonRadius)),
        ),
      ),
    );

    // ==========================================================
    // 4. CONFIGURATION GÉNÉRALE DE L'APPLICATION
    // ==========================================================

    return ThemeData(
      // Utiliser les composants Material 3.
      useMaterial3: true,

      // Respecter les couleurs de RoLeap, indépendamment
      // de la couleur du fond d'écran du téléphone.
      useSystemColors: false,

      // Luminosité et palette générale.
      brightness: brightness,
      colorScheme: colorScheme,

      // Fond des écrans et des surfaces.
      scaffoldBackgroundColor: background,
      canvasColor: background,
      cardColor: panel,

      // Police utilisée par défaut dans toute l'application.
      fontFamily: RoLeapTypography.bodyFamily,
      textTheme: textTheme,

      // Conserver des zones tactiles confortables sur téléphone.
      materialTapTargetSize: MaterialTapTargetSize.padded,

      // --------------------------------------------------------
      // 4.1. Barre supérieure
      // --------------------------------------------------------
      appBarTheme: AppBarThemeData(
        backgroundColor: background,
        foregroundColor: mainText,

        // Éviter les ombres et les changements de teinte
        // lorsque le contenu défile sous la barre supérieure.
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,

        // Alignement cohérent avec la direction artistique G.
        centerTitle: false,

        titleTextStyle: RoLeapTypography.title.copyWith(color: mainText),
      ),

      // --------------------------------------------------------
      // 4.2. Cartes
      // --------------------------------------------------------
      cardTheme: CardThemeData(
        color: panel,

        // Présentation sobre, sans ombre systématique.
        elevation: 0,
        surfaceTintColor: Colors.transparent,

        // Les espacements seront gérés par chaque écran.
        margin: EdgeInsets.zero,

        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(cardRadius),
          side: BorderSide(color: divider),
        ),
      ),

      // --------------------------------------------------------
      // 4.3. Boutons principaux
      // --------------------------------------------------------

      // Les couleurs proviennent automatiquement de primary
      // et onPrimary dans notre ColorScheme.
      filledButtonTheme: const FilledButtonThemeData(style: buttonStyle),

      // --------------------------------------------------------
      // 4.4. Boutons secondaires
      // --------------------------------------------------------
      outlinedButtonTheme: const OutlinedButtonThemeData(style: buttonStyle),

      // --------------------------------------------------------
      // 4.5. Boutons textuels
      // --------------------------------------------------------

      // Exemples : Mot de passe oublié, Voir tout, Annuler.
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(touchTarget, touchTarget),
          textStyle: RoLeapTypography.action,
        ),
      ),

      // --------------------------------------------------------
      // 4.6. Champs de saisie
      // --------------------------------------------------------
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: panel,

        // Espacement intérieur confortable pour la saisie.
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),

        // Texte d'exemple affiché dans un champ vide.
        hintStyle: RoLeapTypography.body.copyWith(color: secondaryText),

        // Libellé du champ.
        labelStyle: RoLeapTypography.caption.copyWith(color: secondaryText),

        // Apparence générale.
        border: inputBorder,

        // Champ disponible, sans focus.
        enabledBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: colorScheme.outline),
        ),

        // Champ actuellement sélectionné.
        focusedBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: primary, width: 2),
        ),

        // Champ contenant une erreur.
        errorBorder: inputBorder.copyWith(borderSide: BorderSide(color: error)),

        // Champ contenant une erreur et actuellement sélectionné.
        focusedErrorBorder: inputBorder.copyWith(
          borderSide: BorderSide(color: error, width: 2),
        ),

        // Autoriser plusieurs lignes pour expliquer une erreur.
        errorMaxLines: 3,

        errorStyle: RoLeapTypography.caption.copyWith(color: error),
      ),

      // --------------------------------------------------------
      // 4.7. Séparateurs
      // --------------------------------------------------------
      dividerTheme: DividerThemeData(color: divider, thickness: 1, space: 1),

      // --------------------------------------------------------
      // 4.8. Icônes
      // --------------------------------------------------------
      iconTheme: IconThemeData(color: mainText, size: 24),

      // --------------------------------------------------------
      // 4.9. Panneaux glissants inférieurs
      // --------------------------------------------------------

      // Utiles pour les filtres, les choix et les confirmations.
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: panel,
        modalBackgroundColor: panel,
        surfaceTintColor: Colors.transparent,
        elevation: 0,

        // Arrondir uniquement les deux coins supérieurs.
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(sheetRadius),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// 5. COULEURS COMPLÉMENTAIRES DES ÉTATS
// ============================================================

/// Ajoute les couleurs de réussite et d'avertissement
/// à la palette Material accessible depuis les écrans.
///
/// Exemples d'utilisation future :
/// Theme.of(context).colorScheme.success
/// Theme.of(context).colorScheme.warning
///
/// La couleur d'erreur existe déjà dans Material 3.
extension RoLeapStatusColors on ColorScheme {
  /// Confirmation ou opération réussie.
  Color get success => brightness == Brightness.dark
      ? RoLeapColors.successDark
      : RoLeapColors.success;

  /// Avertissement ou action nécessitant de l'attention.
  Color get warning => brightness == Brightness.dark
      ? RoLeapColors.warningDark
      : RoLeapColors.warning;
}
