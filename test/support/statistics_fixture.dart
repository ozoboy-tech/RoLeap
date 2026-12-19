import 'package:roleap/features/applications/domain/application.dart';

Fields sampleReport(String period, {bool missing = true}) {
  final global = period == 'all';
  final empty = period == '7';
  final end = period == '2025'
      ? DateTime.utc(2025, 12, 31)
      : DateTime.utc(2026, 12, 17);
  final length = period == '2025'
      ? 365
      : empty
      ? 7
      : 30;
  return {
    'owner_id': 'A',
    'period': period,
    'observed_on': '2026-12-17',
    'start_on': global
        ? null
        : isoDay(end.subtract(Duration(days: length - 1))),
    'end_on': isoDay(end),
    'previous_on': global
        ? null
        : isoDay(end.subtract(Duration(days: 2 * length - 1))),
    'previous_sent': global
        ? null
        : empty
        ? 0
        : 8,
    'comparison_excluded': missing && !global ? 1 : 0,
    'active': 12,
    'saved': 24,
    'started': 16,
    'sent': empty
        ? 0
        : global
        ? 11
        : 10,
    'abandoned': 1,
    'silent': 3,
    'rejected': 2,
    'interviews': 3,
    'proposals': 2,
    'accepted': 1,
    'replies': empty ? 0 : 4,
    'interviewed': empty ? 0 : 2,
    'succeeded': empty ? 0 : 1,
    'dates': [
      if (missing)
        {'dossier': 'one', 'event': null, 'metric': 'sent', 'date': null},
    ],
  };
}
