import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:material_ui/material_ui.dart';

import '../../features/auth/presentation/auth_screen.dart';

/// Navigation centralisée du module Accès.
///
/// Les différentes pages ne reçoivent aucune information
/// confidentielle dans leurs noms de routes.
abstract final class AuthNavigation {
  static void openSignUp(BuildContext context) {
    _open(context, AuthMode.signUp);
  }

  static void openSignIn(BuildContext context) {
    _open(context, AuthMode.signIn);
  }

  static void _open(
    BuildContext context,
    AuthMode mode, {
    String email = '',
    AuthNotice? notice,
  }) {
    // Bloquer les doubles appuis pendant une transition.
    if (ModalRoute.of(context)?.isCurrent != true) {
      return;
    }

    // Les écrans qui simulent l'utilisation d'un lien
    // de récupération restent limités au développement.
    //
    // Une future intégration devra vérifier le véritable lien
    // et la session de récupération avant d'autoriser la suite.
    if (!kDebugMode &&
        (mode == AuthMode.inbox ||
            mode == AuthMode.newPassword ||
            notice != null)) {
      return;
    }

    final navigator = Navigator.of(context);

    final reduceMotion = MediaQuery.disableAnimationsOf(context);

    // Noms techniques sans adresse e-mail ni mot de passe.
    final name = switch (mode) {
      AuthMode.signUp => '/auth/sign-up',
      AuthMode.signIn => '/auth/sign-in',
      AuthMode.recovery => '/auth/recovery',
      AuthMode.inbox => '/auth/check-email',
      AuthMode.newPassword => '/auth/new-password',
    };

    final settings = RouteSettings(name: name);

    Widget buildScreen(BuildContext routeContext) {
      return AuthScreen(
        mode: mode,
        initialEmail: email,
        notice: notice,

        onNavigate: (destination, currentEmail, feedback) {
          _open(
            routeContext,
            destination,
            email: currentEmail,
            notice: feedback,
          );
        },
      );
    }

    // Respecter la réduction des animations du système.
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

    // Les écrans d'inscription et de connexion repartent
    // toujours du premier écran Bienvenue.
    //
    // Ainsi, après la récupération, le bouton Retour
    // ne rouvre pas les anciens formulaires de mot de passe.
    if (mode == AuthMode.signUp || mode == AuthMode.signIn) {
      navigator.pushAndRemoveUntil<void>(
        route,
        (previousRoute) => previousRoute.isFirst,
      );

      return;
    }

    // Conserver les étapes intermédiaires pour permettre
    // de corriger une adresse ou de revenir en arrière.
    navigator.push<void>(route);
  }
}
