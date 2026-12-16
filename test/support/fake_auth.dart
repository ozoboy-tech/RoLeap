import 'dart:async';

import 'package:roleap/features/auth/domain/auth_service.dart';

/// Aucun appel réseau. Seuls les tests peuvent fournir ce double.
class FakeAuth implements AuthService {
  @override
  bool appleEnabled = true;
  final events = StreamController<void>.broadcast();
  final links = StreamController<Uri>.broadcast();
  static const user = Account('test@example.com', ['email'], id: 'test-a');
  static final callback = Uri.parse('$authCallback?code=valid-test-code-1234');
  Account? restored;
  bool recovery = false;
  AccessError? failure;
  int sent = 0;
  int exchanges = 0;
  int logouts = 0;
  int changes = 0;
  int registrations = 0;
  int cancellations = 0;
  ProviderChoice? opened;
  Completer<void>? waiting;

  void check() {
    if (failure != null) throw failure!;
  }

  @override
  Stream<void> get invalidations => events.stream;
  @override
  Future<Account?> restore() async {
    check();
    return restored;
  }

  @override
  Future<Account?> register(String email, String password) async {
    registrations++;
    await waiting?.future;
    check();
    return null;
  }

  @override
  Future<Account> login(String email, String password) async {
    check();
    return user;
  }

  @override
  Future<void> sendLink(String email, {required bool registration}) async {
    check();
    sent++;
    recovery = !registration;
  }

  @override
  Future<void> openProvider(ProviderChoice provider) async {
    check();
    opened = provider;
  }

  @override
  Future<void> cancelLink() async {
    cancellations++;
  }

  @override
  Future<LinkResult> exchange(String code) async {
    exchanges++;
    check();
    return (account: user, recovery: recovery);
  }

  @override
  Future<void> changePassword(String password) async {
    check();
    changes++;
  }

  @override
  Future<void> logout() async {
    logouts++;
    check();
  }

  @override
  Future<void> dispose() async {
    await events.close();
    await links.close();
  }
}
