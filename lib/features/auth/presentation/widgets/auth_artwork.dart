import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// ============================================================
/// LOGO GOOGLE
/// ============================================================
///
/// Reprise des tracés vectoriels présents dans les maquettes.
/// Aucune image distante et aucune dépendance supplémentaire.

class AuthGoogleLogo extends StatelessWidget {
  const AuthGoogleLogo({super.key});

  @override
  Widget build(BuildContext context) {
    return const ExcludeSemantics(
      child: SizedBox.square(
        dimension: 23,
        child: CustomPaint(painter: _GooglePainter()),
      ),
    );
  }
}

class _GooglePainter extends CustomPainter {
  const _GooglePainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();

    // Les coordonnées originales utilisent un repère de 24 × 24.
    canvas.scale(size.width / 24, size.height / 24);

    final paint = Paint()..isAntiAlias = true;

    // Partie bleue.
    final blue = Path()
      ..moveTo(22.56, 12.25)
      ..cubicTo(22.56, 11.47, 22.49, 10.72, 22.36, 10)
      ..lineTo(12, 10)
      ..lineTo(12, 14.26)
      ..lineTo(17.92, 14.26)
      ..cubicTo(17.65, 15.61, 16.89, 16.76, 15.72, 17.58)
      ..lineTo(15.72, 20.34)
      ..lineTo(19.29, 20.34)
      ..cubicTo(21.38, 18.41, 22.56, 15.57, 22.56, 12.25)
      ..close();

    canvas.drawPath(blue, paint..color = const Color(0xFF4285F4));

    // Partie verte.
    final green = Path()
      ..moveTo(12, 23)
      ..cubicTo(14.97, 23, 17.46, 22.02, 19.29, 20.34)
      ..lineTo(15.72, 17.58)
      ..cubicTo(14.74, 18.24, 13.49, 18.64, 12, 18.64)
      ..cubicTo(9.14, 18.64, 6.71, 16.71, 5.84, 14.11)
      ..lineTo(2.18, 14.11)
      ..lineTo(2.18, 16.95)
      ..cubicTo(4, 20.56, 7.71, 23, 12, 23)
      ..close();

    canvas.drawPath(green, paint..color = const Color(0xFF34A853));

    // Partie jaune.
    final yellow = Path()
      ..moveTo(5.84, 14.09)
      ..cubicTo(5.62, 13.43, 5.5, 12.73, 5.5, 12)
      ..cubicTo(5.5, 11.27, 5.62, 10.57, 5.84, 9.91)
      ..lineTo(5.84, 7.07)
      ..lineTo(2.18, 7.07)
      ..cubicTo(1.42, 8.55, 1, 10.23, 1, 12)
      ..cubicTo(1, 13.77, 1.42, 15.45, 2.18, 16.93)
      ..close();

    canvas.drawPath(yellow, paint..color = const Color(0xFFFBBC05));

    // Partie rouge.
    final red = Path()
      ..moveTo(12, 5.38)
      ..cubicTo(13.62, 5.38, 15.06, 5.94, 16.2, 7.02)
      ..lineTo(19.35, 3.87)
      ..cubicTo(17.44, 2.09, 14.97, 1, 12, 1)
      ..cubicTo(7.71, 1, 4, 3.44, 2.18, 7.07)
      ..lineTo(5.84, 9.91)
      ..cubicTo(6.71, 7.31, 9.14, 5.38, 12, 5.38)
      ..close();

    canvas.drawPath(red, paint..color = const Color(0xFFEA4335));

    canvas.restore();
  }

  // Le logo est entièrement statique.
  @override
  bool shouldRepaint(_GooglePainter oldDelegate) => false;
}

/// ============================================================
/// ILLUSTRATION DE RÉCUPÉRATION
/// ============================================================
///
/// Lot 02, vue 04.
/// Le médaillon, les orbites et la clé sont dessinés par Flutter.

class AuthRecoveryArtwork extends StatelessWidget {
  const AuthRecoveryArtwork({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ExcludeSemantics(
      child: SizedBox(
        height: 210,
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,

            child: SizedBox(
              width: 310,
              height: 210,

              child: CustomPaint(painter: _RecoveryPainter(isDark)),
            ),
          ),
        ),
      ),
    );
  }
}

