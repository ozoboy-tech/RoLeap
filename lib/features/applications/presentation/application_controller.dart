import 'package:flutter/foundation.dart';

import '../../../core/operation_id.dart';
import '../../opportunities/domain/offer.dart';
import '../../statistics/domain/statistics.dart';
import '../domain/application.dart';

/// La liste n'est publiée qu'une fois toutes les pages reçues. Les formulaires
/// gardent la version qu'ils ont ouverte, y compris en cas de conflit.
class ApplicationController extends ChangeNotifier {
  ApplicationController(this.repository, this.account);
  final ApplicationRepository? repository;
  final String account;
  final _data = <String, Dossier>{};
  int _revision = 0;
  int get revision => _revision;

  Future<Statistics> statistics(String period) async {
    if (_closed) throw TrackingFailure.session;
    if (repository == null) throw TrackingFailure.setup;
    try {
      final report = await repository!.statistics(account, period);
      if (_closed) throw TrackingFailure.session;
      return report;
    } on TrackingFailure catch (failure) {
      if (failure == TrackingFailure.session && !_closed) {
        error = failure;
        loaded = false;
        _data.clear();
        notifyListeners();
      }
      rethrow;
    }
  }

  bool _disposed = false, busy = false, loaded = false;
  TrackingFailure? error;
  bool get _closed => _disposed || error == TrackingFailure.session;
  Iterable<Dossier> get all => _data.values;
  Dossier? find(String id) => _data[id];
  Dossier? linked(OfferKey key) {
    final matches = all.where((d) => d.offer == key).toList()
      ..sort((a, b) => b.created.compareTo(a.created));
    return matches.where((d) => d.active && !d.sent).firstOrNull ??
        matches.firstOrNull;
  }

  Dossier? similar(String title, String? organization) {
    final org = normalize(organization);
    return all
        .where(
          (d) =>
              normalize(d.title) == normalize(title) &&
              (org.isEmpty ||
                  d.organization == null ||
                  normalize(d.organization) == org),
        )
        .firstOrNull;
  }

  List<Dossier> get active => all.where((d) => d.active).toList()
    ..sort((a, b) {
      final date = compareDate(a.due, b.due);
      return date != 0 ? date : b.updated.compareTo(a.updated);
    });

  Future<void> reload() async {
    if (busy || _closed) return;
    busy = true;
    notifyListeners();
    try {
      if (repository == null) throw TrackingFailure.setup;
      final rows = await repository!.load(account);
      if (_closed) return;
      _data
        ..clear()
        ..addEntries(rows.map((d) => MapEntry(d.id, d)));
      loaded = true;
      _revision++;
      error = null;
    } catch (e) {
      if (_closed) return;
      _data.clear();
      loaded = false;
      error = e is TrackingFailure ? e : TrackingFailure.unavailable;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<Dossier> change(Fields payload, {String? operation}) async {
    if (_closed) throw TrackingFailure.session;
    if (!loaded || busy || error != null) {
      throw error ?? TrackingFailure.unavailable;
    }
    busy = true;
    notifyListeners();
    try {
      final result = await repository!.change(
        account,
        operation ?? operationId(),
        payload,
      );
      if (_closed) throw TrackingFailure.session;
      _data[result.id] = result;
      _revision++;
      return result;
    } catch (e) {
      if (_closed) throw TrackingFailure.session;
      final reason = e is TrackingFailure && e != TrackingFailure.unavailable
          ? e
          : TrackingFailure.uncertain;
      if (reason == TrackingFailure.session) {
        _data.clear();
        loaded = false;
      }
      if (reason != TrackingFailure.invalid) error = reason;
      throw reason;
    } finally {
      busy = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _data.clear();
    super.dispose();
  }
}
