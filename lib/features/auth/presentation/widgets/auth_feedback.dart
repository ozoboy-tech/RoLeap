import 'package:material_ui/material_ui.dart';

/// ============================================================
/// MESSAGES DU PARCOURS D'ACCÈS
/// ============================================================

/// Les confirmations et annulations sont représentées
/// par des états explicites.
enum AuthNotice { passwordChanged, googleCancelled, appleCancelled }

/// Bandeau intégré à l'écran de connexion.
///
/// Références graphiques du lot 02, vues 07 et 08.
class AuthNoticeBanner extends StatelessWidget {
  const AuthNoticeBanner({super.key, required this.notice});

  final AuthNotice notice;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    final success = notice == AuthNotice.passwordChanged;

    final message = switch (notice) {
      AuthNotice.passwordChanged => 'Mot de passe modifié. Connectez-vous.',

      AuthNotice.googleCancelled => 'Connexion avec Google annulée.',

      AuthNotice.appleCancelled => 'Connexion avec Apple annulée.',
    };

    // Couleurs directement relevées dans les SVG validés.
    final background = success
        ? dark
              ? const Color(0xFF163D3D)
              : const Color(0xFFDBF7ED)
        : dark
        ? const Color(0xFF303265)
        : const Color(0xFFE3E4FF);

    final foreground = success
        ? dark
              ? const Color(0xFF8AF5D6)
              : const Color(0xFF08644C)
        : dark
        ? const Color(0xFFDADEFF)
        : const Color(0xFF37309F);

    // Permettre au lecteur d'écran d'annoncer le résultat.
    return Semantics(
      liveRegion: true,

      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 21),

        constraints: const BoxConstraints(minHeight: 50),

        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),

        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(15),
        ),

        child: Row(
          children: [
            Icon(
              success ? Icons.check_rounded : Icons.info_outline,
              size: 21,
              color: foreground,
            ),

            const SizedBox(width: 11),

            Expanded(
              child: Text(
                message,

                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.23,
                  height: 1.35,
                  color: foreground,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// ============================================================
/// CARTE DE L'ADRESSE DE RÉCUPÉRATION
/// ============================================================

/// Affiche l'adresse saisie sur la vue précédente.
///
/// Le bouton Modifier permet de retrouver le formulaire
/// avec son adresse toujours présente.
class AuthEmailCard extends StatelessWidget {
  const AuthEmailCard({super.key, required this.email, required this.onEdit});

  final String email;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    final primary = dark ? const Color(0xFFFAFAFF) : const Color(0xFF101128);

    final secondary = dark ? const Color(0xFFC9CBE6) : const Color(0xFF545572);

    final link = dark ? const Color(0xFFB9BFFF) : const Color(0xFF483DD6);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 35),

      constraints: const BoxConstraints(minHeight: 67),

      padding: const EdgeInsets.only(left: 17, right: 8, top: 8, bottom: 8),

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(19),

        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,

          colors: dark
              ? const [Color(0xCF313459), Color(0xD1212345), Color(0xBD292A51)]
              : const [Color(0xF0FFFFFF), Color(0xBDFFFFFF), Color(0xC2FAFAFF)],
        ),

        border: Border.all(
          color: Colors.white.withValues(alpha: dark ? 0.22 : 0.85),
          width: 1.3,
        ),

        boxShadow: [
          BoxShadow(
            color: dark ? const Color(0x20050517) : const Color(0x12353480),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),

      child: Row(
        children: [
          Icon(Icons.mail_outline_rounded, size: 21, color: secondary),

          const SizedBox(width: 12),

          // Une adresse longue peut occuper plusieurs lignes.
          Expanded(
            child: Text(
              email,

              style: TextStyle(
                fontSize: 15,
                fontWeight: const FontWeight(580),
                letterSpacing: -0.28,
                height: 1.35,
                color: primary,
              ),
            ),
          ),

          const SizedBox(width: 5),

          TextButton(
            onPressed: onEdit,

            style: TextButton.styleFrom(
              foregroundColor: link,

              padding: const EdgeInsets.symmetric(horizontal: 8),

              textStyle: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 14.5,
                fontWeight: FontWeight(655),
                letterSpacing: -0.18,
              ),
            ),

            child: const Text('Modifier'),
          ),
        ],
      ),
    );
  }
}
