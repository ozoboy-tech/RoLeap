
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Fond graphique officiel de RoLeap.
///
/// Ce composant reproduit les éléments graphiques de la
/// direction artistique G validée pendant les maquettes.
///
/// Il est réutilisable sur plusieurs écrans de l'application.
///
/// Il comprend :
/// - un dégradé de fond ;
/// - cinq zones de lumière diffuse ;
/// - quatre rubans translucides ;
/// - des bordures légèrement lumineuses.
///
/// Toutes les formes sont dessinées directement par Flutter.
class RoLeapBackground extends StatelessWidget {
  const RoLeapBackground({
    super.key,
    required this.child,
    this.lightOpacity = 0.43,
    this.darkOpacity = 0.39,
  })  : assert(lightOpacity >= 0 && lightOpacity <= 1),
        assert(darkOpacity >= 0 && darkOpacity <= 1);

  /// Contenu de l'écran placé au-dessus du fond.
  final Widget child;

  /// Intensité du décor en mode clair.
  final double lightOpacity;

  /// Intensité du décor en mode sombre.
  final double darkOpacity;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);

    final bool isDark = theme.brightness == Brightness.dark;

    return Stack(
      // Le fond occupe toute la surface disponible.
      fit: StackFit.expand,

      children: [
        // ====================================================
        // 1. FOND DÉCORATIF
        // ====================================================

        // Isoler le dessin du fond pour éviter de le repeindre
        // inutilement lorsque le contenu de l'écran change.
        RepaintBoundary(
          child: CustomPaint(
            painter: _RoLeapBackgroundPainter(
              isDark: isDark,
              backgroundColor: theme.scaffoldBackgroundColor,
              opacity: isDark ? darkOpacity : lightOpacity,
            ),
          ),
        ),

        // ====================================================
        // 2. CONTENU DE L'ÉCRAN
        // ====================================================

        child,
      ],
    );
  }
}

// ============================================================
// MOTEUR DE DESSIN DU FOND DE ROLEAP
// ============================================================

class _RoLeapBackgroundPainter extends CustomPainter {
  const _RoLeapBackgroundPainter({
    required this.isDark,
    required this.backgroundColor,
    required this.opacity,
  });

  final bool isDark;
  final Color backgroundColor;
  final double opacity;

  // Dimensions exactes de la maquette SVG originale.
  static const double _designWidth = 430;
  static const double _designHeight = 932;

