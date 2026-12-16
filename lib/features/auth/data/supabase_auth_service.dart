import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' show ClientException;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../app/config/supabase_config.dart';
import '../../../core/supabase/mobile_auth_store.dart';
import '../../../core/supabase/mobile_http_client.dart';
import '../../../core/supabase/roleap_supabase.dart';
import '../domain/auth_service.dart';

final class SupabaseAuthService implements AuthService {
  SupabaseAuthService(
    this._auth,
    this._store,
    this._settings, {
    this.appleEnabled = const bool.fromEnvironment('ROLEAP_ENABLE_APPLE'),
  }) {
    _events = _auth.onAuthStateChange.listen(
      _onEvent,
      onError: (Object _) {
        // Une interruption réseau ne supprime pas la session sur le serveur.
        // Bloquer l'accès si le SDK n'a plus de session utilisable.
        if (_active && (_auth.currentSession?.isExpired ?? true)) {
          _invalidate();
        }
      },
    );
  }

  static Future<SupabaseAuthService> connect(SupabaseConfig config) async {
    final store = MobileAuthStore(config.projectRef);
    final supabase = await Supabase.initialize(
      url: config.url,
      publishableKey: config.publishableKey,
      debug: false,
      httpClient: MobileHttpClient(config.host),
      authOptions: FlutterAuthClientOptions(
        authFlowType: AuthFlowType.pkce,
        pkceAsyncStorage: store,
        // Pas de session en clair dans les préférences du téléphone.
        persistSession: false,
        autoRefreshToken: true,
        // Un seul lecteur de liens, avec contrôle de la destination.
        detectSessionInUri: false,
      ),
    );
    return SupabaseAuthService(
      supabase.client.auth,
      store,
      () => RoLeapSupabase.readAuthSettings(config),
    );
  }

  final GoTrueClient _auth;
  // L'activation future exige aussi l'accord du projet Supabase.
  @override
  final bool appleEnabled;
  final MobileAuthStore _store;
  final Future<SupabaseAuthSettings> Function() _settings;
  final _invalidations = StreamController<void>.broadcast();
  late final StreamSubscription<AuthState> _events;
  String? _accountId;
  String? _recoveryId;
  bool get _active => _accountId != null || _recoveryId != null;

  @override
  Stream<void> get invalidations => _invalidations.stream;

  void _invalidate() {
    _accountId = null;
    _recoveryId = null;
    if (!_invalidations.isClosed) _invalidations.add(null);
  }

