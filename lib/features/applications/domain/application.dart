import '../../opportunities/domain/offer.dart';
import '../../profile/domain/profile.dart';
import '../../statistics/domain/statistics.dart';

typedef Fields = Map<String, dynamic>;

enum Phase {
  preparation('Préparation'),
  transmission('Transmission'),
  review('Examen'),
  evaluation('Évaluation'),
  waiting('Attente'),
  proposal('Proposition'),
  closed('Clôture');

  const Phase(this.label);
  final String label;
}

enum Progress {
  planned('À préparer', Phase.preparation),
  preparing('En préparation', Phase.preparation),
  ready('Prête à envoyer', Phase.preparation),
  partial('Envoi partiel', Phase.transmission),
  sent('Envoyée', Phase.transmission),
  received('Réception confirmée', Phase.review),
  review('En cours d’examen', Phase.review),
  shortlisted('Présélection', Phase.review),
  test('Test ou évaluation', Phase.evaluation),
  interview('Entretien', Phase.evaluation),
  waiting('En attente de décision', Phase.evaluation),
  silent('Sans réponse', Phase.waiting),
  proposal('Proposition reçue', Phase.proposal),
  accepted('Proposition acceptée', Phase.proposal),
  declined('Proposition déclinée', Phase.proposal),
  rejected('Refusée', Phase.closed),
  abandoned('Abandonnée', Phase.closed),
  withdrawn('Retirée après envoi', Phase.closed),
  cancelled('Recrutement annulé', Phase.closed);

  const Progress(this.label, this.phase);
  final String label;
  final Phase phase;
  bool get closed =>
      phase == Phase.closed || this == accepted || this == declined;
  bool get meeting => this == interview || this == test;
  String forGoal(Goal? goal) => switch ((this, goal)) {
    (Progress.cancelled, Goal.civilService) => 'Concours annulé',
    (Progress.cancelled, Goal.scholarship) => 'Attribution annulée',
    (Progress.proposal, Goal.training) => 'Admission proposée',
    (Progress.proposal, Goal.scholarship) => 'Bourse proposée',
    _ => label,
  };
}

enum Channel {
  form('Formulaire en ligne'),
  email('Courriel'),
  physical('Dépôt physique'),
  whatsapp('WhatsApp'),
  portal('Portail'),
  contest('Concours'),
  referral('Recommandation'),
  other('Autre');

  const Channel(this.label);
  final String label;
}

DateTime? _time(String? value) => value == null
    ? null
    : DateTime.parse(value.length == 10 ? '${value}T00:00:00Z' : value).toUtc();
String isoDay(DateTime d) => d.toIso8601String().substring(0, 10);

class Procedure {
  Procedure(Fields row)
    : id = row['id'],
      label = row['label'],
      required = row['required'],
      channel = Channel.values.byName(row['channel']),
      state = row['state'],
      deadline = _time(row['deadline']),
      confirmedDate = row['confirmed_date'],
      note = row['note'];
  final String id, label, state;
  final String? confirmedDate, note;
  final bool required;
  final Channel channel;
  final DateTime? deadline;
  bool get confirmed => state == 'confirmed';
}

class ChecklistItem {
  ChecklistItem(Fields row)
    : id = row['id'],
      kind = row['kind'],
      label = row['label'],
      necessity = row['necessity'],
      stage = row['stage'],
      ready = row['ready'],
      quote = row['source_quote'];
  final String id, kind, label, necessity, stage;
  final String? quote;
  final bool ready;
  bool get missing => !ready && stage == 'deposit' && necessity != 'optional';
  Fields change(bool value) => {
    'action': 'item',
    'child': id,
    'label': label,
    'kind': kind,
    'stage': stage,
    'necessity': necessity,
    'ready': value,
  };
}

class Activity {
  Activity(Fields row)
    : id = row['id'],
      kind = row['event_kind'],
      ref = row['event_ref'],
      correction = row['correction_of'],
      step = row['step_id'],
      source = row['source'],
      note = row['note'],
      date = row['occurrence_date'],
      recorded = _time(row['recorded_at'])!,
      appointment = _time(row['appointment_at']),
      respondBy = _time(row['respond_by']),
      before = row['old_status'] == null
          ? null
          : Progress.values.byName(row['old_status']),
      after = Progress.values.byName(row['new_status']);
  final String id, kind, ref, source;
  final String? correction, step, note, date;
  final DateTime recorded;
  final DateTime? appointment, respondBy;
  final Progress? before;
  final Progress after;
}

