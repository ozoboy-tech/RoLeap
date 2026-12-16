import 'package:material_ui/material_ui.dart';

import 'auth_artwork.dart';

/// ============================================================
/// PANNEAU TRANSLUCIDE
/// ============================================================

class AuthPanel extends StatelessWidget {
  const AuthPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20),

      // La hauteur s'adapte au contenu, notamment aux erreurs.
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 21),

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),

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
            color: dark ? const Color(0x26050517) : const Color(0x12353480),
            blurRadius: 20,
            offset: const Offset(0, 5),
          ),
        ],
      ),

      child: child,
    );
  }
}

/// ============================================================
/// BOUTONS GOOGLE ET APPLE
/// ============================================================

class AuthProviderButton extends StatelessWidget {
  const AuthProviderButton({
    super.key,
    required this.google,
    required this.onPressed,
  });

  final bool google;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    final background = dark
        ? google
              ? const Color(0xFF16171D)
              : const Color(0xFF08080C)
        : Colors.white;

    final foreground = dark ? Colors.white : const Color(0xFF141622);

    return OutlinedButton(
      onPressed: onPressed,

      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 54),

        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),

        backgroundColor: background,
        foregroundColor: foreground,
        disabledForegroundColor: dark
            ? const Color(0xFFC9CBE6)
            : const Color(0xFF545572),
        elevation: 0,

        side: BorderSide(
          color: dark ? const Color(0xFF777A97) : const Color(0xFFA7ABBF),
        ),

        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),

        textStyle: const TextStyle(
          fontFamily: 'Inter',
          fontSize: 15.8,
          fontWeight: FontWeight(570),
          letterSpacing: -0.30,
          height: 1.3,
        ),
      ),

      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,

        children: [
          if (google)
            const AuthGoogleLogo()
          else
            Icon(
              Icons.apple,
              size: 26,
              color: onPressed == null
                  ? null
                  : (dark ? Colors.white : Colors.black),
            ),

          const SizedBox(width: 18),

          Flexible(
            child: Text(
              google
                  ? 'Continuer avec Google'
                  : onPressed == null
                  ? 'Apple indisponible'
                  : 'Continuer avec Apple',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

/// ============================================================
/// SÉPARATEUR ENTRE LES FOURNISSEURS ET L'E-MAIL
/// ============================================================

class AuthSeparator extends StatelessWidget {
  const AuthSeparator({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;

    final lineColor = dark ? const Color(0xFF545979) : const Color(0xFFCFD2E7);

    return Row(
      children: [
        Expanded(child: Divider(color: lineColor)),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),

          child: Text(
            'ou par e-mail',

            style: TextStyle(
              fontSize: 13.7,
              fontWeight: const FontWeight(490),
              letterSpacing: -0.22,
              height: 1.4,

              color: dark ? const Color(0xFFC9CBE6) : const Color(0xFF545572),
            ),
          ),
        ),

        Expanded(child: Divider(color: lineColor)),
      ],
    );
  }
}

/// ============================================================
/// CHAMP DE SAISIE RÉUTILISABLE
/// ============================================================

class AuthField extends StatelessWidget {
  const AuthField({
    super.key,
    required this.label,
    required this.hint,
    required this.controller,
    required this.validator,
    required this.onSubmitted,
    this.focusNode,
    this.password = false,
    this.visible = false,
    this.onToggle,
    this.lastField = false,
  });

  final String label;
  final String hint;

  final TextEditingController controller;
  final FocusNode? focusNode;

  final FormFieldValidator<String> validator;
  final VoidCallback onSubmitted;

  // Paramètres spécifiques au mot de passe.
  final bool password;
  final bool visible;
  final VoidCallback? onToggle;

  // Déterminer l'action affichée sur le clavier.
  final bool lastField;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;

    final mainColor = dark ? const Color(0xFFFAFAFF) : const Color(0xFF101128);

    final secondaryColor = dark
        ? const Color(0xFFC9CBE6)
        : const Color(0xFF545572);

    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),

      borderSide: BorderSide(
        color: dark ? const Color(0xFF555979) : const Color(0xFFC9CDE1),
        width: 1.1,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        // Libellé permanent, toujours visible pendant la saisie.
        Text(
          label,

          style: TextStyle(
            fontSize: 14.4,
            height: 20 / 14.4,
            fontWeight: const FontWeight(620),
            letterSpacing: -0.20,
            color: mainColor,
          ),
        ),

        const SizedBox(height: 8),

        Semantics(
          label: label,

          child: TextFormField(
            controller: controller,
            focusNode: focusNode,

            // Un mot de passe est masqué par défaut.
            obscureText: password && !visible,

            // Préserver exactement les caractères saisis.
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,

            smartDashesType: SmartDashesType.disabled,
            smartQuotesType: SmartQuotesType.disabled,

            // Pas de remplissage automatique pendant le prototype.
            autofillHints: null,

            keyboardType: password
                ? TextInputType.visiblePassword
                : TextInputType.emailAddress,

            textInputAction: lastField
                ? TextInputAction.done
                : TextInputAction.next,

            validator: validator,

            // Les erreurs apparaissent lors de la validation.
            // Elles se corrigent ensuite au fil de la saisie.
            autovalidateMode: AutovalidateMode.onUserInteractionIfError,

            onFieldSubmitted: (_) {
              onSubmitted();
            },

            onTapOutside: (_) {
              FocusScope.of(context).unfocus();
            },

            style: TextStyle(
              fontSize: 15.6,
              fontWeight: const FontWeight(515),
              letterSpacing: -0.20,
              height: 1.3,
              color: mainColor,
            ),

            decoration: InputDecoration(
              hintText: hint,
              hintFadeDuration: Duration.zero,

              hintStyle: TextStyle(
                fontSize: 15.6,
                fontWeight: const FontWeight(440),
                letterSpacing: -0.20,

                color: dark ? const Color(0xFFB5B9D6) : const Color(0xFF656A83),
              ),

              filled: true,

              fillColor: dark
                  ? const Color(0xFF191B35)
                  : const Color(0xFFFCFDFF),

              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 16,
              ),

              prefixIcon: Icon(
                password
                    ? Icons.lock_outline_rounded
                    : Icons.mail_outline_rounded,
                size: 21,
                color: secondaryColor,
              ),

              // Le bouton œil appartient uniquement
              // aux champs de mot de passe.
              suffixIcon: password
                  ? IconButton(
                      onPressed: onToggle,

                      tooltip: visible
                          ? 'Masquer le mot de passe'
                          : 'Afficher le mot de passe',

                      icon: Icon(
                        visible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 22,
                        color: secondaryColor,
                      ),
                    )
                  : null,

              border: border,
              enabledBorder: border,

              focusedBorder: border.copyWith(
                borderSide: BorderSide(
                  color: theme.colorScheme.primary,
                  width: 1.8,
                ),
              ),

              errorBorder: border.copyWith(
                borderSide: BorderSide(color: theme.colorScheme.error),
              ),

              focusedErrorBorder: border.copyWith(
                borderSide: BorderSide(
                  color: theme.colorScheme.error,
                  width: 1.8,
                ),
              ),

              errorMaxLines: 3,
            ),
          ),
        ),
      ],
    );
  }
}
