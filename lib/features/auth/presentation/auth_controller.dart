import 'dart:async';

import 'package:flutter/widgets.dart';

import '../domain/auth_service.dart';
import 'widgets/auth_feedback.dart';

enum AccessPage { checking, unavailable, public, recovery, connected, closing }

enum FormResult { done, checkRegistration, checkRecovery, unconfirmed }

/// La navigation dépend de l'état validé, jamais de la présence d'une URL.
/// Un changement de racine détruit les formulaires et les anciennes routes.
final class AuthController extends ChangeNotifier {
  AuthController(this._service, Stream<Uri> links) {
    _invalidations = _service.invalidations.listen((_) {
      if (account != null) {
        _reset(AccessPage.public);
        _report(AccessError.expired);
      }
    });
    _links = links.listen(
      receive,
      onError: (Object _) => _report(AccessError.invalidLink),
    );
    unawaited(restore());
  }

  final AuthService _service;
  bool get appleEnabled => _service.appleEnabled;
  late final StreamSubscription<void> _invalidations;
  late final StreamSubscription<Uri> _links;

  AccessPage page = AccessPage.checking;
  Account? account;
  ProviderChoice? provider;
  AuthNotice? notice;
  String loginEmail = '';
  bool busy = false;
  bool _disposed = false;
  int revision = 0;
  Uri? _pending;
  Timer? _expiry;
  AccessError? error;
  int messageId = 0;

  void _refresh() {
    if (!_disposed) notifyListeners();
  }

  void _report(AccessError failure) {
    error = failure;
    messageId++;
    _refresh();
  }

  void _reset(
    AccessPage next, {
    Account? user,
    AuthNotice? feedback,
    String email = '',
  }) {
    _expiry?.cancel();
    page = next;
    account = user;
    notice = feedback;
    loginEmail = email;
    provider = null;
    revision++;
    if (next == AccessPage.recovery) {
      // La durée est volontairement plus courte que celle du jeton Supabase.
      _expiry = Timer(const Duration(minutes: 10), () {
        if (busy) {
          _expiredDuringAction = true;
        } else {
          unawaited(logout());
        }
      });
    }
    _refresh();
  }

  bool _expiredDuringAction = false;

  // Un seul envoi par appui, y compris depuis le clavier. Si le navigateur
  // répond pendant le lancement, son retour attend la fin de cette opération.
  Future<FormResult?> _run(Future<FormResult> Function() action) async {
    if (busy || _disposed) return null;
    busy = true;
    _refresh();
    try {
      return await action();
    } on AccessError catch (failure) {
      if (failure == AccessError.expired && page == AccessPage.recovery) {
        await _close();
      }
      _report(failure);
    } catch (_) {
      _report(AccessError.failed);
    } finally {
      busy = false;
      _refresh();
      if (_expiredDuringAction) {
        _expiredDuringAction = false;
        if (page == AccessPage.recovery) unawaited(logout());
      }
      final pending = _pending;
      _pending = null;
      if (pending != null && !_disposed) unawaited(receive(pending));
    }
    return null;
  }

  Future<void> restore() async {
    if (page != AccessPage.checking && page != AccessPage.unavailable) return;
    await _run(() async {
      try {
        final session = await _service.restore();
        _reset(
          session == null ? AccessPage.public : AccessPage.connected,
          user: session,
        );
      } catch (_) {
        // Une coupure réseau ne donne jamais accès aux données hors ligne.
        _reset(AccessPage.unavailable);
        rethrow;
      }
      return FormResult.done;
    });
  }

  bool get _canStart => page == AccessPage.public && provider == null && !busy;

  Future<FormResult?> submit(
    String email,
    String password, {
    required bool register,
  }) async {
    if (!_canStart) return null;
    return _run(() async {
      try {
        final user = register
            ? await _service.register(email, password)
            : await _service.login(email, password);
        if (user == null) return FormResult.checkRegistration;
        _reset(AccessPage.connected, user: user);
      } on AccessError catch (failure) {
        if (!register && failure == AccessError.unconfirmed) {
          return FormResult.unconfirmed;
        }
        rethrow;
      }
      return FormResult.done;
    });
  }

