import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../applications/presentation/application_controller.dart';
import '../domain/offer.dart';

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
    if (_disposed || busy) return;
    try {
      await _run((repo) async {
        final data = await repo.load(account);
        if (_disposed) return;
        _offset = data.serverTime.difference(DateTime.now().toUtc());
        _items
          ..clear()
          ..addEntries(data.items.map((e) => MapEntry(e.offer.key, e)));
        loaded = true;
        failure = null;
      });
    } on OfferFailure catch (e) {
      if (_disposed) return;
      failure = e;
      loaded = false;
      _items.clear();
      notifyListeners();
    }
  }

  Future<Offer> save(Map<String, dynamic> draft) => _run((repo) async {
    final result = await repo.save(account, draft);
    if (!_disposed) _items[result.offer.key] = result;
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
        if (_disposed) return;
        if (result.removed) {
          _items.remove(key);
        } else {
          _items[key] = (offer: item, added: result.added);
        }
      });

  Future<T> _run<T>(Future<T> Function(OfferRepository) call) async {
    if (_disposed || busy) throw OfferFailure.unavailable;
    busy = true;
    notifyListeners();
    try {
      if (repository == null) throw OfferFailure.setup;
      return await call(repository!);
    } on OfferFailure catch (error) {
      if (error == OfferFailure.session) {
        failure = error;
        loaded = false;
        _items.clear();
      }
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
    super.dispose();
  }
}
