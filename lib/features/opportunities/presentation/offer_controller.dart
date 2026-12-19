import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../applications/presentation/application_controller.dart';
import '../domain/offer.dart';
import '../domain/search.dart';

/// Pas de cache persistant. Le contrôleur est détruit avec la session.
/// Les listes et la fiche consultent toutes la même collection confirmée.
class OfferController extends ChangeNotifier {
  OfferController(this.repository, this.account, {this.applications}) {
    applications?.addListener(notifyListeners);
  }
  final ApplicationController? applications;
  bool linked(OfferKey key) => applications?.linked(key) != null;
  final OfferRepository? repository;
  final String account;
  final _items = <OfferKey, SavedOffer>{};
  SearchLibrary? library;
  bool searching = false, changingSearch = false;
  bool get revoked => failure == OfferFailure.session;
  bool get _closed => _disposed || revoked;

  // Les deux lectures sont indépendantes. Un refus invalide aussi la réponse
  // qui arriverait ensuite, jusqu'à la création d'une nouvelle session.
  void _revoke() {
    _timer?.cancel();
    failure = OfferFailure.session;
    loaded = false;
    _items.clear();
    library = null;
    recent.clear();
    searchError = OfferFailure.session.message;
  }

  String? searchError;
  final recent = <Criteria>[];
  void remember(Criteria criteria) {
    if (_closed || criteria.labels.isEmpty) return;
    recent.removeWhere(
      (c) => c.toJson().toString() == criteria.toJson().toString(),
    );
    recent.insert(0, criteria.copy());
    if (recent.length > 5) recent.removeLast();
  }

  Future<bool> updateSearches([SearchJson? change]) async {
    if (_closed || searching) return false;
    final source = repository;
    if (source is! SearchRepository) return false;
    searching = true;
    changingSearch = change != null;
    searchError = null;
    notifyListeners();
    try {
      final result = await (source as SearchRepository).searches(
        account,
        change: change,
      );
      if (_closed) return false;
      library = result;
      return true;
    } catch (e) {
      if (_closed) return false;
      if (e == OfferFailure.session) {
        _revoke();
        return false;
      }
      library = null;
      searchError = switch (e) {
        OfferFailure.setup =>
          'Les recherches enregistrées ne sont pas encore configurées.',
        OfferFailure.conflict =>
          'La liste a changé. Rechargez vos recherches avant de continuer.',
        OfferFailure.invalid =>
          'Vérifiez le nom et les critères de la recherche.',
        _ => change == null ? 'Recherches et état des sources indisponibles.' : 'Modification non confirmée. Rechargez la liste avant de réessayer.',
      };
      return false;
    } finally {
      searching = false;
      changingSearch = false;
      if (!_disposed) notifyListeners();
    }
  }

  bool _disposed = false, busy = false, loaded = false;
  OfferFailure? failure;
  Duration _offset = Duration.zero;
  Timer? _timer;

  DateTime get now => DateTime.now().toUtc().add(_offset);
  Iterable<Offer> get offers => _items.values
      .where(
        (e) => e.added != null || !e.offer.ended(now) || linked(e.offer.key),
      )
      .map((e) => e.offer);
  Iterable<Offer> get catalog =>
      offers.where((o) => !o.personal && !o.ended(now));
  DateTime? favorite(OfferKey key) => _items[key]?.added;
  Offer? find(OfferKey key) {
    final item = _items[key];
    if (item == null ||
        (item.added == null && item.offer.ended(now) && !linked(key))) {
      return null;
    }
    return item.offer;
  }

  Future<void> reload() async {
    if (_closed || busy) return;
    final refresh = updateSearches();
    try {
      await _run((repo) async {
        final data = await repo.load(account);
        if (_closed) return;
        _offset = data.serverTime.difference(DateTime.now().toUtc());
        _items
          ..clear()
          ..addEntries(data.items.map((e) => MapEntry(e.offer.key, e)));
        loaded = true;
        failure = null;
      });
    } on OfferFailure catch (e) {
      if (_closed) return;
      failure = e;
      loaded = false;
      _items.clear();
      notifyListeners();
    } finally {
      await refresh;
    }
  }

  Future<Offer> save(Map<String, dynamic> draft) => _run((repo) async {
    final result = await repo.save(account, draft);
    if (!_closed) _items[result.offer.key] = result;
    return result.offer;
  });

  Future<void> mark(OfferKey key, bool wanted, {bool acceptLoss = false}) =>
      _run((repo) async {
        final item = find(key);
        if (item == null) throw OfferFailure.conflict;
        final result = await repo.mark(
          account,
          key,
          wanted,
          acceptLoss: acceptLoss,
        );
        if (_closed) return;
        if (result.removed) {
          _items.remove(key);
        } else {
          _items[key] = (offer: item, added: result.added);
        }
      });

  Future<T> _run<T>(Future<T> Function(OfferRepository) call) async {
    if (_closed) throw OfferFailure.session;
    if (busy) throw OfferFailure.unavailable;
    busy = true;
    notifyListeners();
    try {
      if (repository == null) throw OfferFailure.setup;
      final result = await call(repository!);
      if (_closed) throw OfferFailure.session;
      return result;
    } on OfferFailure catch (error) {
      if (!_disposed && error == OfferFailure.session) _revoke();
      rethrow;
    } catch (_) {
      throw OfferFailure.unavailable;
    } finally {
      busy = false;
      if (!_disposed) _changed();
    }
  }

  // Une fiche peut expirer pendant qu'elle est ouverte. Programmer uniquement
  // la prochaine limite, sans interrogation réseau périodique.
  void _changed() {
    _timer?.cancel();
    final current = now;
    DateTime? next;
    for (final entry in _items.values) {
      final end = entry.offer.end;
      if (end != null &&
          end.isAfter(current) &&
          (next == null || end.isBefore(next))) {
        next = end;
      }
    }
    if (next != null) {
      final wait = next.difference(current);
      _timer = Timer(
        wait > const Duration(days: 1)
            ? const Duration(days: 1)
            : wait + const Duration(milliseconds: 1),
        _changed,
      );
    }
    notifyListeners();
  }

  @override
  void dispose() {
    applications?.removeListener(notifyListeners);
    _disposed = true;
    _timer?.cancel();
    _items.clear();
    library = null;
    recent.clear();
    super.dispose();
  }
}