  /// Reproduire les dégradés linéaires des SVG.
  ///
  /// Chaque dégradé utilise les dimensions de sa propre forme.
  /// Cela permet de conserver l'orientation et la répartition
  /// des couleurs prévues dans la maquette.
  ui.Shader _linearGradient(
      Rect bounds,
      double endX,
      List<Color> colors,
      ) {
    return ui.Gradient.linear(
      Offset.zero,
      Offset(endX, 1),
      colors,

      // Répartir régulièrement les couleurs.
      List<double>.generate(
        colors.length,
            (int index) => index / (colors.length - 1),
      ),

      ui.TileMode.clamp,

      // Transformer les coordonnées relatives du dégradé
      // en coordonnées réelles du dessin.
      Float64List.fromList([
        bounds.width, 0, 0, 0,
        0, bounds.height, 0, 0,
        0, 0, 1, 0,
        bounds.left, bounds.top, 0, 1,
      ]),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    canvas.save();

    // Empêcher les rubans de dépasser les limites de l'écran.
    canvas.clipRect(Offset.zero & size);

    // Adapter les coordonnées de la maquette au téléphone.
    canvas.scale(
      size.width / _designWidth,
      size.height / _designHeight,
    );

    const Rect screen = Rect.fromLTWH(
      0,
      0,
      _designWidth,
      _designHeight,
    );

    // ========================================================
    // 1. DÉGRADÉ PRINCIPAL
    // ========================================================

    final List<Color> backgroundGradient = isDark
        ? const [
      Color(0xFF101125),
      Color(0xFF1C1C39),
      Color(0xFF161730),
      Color(0xFF202043),
    ]
        : const [
      Color(0xFFF9FAFF),
      Color(0xFFEEF0FF),
      Color(0xFFF1F2FF),
      Color(0xFFE3EDFF),
    ];

    canvas.drawRect(
      screen,
      Paint()
        ..shader = _linearGradient(
          screen,
          0.38,
          backgroundGradient,
        ),
    );

    // ========================================================
    // 2. LUMIÈRES DIFFUSES
    // ========================================================

    // Couleurs et intensités extraites des deux SVG.
    final Color sky = const Color(0xFF69BDFF).withValues(
      alpha: isDark ? 0.25 : 0.33,
    );

    final Color lilac = const Color(0xFFC6AAFF).withValues(
      alpha: isDark ? 0.29 : 0.56,
    );

    final Color violet = const Color(0xFF7963FF).withValues(
      alpha: isDark ? 0.34 : 0.23,
    );

    // Dessiner une lumière elliptique dont les bords
    // deviennent progressivement transparents.
    void drawGlow(
        double centerX,
        double centerY,
        double radiusX,
        double radiusY,
        Color color,
        ) {
      canvas.save();

      canvas.translate(centerX, centerY);
      canvas.scale(radiusX, radiusY);

      final Paint glowPaint = Paint()
        ..shader = ui.Gradient.radial(
          Offset.zero,
          1,
          [
            color,
            color.withValues(alpha: 0),
          ],
        );

      canvas.drawCircle(
        Offset.zero,
        1,
        glowPaint,
      );

      canvas.restore();
    }

    // Lumière bleutée en haut à droite.
    drawGlow(
      393,
      130,
      183,
      204,
      sky.withValues(alpha: sky.a * 0.66),
    );

    // Lumière lilas à gauche.
    drawGlow(83, 510, 287, 238, lilac);

    // Lumière violette à droite.
    drawGlow(389, 472, 193, 242, violet);

    // ========================================================
    // 3. COULEURS DES RUBANS
    // ========================================================

    // Rubans principaux.
    final List<Color> ribbonColors = isDark
        ? const [
      Color(0x267474FF),
      Color(0x475542B6),
      Color(0xA87060DF),
      Color(0xBDA1ACFC),
      Color(0x7D2D30BD),
    ]
        : const [
      Color(0x57C4CFFF),
      Color(0x57ADA4FF),
      Color(0xB09183F7),
      Color(0xC9DBE4FF),
      Color(0x9C8981F4),
    ];

    // Reflets secondaires.
    final List<Color> reflectionColors = isDark
        ? const [
      Color(0xA16065EF),
      Color(0x69A3B1FF),
      Color(0x1C8070FD),
    ]
        : const [
      Color(0xDED4CFFF),
      Color(0xC7FAFCFF),
      Color(0x2E7264F4),
    ];

    // Bordures lumineuses des rubans.
    final List<Color> rimColors = isDark
        ? const [
      Color(0x59FFFFFF),
      Color(0x24FFFFFF),
      Color(0x33979AF5),
      Color(0x40FFFFFF),
    ]
        : const [
      Color(0xFFFFFFFF),
      Color(0x8FFFFFFF),
      Color(0x52FFFFFF),
      Color(0xEDFFFFFF),
    ];

    // ========================================================
    // 4. FONCTION COMMUNE DE DESSIN DES RUBANS
    // ========================================================

    void drawRibbon(
        Path path, {
          required Rect bounds,
          required bool reflection,
          required double borderOpacity,
          double borderWidth = 1,
        }) {
      // Remplissage translucide du ruban.
      final Paint fillPaint = Paint()
        ..style = PaintingStyle.fill
        ..shader = _linearGradient(
          bounds,
          reflection ? 0.83 : 0.43,
          reflection ? reflectionColors : ribbonColors,
        );

      canvas.drawPath(path, fillPaint);

      // Ajuster la luminosité des contours indépendamment
      // de la transparence du remplissage.
      final List<Color> borderColors = rimColors.map((color) {
        return color.withValues(
          alpha: color.a * borderOpacity,
        );
      }).toList();

      final Paint borderPaint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderWidth
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round
        ..shader = _linearGradient(
          bounds,
          0.6,
          borderColors,
        );

      canvas.drawPath(path, borderPaint);
    }

    // ========================================================
    // 5. PREMIER RUBAN
    // ========================================================

    // Grande courbe traversant la partie supérieure de l'écran.
    // Les coordonnées reprennent le tracé original du SVG.
    final Path firstRibbon = Path()
      ..moveTo(455, 81)
      ..cubicTo(357, 112, 406, 195, 287, 231)
      ..cubicTo(112, 280, 65, 230, -23, 411)
      ..lineTo(-20, 609)
      ..cubicTo(62, 506, 46, 409, 201, 358)
      ..cubicTo(356, 307, 426, 239, 455, 205)
      ..close();

    drawRibbon(
      firstRibbon,
      bounds: const Rect.fromLTRB(-23, 81, 455, 609),
      reflection: false,
      borderOpacity: 0.82,
      borderWidth: 1.1,
    );

    // ========================================================
    // 6. DEUXIÈME RUBAN
    // ========================================================

    // Reflet lumineux suivant le premier ruban.
    final Path secondRibbon = Path()
      ..moveTo(-15, 583)
      ..cubicTo(86, 421, 35, 248, 262, 234)
      ..quadraticBezierTo(416, 224, 440, 94)
      ..lineTo(450, 133)
      ..cubicTo(388, 316, 247, 241, 154, 330)
      ..cubicTo(72, 402, 129, 507, -15, 617)
      ..close();

    drawRibbon(
      secondRibbon,
      bounds: const Rect.fromLTRB(-15, 94, 450, 617),
      reflection: true,
      borderOpacity: 0.86,
    );

    // ========================================================
    // 7. TROISIÈME RUBAN
    // ========================================================

    // Courbe située derrière le titre de bienvenue.
    final Path thirdRibbon = Path()
      ..moveTo(-15, 474)
      ..cubicTo(130, 449, 122, 588, 299, 544)
      ..cubicTo(386, 522, 399, 359, 500, 352)
      ..lineTo(465, 619)
      ..cubicTo(231, 778, 135, 522, -11, 623)
      ..close();

    drawRibbon(
      thirdRibbon,
      bounds: const Rect.fromLTRB(-15, 352, 500, 672.5),
      reflection: false,
      borderOpacity: 0.65,
    );

    // ========================================================
    // 8. QUATRIÈME RUBAN
    // ========================================================

    // Dernier reflet dans la partie inférieure de l'écran.
    final Path fourthRibbon = Path()
      ..moveTo(-20, 761)
      ..cubicTo(62, 785, 146, 689, 232, 697)
      ..cubicTo(304, 701, 384, 750, 464, 584)
      ..lineTo(463, 995)
      ..lineTo(-29, 995)
      ..close();

    drawRibbon(
      fourthRibbon,
      bounds: const Rect.fromLTRB(-29, 584, 464, 995),
      reflection: true,
      borderOpacity: 0.95,
    );

    // ========================================================
    // 9. LUMIÈRES INFÉRIEURES
    // ========================================================

    drawGlow(417, 758, 229, 252, sky);
    drawGlow(34, 744, 230, 200, violet);

    // ========================================================
    // 10. INTENSITÉ FINALE DU DÉCOR
    // ========================================================

    // La maquette applique une transparence globale
    // à l'ensemble du décor.
    //
    // Comme le premier dégradé est entièrement opaque,
    // nous pouvons reproduire cette transparence en ajoutant
    // un voile de la couleur du thème par-dessus le dessin.
    //
    // Les textes et les boutons resteront indépendants.
    canvas.drawRect(
      screen,
      Paint()
        ..color = backgroundColor.withValues(
          alpha: 1 - opacity,
        ),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(
      covariant _RoLeapBackgroundPainter oldDelegate,
      ) {
    // Redessiner le fond uniquement si son apparence change.
    return oldDelegate.isDark != isDark ||
        oldDelegate.backgroundColor != backgroundColor ||
        oldDelegate.opacity != opacity;
  }
}