import 'dart:ui' show Color;

/// Palette de couleurs officielle de RoLeap.
///
/// Toutes les couleurs principales de l'application sont
/// centralisées ici pour garantir une identité visuelle cohérente.
///
/// Source : RoLeap-Brand/07-Systeme/roleap.json
///
/// Les thèmes clair et sombre utiliseront ces constantes.
abstract final class RoLeapColors {
  // ============================================================
  // 1. COULEURS PRINCIPALES DE LA MARQUE
  // ============================================================

  /// Indigo officiel de RoLeap.
  /// Utilisé pour les actions principales en mode clair.
  static const Color indigo = Color(0xFF4F46E5);

  /// Indigo profond.
  /// Utilisé pour certaines compositions et dégradés de marque.
  static const Color deep = Color(0xFF312E81);

  /// Indigo clair.
  /// Utilisé pour les actions principales en mode sombre.
  static const Color lilac = Color(0xFFA5B4FC);

  // ============================================================
  // 2. COULEURS NEUTRES
  // ============================================================

  /// Bleu nuit presque noir.
  /// Texte principal en mode clair et fond en mode sombre.
  static const Color ink = Color(0xFF0F1021);

  /// Blanc légèrement teinté d'indigo.
  /// Fond général de l'application en mode clair.
  static const Color mist = Color(0xFFF8F9FF);

  /// Blanc pur.
  /// Cartes en mode clair et titres en mode sombre.
  static const Color white = Color(0xFFFFFFFF);

  // ============================================================
  // 3. THÈME CLAIR
  // ============================================================

  /// Texte secondaire, descriptions et informations complémentaires.
  static const Color slate = Color(0xFF52566F);

  /// Bordures et séparateurs discrets.
  static const Color border = Color(0xFFDDE0F1);

  // ============================================================
  // 4. THÈME SOMBRE
  // ============================================================

  /// Fond des cartes et des surfaces secondaires.
  static const Color surface = Color(0xFF1A1C35);

  /// Texte secondaire adapté aux fonds sombres.
  static const Color muted = Color(0xFFC6CAE3);

  /// Bordures et séparateurs en mode sombre.
  static const Color borderDark = Color(0xFF373A58);

  // ============================================================
  // 5. COULEURS D'ÉTAT — THÈME CLAIR
  // ============================================================

  /// Confirmation, réussite ou démarche terminée.
  static const Color success = Color(0xFF08785B);

  /// Erreur, échec ou action nécessitant une correction.
  static const Color failure = Color(0xFFBE304E);

  /// Avertissement, échéance proche ou dossier incomplet.
  static const Color warning = Color(0xFF935B00);

  // ============================================================
  // 6. COULEURS D'ÉTAT — THÈME SOMBRE
  // ============================================================

  /// Vert adapté aux fonds sombres.
  static const Color successDark = Color(0xFF69DEB9);

  /// Rouge adapté aux fonds sombres.
  static const Color failureDark = Color(0xFFFF9AA9);

  /// Orange adapté aux fonds sombres.
  static const Color warningDark = Color(0xFFFFD184);
}
