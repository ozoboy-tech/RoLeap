import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/roleap_background.dart';
import '../../../shared/widgets/roleap_primary_button.dart';
import 'auth_controller.dart';
import 'widgets/auth_components.dart';

/// États transitoires et diagnostic d'Accès sans dépôt de profil.
class AccessStatusScreen extends StatelessWidget {
  const AccessStatusScreen({super.key, this.controller});

  final AuthController? controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final access = controller;
    final user = access?.account;
    final title = switch (access?.page) {
      null => 'Configuration indisponible',
      AccessPage.connected => 'Vous êtes connecté',
      AccessPage.unavailable => 'Session à vérifier',
      AccessPage.closing =>
        access!.busy ? 'Déconnexion…' : 'Déconnexion à terminer',
      _ => 'Vérification du compte…',
    };
    final providers =
        user?.providers
            .map(
              (name) => switch (name) {
                'google' => 'Google',
                'apple' => 'Apple',
                'email' => 'E-mail',
                _ => '',
              },
            )
            .where((label) => label.isNotEmpty)
            .join(' · ') ??
        '';

    return Scaffold(
      body: RoLeapBackground(
        lightOpacity: 0.26,
        darkOpacity: 0.24,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 430),
                child: Column(
                  children: [
                    Image.asset(
                      dark
                          ? 'assets/roleap/horizontal_sombre.png'
                          : 'assets/roleap/horizontal_clair.png',
                      width: 150,
                      semanticLabel: 'RoLeap',
                    ),
                    const SizedBox(height: 40),
                    AuthPanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (user != null) ...[
                            Icon(
                              Icons.check_circle_outline_rounded,
                              size: 48,
                              color: theme.colorScheme.primary,
                            ),
                            const SizedBox(height: 16),
                          ],
                          Semantics(
                            header: true,
                            liveRegion: true,
                            child: Text(
                              title,
                              style: theme.textTheme.headlineSmall,
                              textAlign: TextAlign.center,
                            ),
                          ),
                          if (user != null) ...[
                            const SizedBox(height: 12),
                            Text(
                              user.email,
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyLarge,
                            ),
                            if (providers.isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(providers, textAlign: TextAlign.center),
                            ],
                            const SizedBox(height: 32),
                            RoLeapPrimaryButton(
                              label: 'Se déconnecter',
                              onPressed: access!.logout,
                            ),
                          ] else if (access == null) ...[
                            const SizedBox(height: 16),
                            const Text(
                              'Relancez RoLeap avec la configuration de développement ou de test.',
                              textAlign: TextAlign.center,
                            ),
                          ] else if (!access.busy) ...[
                            const SizedBox(height: 16),
                            Text(
                              access.error?.message ??
                                  'Vérifiez votre connexion et réessayez.',
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 24),
                            RoLeapPrimaryButton(
                              label: 'Réessayer',
                              onPressed: access.page == AccessPage.closing
                                  ? access.logout
                                  : access.restore,
                            ),
                            if (access.page == AccessPage.unavailable)
                              TextButton(
                                onPressed: access.logout,
                                child: const Text('Se déconnecter'),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// L'attente est explicite. L'utilisateur peut quitter le navigateur sans
/// que RoLeap interprète son retour au premier plan comme une réussite.
class AccessOverlay extends StatelessWidget {
  const AccessOverlay({super.key, required this.child, required this.access});
  final Widget child;
  final AuthController access;

  @override
  Widget build(BuildContext context) {
    final provider = access.provider;
    if (provider == null && !access.busy) return child;
    return Stack(
      fit: StackFit.expand,
      children: [
        ExcludeSemantics(child: AbsorbPointer(child: child)),
        const ModalBarrier(dismissible: false, color: Color(0x520A0B21)),
        SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Material(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(18),
                child: Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          provider == null || access.busy
                              ? 'Veuillez patienter…'
                              : 'Connexion avec ${provider.label} en cours…',
                          textAlign: TextAlign.center,
                        ),
                      ),
                      if (provider != null && !access.busy) ...[
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: access.cancelProvider,
                          child: const Text('Annuler la connexion'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
