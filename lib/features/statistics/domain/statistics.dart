typedef DateToReview = ({
  String dossier,
  String? event,
  String metric,
  String? date,
});

/// Une réponse incomplète n'est jamais présentée comme un bilan à zéro.
class Statistics {
  Statistics.fromJson(Map<String, dynamic> data, this.period)
    : observed = _day(data['observed_on']),
      start = period == 'all' ? null : _day(data['start_on']),
      end = _day(data['end_on']),
      previousStart = period == 'all' ? null : _day(data['previous_on']),
      previousSent = period == 'all' ? null : _count(data, 'previous_sent'),
      excluded = _count(data, 'comparison_excluded'),
      active = _count(data, 'active'),
      saved = _count(data, 'saved'),
      started = _count(data, 'started'),
      sent = _count(data, 'sent'),
      abandoned = _count(data, 'abandoned'),
      silent = _count(data, 'silent'),
      rejected = _count(data, 'rejected'),
      interviews = _count(data, 'interviews'),
      proposals = _count(data, 'proposals'),
      accepted = _count(data, 'accepted'),
      replies = _count(data, 'replies'),
      interviewed = _count(data, 'interviewed'),
      succeeded = _count(data, 'succeeded'),
      dates = [
        for (final item in (data['dates'] as List).cast<Map<String, dynamic>>())
          (
            dossier: item['dossier'] as String,
            event: item['event'] as String?,
            metric: item['metric'] as String,
            date: item['date'] as String?,
          ),
      ] {
    if (data['period'] != period ||
        end.isAfter(observed) ||
        replies > sent ||
        interviewed > replies ||
        succeeded > replies ||
        (start != null &&
            (start!.isAfter(end) ||
                start!.difference(previousStart!).inDays != duration))) {
      throw const FormatException('Bilan incohérent');
    }
  }

  final String period;
  final DateTime observed, end;
  final DateTime? start, previousStart;
  final int? previousSent;
  final int active,
      saved,
      started,
      sent,
      abandoned,
      silent,
      rejected,
      interviews,
      proposals,
      accepted,
      replies,
      interviewed,
      succeeded,
      excluded;
  final List<DateToReview> dates;

  bool get global => start == null;
  int get duration => end.difference(start!).inDays + 1;
  int? get difference => global ? null : sent - previousSent!;
  double? get change =>
      global || previousSent == 0 ? null : difference! / previousSent!;
  double? rate(int count) => sent == 0 ? null : count / sent;

  static int _count(Map<String, dynamic> data, String key) {
    final value = data[key];
    if (value is! int || value < 0) {
      throw const FormatException('Effectif invalide');
    }
    return value;
  }

  static DateTime _day(String value) {
    final day = DateTime.parse('${value}T00:00:00Z');
    if (day.toIso8601String().substring(0, 10) != value) {
      throw const FormatException('Date invalide');
    }
    return day;
  }
}