  Future<FormResult?> sendLink(
    String email, {
    bool registration = false,
  }) async {
    if (!_canStart) return null;
    return _run(() async {
      await _service.sendLink(email, registration: registration);
      return registration
          ? FormResult.checkRegistration
          : FormResult.checkRecovery;
    });
  }

  Future<void> startProvider(ProviderChoice choice) async {
    if (!_canStart) return;
    await _run(() async {
      await _service.openProvider(choice);
      provider = choice;
      return FormResult.done;
    });
  }

  Future<void> cancelProvider() async {
    final choice = provider;
    if (choice == null) return;
    await _run(() async {
      await _service.cancelLink();
      _reset(
        AccessPage.public,
        feedback: choice == ProviderChoice.google
            ? AuthNotice.googleCancelled
            : AuthNotice.appleCancelled,
      );
      return FormResult.done;
    });
  }

  Future<void> receive(Uri uri) async {
    final callback = Uri.parse(authCallback);
    if (_disposed ||
        uri.scheme != callback.scheme ||
        uri.authority != callback.authority ||
        uri.path != callback.path) {
      return;
    }
    if (busy) {
      if (page == AccessPage.checking || page == AccessPage.public) {
        _pending ??= uri;
      }
      return;
    }
    // Un deuxième lien ne peut pas remplacer un compte déjà connecté.
    if (page != AccessPage.public) return;
    // Android et iOS peuvent transmettre une URL dont la requête n'est
    // pas décodable. La lecture des paramètres peut alors lever une erreur
    // même si le système a déjà accepté l'URI.
    if (uri.query.length > 4096 || uri.fragment.length > 4096) {
      _report(AccessError.invalidLink);
      return;
    }
    final Map<String, List<String>> parameters;
    try {
      parameters = uri.queryParametersAll;
    } on FormatException {
      _report(AccessError.invalidLink);
      return;
    }
    final codes = parameters['code'];
    if (parameters.containsKey('error') ||
        parameters.containsKey('error_code') ||
        uri.fragment.contains('error=')) {
      if (provider != null) {
        await cancelProvider();
      } else {
        _report(AccessError.invalidLink);
      }
      return;
    }
    // Pas de jetons implicites, de codes en double ou de type de session
    // choisi depuis l'URL. Seule la preuve PKCE est recevable.
    if (uri.fragment.isNotEmpty ||
        parameters.length != 1 ||
        codes == null ||
        codes.length != 1 ||
        !RegExp(r'^[A-Za-z0-9_-]{16,256}$').hasMatch(codes.single)) {
      _report(AccessError.invalidLink);
      return;
    }
    await _run(() async {
      try {
        final verified = await _service.exchange(codes.single);
        _reset(
          verified.recovery ? AccessPage.recovery : AccessPage.connected,
          user: verified.account,
        );
      } on AccessError catch (failure) {
        if (provider != null && failure != AccessError.network) {
          provider = null;
        }
        rethrow;
      }
      return FormResult.done;
    });
  }

  Future<void> changePassword(String password) async {
    if (page != AccessPage.recovery || account == null) return;
    await _run(() async {
      await _service.changePassword(password);
      await _close(changed: true);
      return FormResult.done;
    });
  }

  Future<void> logout() async {
    await _run(() async {
      await _close();
      return FormResult.done;
    });
  }

  Future<void> _close({bool changed = false}) async {
    final address = changed ? account?.email ?? '' : '';
    _reset(AccessPage.closing);
    try {
      await _service.logout();
    } on AccessError catch (failure) {
      if (failure != AccessError.offlineLogout) rethrow;
      _report(failure);
    }
    _reset(
      AccessPage.public,
      email: address,
      feedback: changed ? AuthNotice.passwordChanged : null,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _expiry?.cancel();
    unawaited(_links.cancel());
    unawaited(_invalidations.cancel());
    unawaited(_service.dispose());
    super.dispose();
  }
}

class AuthScope extends InheritedNotifier<AuthController> {
  const AuthScope({
    super.key,
    required AuthController controller,
    required super.child,
  }) : super(notifier: controller);

  static AuthController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AuthScope>()!.notifier!;
}