class _RecoveryPainter extends CustomPainter {
  const _RecoveryPainter(this.isDark);

  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) {
    // Placer l'origine au centre de l'illustration.
    canvas.translate(size.width / 2, size.height / 2);

    const center = Offset.zero;

    // --------------------------------------------------------
    // 1. Halo lumineux
    // --------------------------------------------------------

    final haloRect = Rect.fromCenter(center: center, width: 300, height: 205);

    canvas.drawOval(
      haloRect,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF99A9FF).withValues(alpha: isDark ? 0.19 : 0.30),
            const Color(0x0099A9FF),
          ],
        ).createShader(haloRect),
    );

    // --------------------------------------------------------
    // 2. Orbites décoratives
    // --------------------------------------------------------

    void drawOrbit(double angle, double width, double height, Color color) {
      canvas.save();

      canvas.rotate(angle * math.pi / 180);

      canvas.drawOval(
        Rect.fromCenter(center: center, width: width, height: height),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = color,
      );

      canvas.restore();
    }

    drawOrbit(
      -20,
      208,
      94,
      isDark ? const Color(0x96A3ACFF) : const Color(0x968F8AF3),
    );

    drawOrbit(
      21,
      224,
      90,
      isDark ? const Color(0x80C4C7FF) : const Color(0x80ACA5F2),
    );

    // --------------------------------------------------------
    // 3. Médaillon extérieur
    // --------------------------------------------------------

    final outer = Path()..addOval(Rect.fromCircle(center: center, radius: 69));

    canvas.drawShadow(outer, const Color(0x44211A73), 12, true);

    canvas.drawCircle(
      center,
      69,
      Paint()
        ..color = isDark ? const Color(0xD124264B) : const Color(0xD9FFFFFF),
    );

    canvas.drawCircle(
      center,
      69,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4
        ..color = Colors.white.withValues(alpha: isDark ? 0.22 : 0.85),
    );

    // --------------------------------------------------------
    // 4. Cœur indigo
    // --------------------------------------------------------

    final jewelRect = Rect.fromCircle(center: center, radius: 54);

    canvas.drawCircle(
      center,
      54,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment(0.8, 0.84),
          colors: [Color(0xFF6860F6), Color(0xFF5248D8), Color(0xFF2D2A95)],
        ).createShader(jewelRect),
    );

    // Reflet supérieur discret.
    final reflection = Rect.fromCenter(
      center: const Offset(0, -19),
      width: 82,
      height: 62,
    );

    canvas.drawOval(
      reflection,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x55FFFFFF), Color(0x00FFFFFF)],
        ).createShader(reflection),
    );

    // --------------------------------------------------------
    // 5. Clé blanche issue du SVG original
    // --------------------------------------------------------

    final keyPath = Path()
      ..moveTo(-3, -3)
      ..arcToPoint(
        const Offset(4, 5),
        radius: const Radius.circular(14),
        largeArc: true,
        clockwise: true,
      )
      ..lineTo(-12, 21)
      ..lineTo(-21, 21)
      ..lineTo(-21, 13)
      ..lineTo(-16, 8)
      ..lineTo(-11, 8)
      ..lineTo(-11, 3)
      ..lineTo(-8, 3)
      ..close();

    canvas.drawPath(
      keyPath,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    canvas.drawCircle(const Offset(12, -11), 3, Paint()..color = Colors.white);

    // --------------------------------------------------------
    // 6. Petites étoiles fixes
    // --------------------------------------------------------

    void drawStar(double x, double y, double scale) {
      canvas.save();

      canvas.translate(x, y);
      canvas.scale(scale);

      final star = Path()
        ..moveTo(0, -10)
        ..quadraticBezierTo(1, -1, 10, 0)
        ..quadraticBezierTo(1, 1, 0, 10)
        ..quadraticBezierTo(-1, 1, -10, 0)
        ..quadraticBezierTo(-1, -1, 0, -10)
        ..close();

      canvas.drawPath(
        star,
        Paint()
          ..color = isDark ? const Color(0xFFB8BEFF) : const Color(0xFF4F46E5),
      );

      canvas.restore();
    }

    drawStar(-80, -41, 0.8);
    drawStar(-91, -31, 0.38);
    drawStar(84, 24, 0.7);
    drawStar(93, 16, 0.34);
  }

  // Redessiner uniquement lorsque le thème change.
  @override
  bool shouldRepaint(_RecoveryPainter oldDelegate) {
    return oldDelegate.isDark != isDark;
  }
}
