import 'package:material_ui/material_ui.dart';

/// Système typographique officiel de RoLeap.
///
/// Ce fichier centralise les polices, les tailles, les graisses
/// et les espacements utilisés dans toute l'application.
///
/// Les couleurs seront définies séparément dans le thème
/// pour permettre le passage entre les modes clair et sombre.
abstract final class RoLeapTypography {
  // ============================================================
  // 1. FAMILLES DE POLICES
  // ============================================================

  /// Police principale des titres et des éléments distinctifs.
  /// Le nom correspond exactement à celui du pubspec.yaml.
  static const String headingFamily = 'SpaceGrotesk';

  /// Police utilisée pour les textes courants et les interactions.
  static const String bodyFamily = 'Inter';

  // ============================================================
  // 2. GRANDS TITRES
  // ============================================================

  /// Titre principal d'un écran.
  ///
  /// Exemples :
  /// - Bonjour Ousmane
  /// - Créer un compte
  /// - Se connecter
  ///
  /// Taille : 32
  /// Hauteur de ligne : 38
  /// Graisse : Bold
  static const TextStyle titleLarge = TextStyle(
    fontFamily: headingFamily,
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 38 / 32,
    letterSpacing: -1.26,
  );

  // ============================================================
  // 3. TITRES SECONDAIRES
  // ============================================================

  /// Titres des sections, des fenêtres et des contenus importants.
  ///
  /// Taille : 24
  /// Hauteur de ligne : 30
  /// Graisse : SemiBold
  static const TextStyle title = TextStyle(
    fontFamily: headingFamily,
    fontSize: 24,
    fontWeight: FontWeight.w600,
    height: 30 / 24,
    letterSpacing: -0.85,
  );

  // ============================================================
  // 4. TEXTE PRINCIPAL
  // ============================================================

  /// Paragraphes, descriptions et textes de lecture.
  ///
  /// La hauteur de ligne laisse suffisamment d'espace
  /// entre les lignes pour faciliter la lecture sur téléphone.
  ///
  /// Taille : 16
  /// Hauteur de ligne : 24
  /// Graisse : Regular
  static const TextStyle body = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 24 / 16,
    letterSpacing: -0.22,
  );

  // ============================================================
  // 5. BOUTONS ET ACTIONS
  // ============================================================

  /// Texte des boutons et des actions principales.
  ///
  /// Exemples :
  /// - Créer mon compte
  /// - Se connecter
  /// - Enregistrer
  /// - Continuer
  ///
  /// Taille : 16
  /// Hauteur de ligne : 20
  /// Graisse : SemiBold
  static const TextStyle action = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 20 / 16,
    letterSpacing: -0.31,
  );

  // ============================================================
  // 6. INFORMATIONS SECONDAIRES
  // ============================================================

  /// Dates, légendes, informations complémentaires
  /// et textes d'accompagnement des formulaires.
  ///
  /// Taille : 14
  /// Hauteur de ligne : 20
  /// Graisse : Medium
  static const TextStyle caption = TextStyle(
    fontFamily: bodyFamily,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 20 / 14,
    letterSpacing: -0.22,
  );

  // ============================================================
  // 7. INTÉGRATION AU SYSTÈME MATERIAL 3
  // ============================================================

  /// Associe les styles de RoLeap aux rôles typographiques
  /// utilisés par les composants Material 3.
  ///
  /// Les écrans pourront récupérer ces styles directement
  /// depuis le thème général de l'application.
  ///
  /// Exemple :
  /// Theme.of(context).textTheme.headlineLarge
  ///
  /// Les tailles restent compatibles avec les préférences
  /// d'agrandissement du texte définies sur le téléphone.
  static const TextTheme textTheme = TextTheme(
    // Grands titres des écrans.
    headlineLarge: titleLarge,

    // Titres secondaires.
    titleLarge: title,

    // Paragraphes et textes courants.
    bodyLarge: body,
    bodyMedium: body,

    // Informations complémentaires.
    bodySmall: caption,

    // Boutons et actions principales.
    labelLarge: action,

    // Libellés secondaires.
    labelMedium: caption,
  );
}
