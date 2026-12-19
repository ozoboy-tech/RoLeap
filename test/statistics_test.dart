import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:roleap/features/applications/domain/application.dart';
import 'package:roleap/features/applications/presentation/application_controller.dart';
import 'package:roleap/features/statistics/domain/statistics.dart';
import 'package:roleap/features/statistics/presentation/statistics_widgets.dart';

import 'support/statistics_fixture.dart';

class _Delayed implements ApplicationRepository {
  final pending = Completer<Statistics>();
  final rows = Completer<List<Dossier>>();
  @override
  Future<Statistics> statistics(String account, String period) =>
      pending.future;
  @override
  Future<List<Dossier>> load(String account) => rows.future;
  @override
  Future<Dossier> change(String account, String operation, Fields payload) =>
      throw UnimplementedError();
}

void main() {
  for (final denyRows in [true, false]) {
    test('Révocation en parallèle, refus des dossiers = $denyRows', () async {
      final repo = _Delayed();
      final model = ApplicationController(repo, 'A');
      addTearDown(model.dispose);
      final reload = model.reload();
      final check = expectLater(
        model.statistics('30'),
        throwsA(TrackingFailure.session),
      );
      if (denyRows) {
        repo.rows.completeError(TrackingFailure.session);
        await reload;
        repo.pending.complete(Statistics.fromJson(sampleReport('30'), '30'));
      } else {
        repo.pending.completeError(TrackingFailure.session);
        await check;
        repo.rows.complete([]);
      }
      await reload;
      await check;
      expect(model.error, TrackingFailure.session);
      expect(model.loaded, isFalse);
    });
  }
  test('Dénominateurs par tentative et variation relative des envois', () {
    final r = Statistics.fromJson(sampleReport('30'), '30');
    expect(r.duration, 30);
    expect(r.rate(r.replies), .4);
    expect(r.rate(r.interviewed), .2);
    expect(r.rate(r.succeeded), .1);
    expect(r.interviews, 3);
    expect(r.difference, 2);
    expect(r.change, .25);
    final fall = Statistics.fromJson(
      sampleReport('30')..['previous_sent'] = 20,
      '30',
    );
    expect(fall.difference, -10);
    expect(fall.change, -.5);
    final all = Statistics.fromJson(sampleReport('all'), 'all');
    expect(all.change, isNull);
    expect(all.difference, isNull);
    expect(all.dates.single.date, isNull);
  });
  test(
    'Zéro réel, taux indisponible et petite proportion restent distincts',
    () {
      final empty = Statistics.fromJson(sampleReport('7'), '7');
      expect(empty.change, isNull);
      expect(empty.rate(empty.replies), isNull);
      expect(percentage(null), '—');
      expect(percentage(0), '0 %');
      expect(percentage(1 / 3), '33,3 %');
      expect(percentage(1 / 4000), '< 0,1 %');
      expect(percentage(3999 / 4000), '> 99,9 %');
      expect(percentage(1), '100 %');
      expect(percentage(-.5), '-50 %');
    },
  );
  test('Une réponse incohérente ne devient jamais une série de zéros', () {
    for (final invalid in [
      {'replies': 11},
      {'interviewed': 5},
      {'succeeded': 5},
      {'sent': -1},
      {'previous_sent': null},
      {'period': 'all'},
      {'previous_on': '2026-11-10'},
      {'observed_on': '2026-12-10'},
      {'start_on': '2026-02-30'},
    ]) {
      expect(
        () => Statistics.fromJson({...sampleReport('30'), ...invalid}, '30'),
        throwsFormatException,
      );
    }
  });
  test('Une réponse reçue après la fin de session est rejetée', () async {
    final repo = _Delayed();
    final model = ApplicationController(repo, 'A');
    final result = model.statistics('30');
    model.dispose();
    repo.pending.complete(Statistics.fromJson(sampleReport('30'), '30'));
    await expectLater(result, throwsA(TrackingFailure.session));
    await expectLater(model.statistics('7'), throwsA(TrackingFailure.session));
  });
}