  // Une notification "signedIn" ne suffit pas à ouvrir l'espace personnel.
  // Seule la réponse de la demande en cours décide du parcours autorisé.
  Future<void> _onEvent(AuthState state) async {
    if (!_active) return;
    if (state.event == AuthChangeEvent.signedOut &&
        _auth.currentSession == null) {
      _invalidate();
      await _store.saveRefreshToken(null).catchError((Object _) {});
      return;
    }
    if (state.event != AuthChangeEvent.tokenRefreshed || _accountId == null) {
      return;
    }
    final session = state.session;
    if (session == null ||
        session.user.id != _accountId ||
        session.refreshToken != _auth.currentSession?.refreshToken) {
      return;
    }
    try {
      await _store.saveRefreshToken(session.refreshToken);
    } catch (_) {
      _invalidate();
    }
  }

  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AccessError {
      rethrow;
    } on AuthException catch (error) {
      throw describeError(error);
    } on PlatformException {
      throw AccessError.storage;
    } on TimeoutException {
      throw AccessError.network;
    } on IOException {
      throw AccessError.network;
    } on ClientException {
      throw AccessError.network;
    } catch (_) {
      throw AccessError.failed;
    }
  }

  static AccessError describeError(AuthException error) {
    if (error is AuthRetryableFetchException) return AccessError.network;
    if (error is AuthSessionMissingException) return AccessError.expired;
    if (error.statusCode == '429') return AccessError.rateLimit;
    return switch (error.code) {
      'invalid_credentials' ||
      'user_not_found' ||
      'user_banned' => AccessError.credentials,
      'email_not_confirmed' => AccessError.unconfirmed,
      'weak_password' => AccessError.weakPassword,
      'same_password' => AccessError.samePassword,
      'over_request_rate_limit' ||
      'over_email_send_rate_limit' => AccessError.rateLimit,
      'email_address_invalid' ||
      'email_address_not_authorized' ||
      'email_send_failed' => AccessError.mail,
      'provider_disabled' ||
      'signup_disabled' ||
      'email_provider_disabled' => AccessError.unavailable,
      'otp_expired' ||
      'bad_code_verifier' ||
      'flow_state_expired' ||
      'flow_state_not_found' => AccessError.invalidLink,
      'session_expired' ||
      'session_not_found' ||
      'refresh_token_already_used' ||
      'refresh_token_not_found' ||
      'bad_jwt' => AccessError.expired,
      _ => AccessError.failed,
    };
  }

  Future<Account> _accept(Session? session, {bool recovery = false}) async {
    if (session == null) throw AccessError.credentials;
    final user = session.user;
    final token = session.refreshToken;
    final email = user.email;
    try {
      if (user.isAnonymous ||
          user.id.isEmpty ||
          email == null ||
          email.isEmpty ||
          user.emailConfirmedAt == null ||
          token == null ||
          token.isEmpty ||
          session.isExpired) {
        throw AccessError.credentials;
      }
      final providers = {
        for (final identity in user.identities ?? <UserIdentity>[])
          identity.provider,
        if (user.appMetadata['provider'] is String)
          user.appMetadata['provider'] as String,
      };
      await _store.clearLink();
      // La session de réinitialisation disparaît si l'application est fermée.
      await _store.saveRefreshToken(recovery ? null : token);
      if (recovery) {
        _recoveryId = user.id;
      } else {
        _accountId = user.id;
      }
      return Account(email, providers.toList(), id: user.id);
    } catch (_) {
      await _logout();
      rethrow;
    }
  }

  @override
  Future<Account?> restore() => _guard(() async {
    final token = await _store.readRefreshToken();
    if (token == null) return null;
    try {
      // Sans JWT fourni, setSession renouvelle le jeton auprès du serveur.
      final result = await _auth.setSession(token);
      return await _accept(result.session);
    } on AuthException catch (error) {
      if (describeError(error) == AccessError.expired ||
          error.statusCode == '400' ||
          error.statusCode == '401' ||
          error.statusCode == '403') {
        await _store.saveRefreshToken(null);
        return null;
      }
      rethrow;
    }
  });

  @override
  Future<Account> login(String email, String password) => _guard(() async {
    final response = await _auth.signInWithPassword(
      email: email,
      password: password,
    );
    return _accept(response.session);
  });

  Future<T> _start<T>(LinkPurpose purpose, Future<T> Function() action) async {
    _store.nextPurpose = purpose.name;
    try {
      return await action();
    } finally {
      _store.nextPurpose = null;
    }
  }

  @override
  Future<Account?> register(String email, String password) => _guard(() async {
    try {
      final response = await _start(
        LinkPurpose.registration,
        () => _auth.signUp(
          email: email,
          password: password,
          emailRedirectTo: authCallback,
        ),
      );
      if (response.session == null) return null;
      return await _accept(response.session);
    } on AuthException catch (error) {
      // Même écran d'attente si cette adresse est déjà enregistrée.
      if (error.code == 'user_already_exists' || error.code == 'email_exists') {
        return null;
      }
      rethrow;
    }
  });

  @override
  Future<void> sendLink(String email, {required bool registration}) =>
      _guard(() async {
        try {
          if (registration) {
            await _start(
              LinkPurpose.registration,
              () => _auth.resend(
                type: OtpType.signup,
                email: email,
                emailRedirectTo: authCallback,
              ),
            );
          } else {
            await _start(
              LinkPurpose.recovery,
              () =>
                  _auth.resetPasswordForEmail(email, redirectTo: authCallback),
            );
          }
        } on AuthException catch (error) {
          if (error.code == 'user_not_found' ||
              error.code == 'email_exists' ||
              error.code == 'user_already_exists') {
            return;
          }
          rethrow;
        }
      });

  @override
  Future<void> openProvider(ProviderChoice provider) => _guard(() async {
    if (provider == ProviderChoice.apple && !appleEnabled) {
      throw AccessError.unavailable;
    }
    final settings = await _settings();
    final google = provider == ProviderChoice.google;
    if ((google ? settings.googleEnabled : settings.appleEnabled) != true) {
      throw AccessError.unavailable;
    }
    // Aucun droit Gmail, aucune lecture des messages, aucune fusion manuelle.
    try {
      final opened = await _start(
        google ? LinkPurpose.google : LinkPurpose.apple,
        () => _auth.signInWithOAuth(
          google ? OAuthProvider.google : OAuthProvider.apple,
          redirectTo: authCallback,
          authScreenLaunchMode: LaunchMode.externalApplication,
          queryParams: google ? {'prompt': 'select_account'} : null,
        ),
      );
      if (!opened) throw AccessError.unavailable;
    } catch (_) {
      await _store.clearLink();
      throw AccessError.unavailable;
    }
  });

  @override
  Future<void> cancelLink() => _guard(_store.clearLink);

  @override
  Future<LinkResult> exchange(String code) => _guard(() async {
    final purpose = await _store.purpose();
    if (_active ||
        purpose == null ||
        !LinkPurpose.values.any((p) => p.name == purpose)) {
      throw AccessError.invalidLink;
    }
    try {
      final result = await _auth.exchangeCodeForSession(code);
      final recovery =
          result.redirectType == AuthChangeEvent.passwordRecovery.name;
      if (recovery != (purpose == LinkPurpose.recovery.name)) {
        await _logout();
        throw AccessError.invalidLink;
      }
      final account = await _accept(result.session, recovery: recovery);
      return (account: account, recovery: recovery);
    } on AuthException catch (error) {
      if (error is AuthRetryableFetchException || error.statusCode == '429') {
        rethrow;
      }
      throw AccessError.invalidLink;
    }
  });

  @override
  Future<void> changePassword(String password) => _guard(() async {
    final session = _auth.currentSession;
    if (_recoveryId == null ||
        session == null ||
        session.isExpired ||
        session.user.id != _recoveryId) {
      throw AccessError.expired;
    }
    await _auth.updateUser(UserAttributes(password: password));
  });

  Future<void> _logout() async {
    _accountId = null;
    _recoveryId = null;
    // La suppression locale est prioritaire, même hors connexion.
    await _store.saveRefreshToken(null);
    try {
      await _auth.signOut(scope: SignOutScope.local);
    } on AuthException {
      throw AccessError.offlineLogout;
    } on IOException {
      throw AccessError.offlineLogout;
    }
  }

  @override
  Future<void> logout() => _guard(_logout);

  @override
  Future<void> dispose() async {
    await _events.cancel();
    await _invalidations.close();
  }
}
