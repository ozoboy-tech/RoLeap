import 'package:app_links/app_links.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import 'app/config/supabase_config.dart';
import 'app/navigation/auth_navigation.dart';
import 'app/navigation/profile_gate.dart';
import 'app/theme/roleap_theme.dart';
import 'features/applications/data/supabase_application_repository.dart';
import 'features/applications/domain/application.dart';
import 'features/auth/data/supabase_auth_service.dart';
import 'features/auth/domain/auth_service.dart';
import 'features/auth/presentation/access_status_screen.dart';
import 'features/auth/presentation/auth_controller.dart';
import 'features/auth/presentation/auth_screen.dart';
import 'features/auth/presentation/welcome_screen.dart';
import 'features/opportunities/data/supabase_offer_repository.dart';
import 'features/opportunities/domain/offer.dart';
import 'features/profile/data/supabase_profile_repository.dart';
import 'features/profile/domain/profile.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final links = AppLinks();
  AuthService? service;
  try {
    service = await SupabaseAuthService.connect(await SupabaseConfig.load());
  } catch (_) {
    // Aucun projet de secours ni donnée de configuration dans les journaux.
  }
  runApp(
    RoLeapApp(
      service: service,
      applications: service == null
          ? null
          : SupabaseApplicationRepository(Supabase.instance.client),
      offers: service == null
          ? null
          : SupabaseOfferRepository(Supabase.instance.client),
      profiles: service == null
          ? null
          : SupabaseProfileRepository(Supabase.instance.client),
      links: links.uriLinkStream,
    ),
  );
}

class RoLeapApp extends StatefulWidget {
  const RoLeapApp({
    super.key,
    required this.service,
    this.profiles,
    this.offers,
    this.applications,
    this.links = const Stream.empty(),
  });
  final AuthService? service;
  final ProfileRepository? profiles;
  final ApplicationRepository? applications;
  final OfferRepository? offers;
  final Stream<Uri> links;

  @override
  State<RoLeapApp> createState() => _RoLeapAppState();
}

class _RoLeapAppState extends State<RoLeapApp> {
  AuthController? _controller;
  final _messenger = GlobalKey<ScaffoldMessengerState>();
  int _lastMessage = 0;

  @override
  void initState() {
    super.initState();
    final service = widget.service;
    if (service != null) {
      _controller = AuthController(service, widget.links)
        ..addListener(_changed);
    }
  }

  void _changed() {
    final access = _controller!;
    setState(() {});
    if (access.error == null || _lastMessage == access.messageId) return;
    _lastMessage = access.messageId;
    if (access.page == AccessPage.unavailable) return;
    final message = access.error!.message;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _messenger.currentState
        ?..removeCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(message)),
          snackBarAnimationStyle: AnimationStyle.noAnimation,
        );
    });
  }

  @override
  void dispose() {
    _controller?.removeListener(_changed);
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final access = _controller;
    final app = MaterialApp(
      title: 'RoLeap',
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      scaffoldMessengerKey: _messenger,
      theme: RoLeapTheme.light,
      darkTheme: RoLeapTheme.dark,
      themeMode: ThemeMode.system,
      themeAnimationStyle: AnimationStyle.noAnimation,
      // Le changement de clé détruit aussi l'historique du navigateur.
      navigatorKey: _navigatorKey(access?.revision ?? 0),
      initialRoute: '/',
      home: switch (access?.page) {
        AccessPage.public => _PublicHome(access: access!),
        AccessPage.connected when widget.profiles != null => ProfileGate(
          key: ValueKey(access!.revision),
          access: access,
          repository: widget.profiles!,
          offers: widget.offers,
          applications: widget.applications,
        ),
        AccessPage.recovery => AuthScreen(
          mode: AuthMode.newPassword,
          onNavigate: (_, _, _) => access!.logout(),
        ),
        _ => AccessStatusScreen(controller: access),
      },
      builder: (context, child) {
        if (access == null ||
            access.page == AccessPage.checking ||
            access.page == AccessPage.closing) {
          return child!;
        }
        return AccessOverlay(access: access, child: child!);
      },
    );
    return access == null ? app : AuthScope(controller: access, child: app);
  }

  int? _revision;
  GlobalKey<NavigatorState>? _navigator;

  GlobalKey<NavigatorState> _navigatorKey(int revision) {
    if (_revision != revision) {
      _revision = revision;
      _navigator = GlobalKey<NavigatorState>();
    }
    return _navigator!;
  }
}

/// Après une annulation ou un changement de mot de passe, le bouton
/// Retour de la connexion retrouve uniquement l'écran Bienvenue.
class _PublicHome extends StatefulWidget {
  const _PublicHome({required this.access});
  final AuthController access;

  @override
  State<_PublicHome> createState() => _PublicHomeState();
}

class _PublicHomeState extends State<_PublicHome> {
  @override
  void initState() {
    super.initState();
    final access = widget.access;
    if (access.notice != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          AuthNavigation.openSignIn(
            context,
            email: access.loginEmail,
            notice: access.notice,
          );
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => const WelcomeScreen();
}
