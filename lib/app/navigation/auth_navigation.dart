import 'package:material_ui/material_ui.dart';

import '../../features/auth/presentation/auth_screen.dart';

/// Centralise les déplacements dans le parcours d'accès.
///
/// Les écrans ne manipulent pas directement les routes
/// et ne transmettent jamais de mot de passe.
abstract final class AuthNavigation {
  // Ouvrir l'inscription depuis Bienvenue.
  static void openSignUp(BuildContext context) {
    _open(context, AuthMode.signUp);
  }

  // Ouvrir la connexion depuis Bienvenue.
  static void openSignIn(BuildContext context) {
    _open(context, AuthMode.signIn);
  }

  // ==========================================================
  // CONSTRUCTION COMMUNE DES ROUTES
  // ==========================================================

  static void _open(
    BuildContext context,
    AuthMode mode, {
    String email = '',
    bool replace = false,
  }) {
    // Ignorer les doubles appuis pendant une navigation.
    if (ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    final navigator = Navigator.of(context);

    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    // Les noms de routes ne contiennent aucune donnée personnelle.
    final routeName = switch (mode) {
      AuthMode.signUp => '/auth/sign-up',
      AuthMode.signIn => '/auth/sign-in',
      AuthMode.recovery => '/auth/recovery',
    };

    final settings = RouteSettings(name: routeName);

    // Construire l'écran demandé.
    Widget buildScreen(BuildContext routeContext) {
      return AuthScreen(
        mode: mode,
        initialEmail: email,

        onNavigate: (destination, currentEmail) {
          _open(
            routeContext,
            destination,
            email: currentEmail,

            // L'inscription et la connexion se remplacent.
            // Cela évite d'accumuler inutilement les écrans.
            //
            // La récupération conserve la connexion derrière elle
            // afin que le bouton Retour fonctionne naturellement.
            replace: destination != AuthMode.recovery,
          );
        },
      );
    }

    // Respecter les préférences d'accessibilité du téléphone.
    final Route<void> route = reduceMotion
        ? PageRouteBuilder<void>(
            settings: settings,
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
            pageBuilder: (context, animation, secondaryAnimation) {
              return buildScreen(context);
            },
          )
        : MaterialPageRoute<void>(settings: settings, builder: buildScreen);

    if (replace) {
      navigator.pushReplacement<void, void>(route);
    } else {
      navigator.push<void>(route);
    }
  }
}
