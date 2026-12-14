import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Illustration de l'écran Bienvenue de RoLeap.
///
/// Les coordonnées proviennent de la maquette validée du lot 02.
///
/// La composition comprend :
/// - le halo lumineux et les orbites ;
/// - le motif original de l'assistant ;
/// - les deux cartes illustratives ;
/// - les étoiles et la coche de confirmation.
///
/// L'ensemble conserve ses proportions sur les petits écrans.
class WelcomeIllustration extends StatelessWidget {
  const WelcomeIllustration({super.key});

  // Dégradé indigo utilisé dans la maquette originale.
  static const LinearGradient _jewelGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment(0.8, 0.84),
    colors: [Color(0xFF6860F6), Color(0xFF5248D8), Color(0xFF2D2A95)],
  );

  @override
  Widget build(BuildContext context) {
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    // Cette illustration est décorative.
    // Les exemples de candidature ne sont pas de vraies données.
    // Le lecteur d'écran ne doit pas les annoncer comme des actions.
    return ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: 430 / 380,

        // Adapter toute la composition à la largeur disponible,
        // sans déformer l'anneau ni déplacer les cartes.
        child: FittedBox(
          fit: BoxFit.contain,

          child: SizedBox(
            width: 430,
            height: 380,

            child: Stack(
              clipBehavior: Clip.none,

              children: [
                // ==============================================
                // 1. HALO, ORBITES ET ÉTOILES
                // ==============================================

                Positioned(
                  left: 0,
                  top: 0,
                  width: 430,
                  height: 406,

                  child: CustomPaint(
                    painter: _WelcomeOrbitPainter(isDark: isDark),
                  ),
                ),

                // ==============================================
                // 2. MOTIF ORIGINAL DE ROLEAP
                // ==============================================

                // Le PNG possède déjà sa transparence,
                // ses reflets et son volume.
                Positioned(
                  left: 73,
                  top: 53,
                  width: 283,
                  height: 283,

                  child: Image.asset(
                    'assets/roleap/motif_ia.png',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                  ),
                ),

                // ==============================================
                // 3. CARTE DE L'OFFRE D'EMPLOI
                // ==============================================
                Positioned(
                  left: 27,
                  top: 92,
                  width: 166,
                  height: 62,

                  child: Transform.rotate(
                    // Inclinaison de -6 degrés dans la maquette.
                    angle: -6 * math.pi / 180,

                    child: _IllustrationCard(
                      isDark: isDark,
                      isInterview: false,
                    ),
                  ),
                ),

                // ==============================================
                // 4. CARTE DE L'ENTRETIEN
                // ==============================================
                Positioned(
                  left: 227,
                  top: 236,
                  width: 180,
                  height: 68,

                  child: Transform.rotate(
                    // Inclinaison de 5 degrés dans la maquette.
                    angle: 5 * math.pi / 180,

                    child: _IllustrationCard(isDark: isDark, isInterview: true),
                  ),
                ),

                // ==============================================
                // 5. COCHE DE CONFIRMATION
                // ==============================================
                Positioned(
                  left: 82,
                  top: 298,
                  width: 50,
                  height: 50,

                  child: Transform.rotate(
                    angle: -8 * math.pi / 180,

                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: _jewelGradient,

                        border: Border.all(
                          color: Colors.white.withValues(
                            alpha: isDark ? 0.22 : 0.80,
                          ),
                          width: 1.2,
                        ),

                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF373676)
                                .withValues(alpha: isDark ? 0.28 : 0.12),
                            blurRadius: 22,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),

                      child: const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 25,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ============================================================
// CARTES FLOTTANTES DE L'ILLUSTRATION
// ============================================================

/// Composant privé réservé à cette illustration.
///
/// Les deux cartes utilisent la même structure,
/// avec des couleurs et des contenus différents.
class _IllustrationCard extends StatelessWidget {
  const _IllustrationCard({required this.isDark, required this.isInterview});

  final bool isDark;
  final bool isInterview;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;

    // Couleurs relevées directement dans les SVG.
    final Color titleColor = isDark
        ? const Color(0xFFFAFAFF)
        : const Color(0xFF101128);

    final Color subtitleColor = isDark
        ? const Color(0xFFC9CBE6)
        : const Color(0xFF545572);

    // Le fond de la carte de l'offre laisse apparaître
    // une partie de l'anneau situé derrière elle.
    final LinearGradient glassGradient = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,

      colors: isDark
          ? const [Color(0xCF313459), Color(0xD1212345), Color(0xBD292A51)]
          : const [Color(0xF0FFFFFF), Color(0xBDFFFFFF), Color(0xC2FAFAFF)],
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(isInterview ? 19 : 18),

        // La carte Entretien est plus opaque que l'offre.
        gradient: isInterview ? null : glassGradient,

        color: isInterview
            ? (isDark ? const Color(0xF5262750) : const Color(0xF5FFFFFF))
            : null,

        border: Border.all(
          color: Colors.white.withValues(alpha: isDark ? 0.20 : 0.78),
          width: 1.4,
        ),

        boxShadow: [
          BoxShadow(
            color: const Color(0xFF211A73)
                .withValues(alpha: isDark ? 0.38 : 0.15),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),

      // Seuls les textes décoratifs de l'illustration
      // conservent leurs proportions d'origine.
      // Les véritables textes de l'écran resteront accessibles.
      child: MediaQuery.withNoTextScaling(
        child: Padding(
          padding: EdgeInsets.only(left: isInterview ? 13 : 12, right: 6),

          child: Row(
            children: [
              // Icône de la mallette ou du calendrier.
              Container(
                width: 38,
                height: 38,

                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),

                  gradient: isInterview
                      ? null
                      : WelcomeIllustration._jewelGradient,

                  color: isInterview
                      ? (isDark
                            ? const Color(0xFF204F4B)
                            : const Color(0xFFDBF8F1))
                      : null,
                ),

                child: Icon(
                  isInterview
                      ? Icons.date_range_outlined
                      : Icons.business_center_outlined,

                  size: 21,

                  color: isInterview
                      ? (isDark
                            ? const Color(0xFF77F1D0)
                            : const Color(0xFF08785B))
                      : Colors.white,
                ),
              ),

              const SizedBox(width: 10),

              // Informations fictives de la maquette.
              Expanded(
                // Adapter automatiquement les textes décoratifs
                // à l'espace réellement disponible dans la carte.
                //
                // Les dimensions originales sont conservées
                // lorsque le contenu tient normalement.
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,

                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      // Titre de la carte.
                      Text(
                        isInterview ? 'Entretien' : 'Data Analyst',

                        // Empêcher un retour à la ligne
                        // qui augmenterait la hauteur de la carte.
                        maxLines: 1,
                        softWrap: false,

                        style: text.bodyMedium?.copyWith(
                          fontSize: isInterview ? 14.5 : 13.7,
                          fontWeight: const FontWeight(680),
                          letterSpacing: -0.32,
                          height: 1.2,
                          color: titleColor,
                        ),
                      ),

                      const SizedBox(height: 2),

                      // Informations secondaires.
                      Text(
                        isInterview ? 'Demain à 10 h' : 'Bamako · CDI',

                        maxLines: 1,
                        softWrap: false,

                        style: text.bodySmall?.copyWith(
                          fontSize: isInterview ? 12.6 : 12.1,
                          fontWeight: const FontWeight(500),
                          letterSpacing: -0.19,
                          height: 1.2,
                          color: subtitleColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// DESSIN DU HALO, DES ORBITES ET DES ÉTOILES
// ============================================================

/// Dessine les éléments vectoriels autour du motif original.
///
/// Aucun fichier SVG supplémentaire ni aucune dépendance
/// externe ne sont nécessaires.
class _WelcomeOrbitPainter extends CustomPainter {
  const _WelcomeOrbitPainter({required this.isDark});

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    // --------------------------------------------------------
    // 1. Halo lumineux derrière l'anneau
    // --------------------------------------------------------

    const Rect halo = Rect.fromLTWH(6, 1, 428, 404);

    final Paint haloPaint = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0x6099A9FF), Color(0x0099A9FF)],
      ).createShader(halo);

    canvas.drawOval(halo, haloPaint);

    // --------------------------------------------------------
    // 2. Trois orbites inclinées
    // --------------------------------------------------------

    final Paint orbitPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15
      ..color = isDark ? const Color(0x6BA5A7F9) : const Color(0x808986EC);

    // Chaque orbite tourne autour du même centre.
    void drawOrbit(double radiusX, double radiusY, double angle) {
      canvas.save();

      canvas.translate(215, 206);
      canvas.rotate(angle * math.pi / 180);

      canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: radiusX * 2,
          height: radiusY * 2,
        ),
        orbitPaint,
      );

      canvas.restore();
    }

    drawOrbit(153, 115, -28);
    drawOrbit(197, 127, -32);
    drawOrbit(208, 137, 31);

    // Léger voile coloré derrière le motif.
    canvas.drawCircle(
      const Offset(212, 192),
      145,
      Paint()
        ..color = isDark ? const Color(0x1F626AE0) : const Color(0x1FE1E1FF),
    );

    // --------------------------------------------------------
    // 3. Étoiles de la composition originale
    // --------------------------------------------------------

    final Color largeStar = isDark
        ? const Color(0xFFCDD8FF)
        : const Color(0xFF5A4EED);

    final Color smallStar = isDark
        ? const Color(0xFFB8BEFF)
        : const Color(0xFF463CCF);

    void drawStar(double x, double y, double scale, Color color) {
      canvas.save();

      canvas.translate(x, y);
      canvas.scale(scale);

      // Reproduction du tracé vectoriel de l'étoile du SVG.
      final Path star = Path()
        ..moveTo(0, -10)
        ..quadraticBezierTo(1, -1, 10, 0)
        ..quadraticBezierTo(1, 1, 0, 10)
        ..quadraticBezierTo(-1, 1, -10, 0)
        ..quadraticBezierTo(-1, -1, 0, -10)
        ..close();

      canvas.drawPath(star, Paint()..color = color);

      canvas.restore();
    }

    drawStar(324, 44, 1, largeStar);
    drawStar(340, 51, 0.46, smallStar);
    drawStar(77, 260, 0.9, smallStar);
    drawStar(64, 272, 0.4, smallStar);
  }

  @override
  bool shouldRepaint(covariant _WelcomeOrbitPainter oldDelegate) {
    // Redessiner uniquement lorsque le thème change.
    return oldDelegate.isDark != isDark;
  }
}
