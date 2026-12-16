import 'package:flutter/foundation.dart';

import '../domain/profile.dart';

/// Une instance par session. L'écran ne montre que le dernier profil confirmé.
/// Les formulaires gardent chacun leur brouillon jusqu'à la réponse du serveur.
final class ProfileController extends ChangeNotifier {
  ProfileController(this._repository, this.accountId);
  final ProfileRepository _repository;
  final String accountId;
  Profile? confirmed;
  ProfileFailure? failure;
  bool busy = false;
  bool _disposed = false;

  Future<bool> load() => _run(() => _repository.load(accountId));
  Future<bool> save(Profile draft) =>
      _run(() => _repository.save(accountId, draft));

  Future<bool> _run(Future<Profile?> Function() request) async {
    if (busy || _disposed) return false;
    busy = true;
    failure = null;
    notifyListeners();
    try {
      final result = await request();
      if (_disposed) return false;
      confirmed = result;
      return true;
    } on ProfileFailure catch (error) {
      failure = error;
    } catch (_) {
      failure = ProfileFailure.unavailable;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
    return false;
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