class Dossier {
  Dossier(Fields row)
    : id = row['id'],
      version = row['version'],
      title = row['title'],
      organization = row['organization_label'],
      previous = row['previous_attempt_id'],
      category = row['category_code'] == null
          ? null
          : Goal.values.byName(row['category_code']),
      offer = row['opportunity_id'] != null
          ? (personal: false, id: row['opportunity_id'] as String)
          : row['personal_offer_id'] != null
          ? (personal: true, id: row['personal_offer_id'] as String)
          : null,
      status = Progress.values.byName(row['status_code']),
      sent = row['sent_confirmed'],
      sentDate = row['sent_date'],
      archived = row['archived_at'] != null,
      updated = _time(row['updated_at'])!,
      created = _time(row['created_at'])!,
      delay = row['followup_delay_days'],
      nextAction = row['next_action'],
      actionDate = _time(row['action_date']),
      steps = (row['steps'] as List).cast<Fields>().map(Procedure.new).toList(),
      items = (row['items'] as List)
          .cast<Fields>()
          .map(ChecklistItem.new)
          .toList(),
      history = (row['events'] as List)
          .cast<Fields>()
          .map(Activity.new)
          .toList();
  final String id, title;
  final String? organization, previous, sentDate, nextAction;
  final Goal? category;
  final OfferKey? offer;
  final int version;
  final int? delay;
  final Progress status;
  final bool sent, archived;
  final DateTime updated, created;
  final DateTime? actionDate;
  final List<Procedure> steps;
  final List<ChecklistItem> items;
  final List<Activity> history;
  bool get active => !archived && !status.closed;
  String get label => status.forGoal(category);
  bool get incomplete =>
      organization == null ||
      title == organization ||
      (sent && sentDate == null);
  Iterable<Procedure> get mandatory => steps.where((s) => s.required);
  Iterable<Procedure> get remaining => mandatory.where((s) => !s.confirmed);
  int get done => mandatory.length - remaining.length;
  String get progress => '$done/${mandatory.length}';
  Iterable<Activity> get activities {
    final replaced = history.map((e) => e.correction).nonNulls.toSet();
    return history.where((e) => !replaced.contains(e.id));
  }

  Activity? get currentEvent => activities
      .where((e) => e.kind == 'status' && e.after == status)
      .firstOrNull;
  DateTime? get checkDate =>
      sentDate?.length == 10 &&
          delay != null &&
          [
            Progress.sent,
            Progress.received,
            Progress.review,
            Progress.waiting,
          ].contains(status)
      ? _time(sentDate)!.add(Duration(days: delay!))
      : null;
  bool checkDue(DateTime now) => checkDate != null && !checkDate!.isAfter(now);
  Procedure? get nextStep {
    final list = remaining.toList()
      ..sort((a, b) => compareDate(a.deadline, b.deadline));
    return list.firstOrNull;
  }

  DateTime? get due =>
      actionDate ??
      nextStep?.deadline ??
      currentEvent?.appointment ??
      currentEvent?.respondBy ??
      checkDate;
  String get next =>
      nextAction ??
      nextStep?.label ??
      switch (status) {
        Progress.proposal => 'Indiquer ma décision',
        Progress.interview => 'Préparer l’entretien',
        Progress.test => 'Préparer le test',
        _ when items.any((i) => i.missing) && !sent => 'Vérifier les pièces',
        _ when !sent && active => 'Préciser les démarches',
        _ => label,
      };
  bool canSelect(Progress value) {
    if (value.phase == Phase.transmission) return false;
    if (value == Progress.cancelled) return true;
    if (value == Progress.abandoned) return !sent;
    if (value.phase == Phase.preparation) return !sent && done == 0;
    return sent;
  }

  Fields command(Fields fields) => {...fields, 'id': id, 'version': version};
}

int compareDate(DateTime? a, DateTime? b) => a == null
    ? (b == null ? 0 : 1)
    : b == null
    ? -1
    : a.compareTo(b);

String normalize(String? text) {
  var value = (text ?? '').toLowerCase().trim().replaceAll(RegExp(r'\s+'), ' ');
  for (final group in ['aàâä', 'eèéêë', 'iîï', 'oôö', 'uùûü', 'cç']) {
    value = value.replaceAll(RegExp('[$group]'), group[0]);
  }
  return value;
}

enum TrackingFailure implements Exception {
  setup('Le suivi des candidatures n’est pas encore configuré.'),
  session(
    'Session indisponible. Reconnectez-vous pour retrouver vos dossiers.',
  ),
  conflict('Ce dossier a changé. Actualisez la liste avant de reprendre.'),
  invalid('Vérifiez les informations, les dates et l’état de la candidature.'),
  unavailable(
    'Impossible de charger les candidatures. Vérifiez votre connexion.',
  ),
  uncertain(
    'Enregistrement non confirmé. Actualisez vos candidatures avant de réessayer.',
  );

  const TrackingFailure(this.message);
  final String message;
}

abstract interface class ApplicationRepository {
  Future<Statistics> statistics(String account, String period);
  Future<List<Dossier>> load(String account);
  Future<Dossier> change(String account, String operation, Fields payload);
}
