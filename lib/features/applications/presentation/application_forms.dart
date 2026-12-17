part of 'application_pages.dart';

const _kinds = {
  'document': 'Pièce',
  'condition': 'Condition',
  'instruction': 'Consigne',
};
const _necessities = {
  'required': 'Obligatoire',
  'optional': 'Facultative',
  'uncertain': 'À vérifier',
};

enum _Mode { step, confirm, item, status, followup }

class _Change extends StatefulWidget {
  const _Change(
    this.model,
    this.d,
    this.mode, {
    this.step,
    this.item,
    this.activity,
    this.status,
  });
  final ApplicationController model;
  final Dossier d;
  final _Mode mode;
  final Procedure? step;
  final ChecklistItem? item;
  final Activity? activity;
  final Progress? status;
  @override
  State<_Change> createState() => _ChangeState();
}

class _ChangeState extends State<_Change> {
  late final d = widget.d;
  late final step = widget.step;
  late final item = widget.item;
  late final event = widget.activity;
  late var channel = step?.channel ?? Channel.form;
  late var required = step?.required ?? !d.sent;
  late var label = step?.label ?? item?.label ?? '';
  late var note = step?.note ?? event?.note ?? '';
  late var origin = event?.source ?? '';
  late var necessity = item?.necessity ?? 'required';
  late var kind = item?.kind ?? 'document';
  late var stage = item?.stage ?? 'deposit';
  late var date = step?.confirmedDate ?? event?.date;
  late var deadline = step?.deadline == null ? null : isoDay(step!.deadline!);
  late var delay = d.delay?.toString() ?? '';
  late var action = d.nextAction ?? '';
  late var actionDate = d.actionDate == null ? null : isoDay(d.actionDate!);
  late var appointment = event?.appointment;
  late var respondBy = event?.respondBy == null
      ? null
      : isoDay(event!.respondBy!);
  late Progress? status = widget.status ?? event?.after;
  bool get last =>
      step!.required && !step!.confirmed && d.remaining.length == 1;
  String get title => switch (widget.mode) {
    _Mode.item => item == null ? 'Ajouter une pièce' : 'Modifier l’exigence',
    _Mode.step =>
      step == null ? 'Ajouter une démarche' : 'Modifier la démarche',
    _Mode.confirm =>
      step!.confirmed
          ? 'Dépôt confirmé'
          : last
          ? 'Dernière démarche'
          : 'Confirmer le dépôt',
    _Mode.followup => 'Prochaine action',
    _Mode.status =>
      event == null ? 'Changer le statut' : 'Corriger une activité',
  };
  String get button => switch (widget.mode) {
    _Mode.item => item == null ? 'Ajouter à ma liste' : 'Enregistrer',
    _Mode.step => step == null ? 'Ajouter la démarche' : 'Enregistrer',
    _Mode.confirm =>
      step!.confirmed
          ? 'Enregistrer la correction'
          : last
          ? 'Confirmer la dernière démarche'
          : 'Confirmer mon dépôt',
    _Mode.followup => 'Enregistrer le suivi',
    _Mode.status =>
      event != null
          ? 'Confirmer la correction'
          : switch (status) {
              Progress.accepted => 'Confirmer mon acceptation',
              Progress.declined => 'Confirmer ma décision',
              Progress.silent => 'Confirmer « Sans réponse »',
              Progress.interview => 'Enregistrer l’entretien',
              _ => 'Enregistrer le statut',
            },
  };
  bool get valid => switch (widget.mode) {
    _Mode.status => status != null && d.canSelect(status!),
    _Mode.item => label.isNotEmpty,
    _Mode.followup =>
      delay.isEmpty ||
          ((int.tryParse(delay) ?? 0) >= 1 &&
              (int.tryParse(delay) ?? 0) <= 3650),
    _ => true,
  };

  Future<void> submit(Fields fields) async {
    final result = await _save(context, widget.model, d.command(fields));
    if (mounted && result != null) Navigator.pop(context);
  }

  Future<void> save() async {
    switch (widget.mode) {
      case _Mode.item:
        await submit({
          'action': 'item',
          'child': item?.id,
          'label': label,
          'kind': kind,
          'necessity': necessity,
          'stage': stage,
          'ready': item?.ready ?? false,
        });
      case _Mode.step:
        final changesSent =
            (d.sent && required) ||
            (!required &&
                step?.required == true &&
                d.done > 0 &&
                d.remaining.length == 1);
        if (changesSent &&
            !await _ask(
              context,
              'Modifier la procédure ?',
              d.sent
                  ? 'Cette obligation rouvrira le dépôt. Le suivi repassera en envoi partiel.'
                  : 'Toutes les autres obligations sont confirmées. Confirmez-vous que votre dépôt est complet ?',
              'Confirmer la modification',
            )) {
          return;
        }
        if (mounted) {
          await submit({
            'action': 'step',
            'child': step?.id,
            'channel': channel.name,
            'label': label.isEmpty ? channel.label : label,
            'required': required,
            'deadline': deadline,
            'note': note,
            'declared': changesSent,
          });
        }
      case _Mode.confirm:
        await submit({
          'action': 'confirm',
          'declared': true,
          'child': step!.id,
          'date': date,
          'note': note,
        });
      case _Mode.followup:
        await submit({
          'action': 'followup',
          'delay': int.tryParse(delay),
          'next_action': action,
          'action_date': actionDate,
        });
      case _Mode.status:
        if ([Progress.accepted, Progress.declined].contains(status)) {
          final yes = status == Progress.accepted;
          final ok = await _ask(
            context,
            'Décision déjà communiquée ?',
            yes
                ? 'Je confirme avoir accepté cette proposition auprès de l’organisme.'
                : 'Je confirme avoir décliné cette proposition auprès de l’organisme.',
            yes ? 'Oui, offre acceptée' : 'Oui, offre déclinée',
          );
          if (!ok || !mounted) return;
        }
        await submit({
          'action': 'status',
          'status': status!.name,
          'declared': true,
          'correction_of': event?.id,
          'date': date,
          'note': note,
          'source': origin,
          if (status!.meeting)
            'appointment_at': appointment?.toUtc().toIso8601String(),
          if (status == Progress.proposal) 'respond_by': respondBy,
        });
    }
  }

  Widget get noteField => _input(
    'Note ou référence',
    1000,
    (v) => note = v,
    initial: note,
    lines: 2,
  );
  @override
  Widget build(BuildContext context) => _Editor(
    widget.model,
    title,
    [
      Heading(d.title, small: true, subtitle: d.organization),
      _space,
      ...switch (widget.mode) {
        _Mode.step => [
          _channel(channel, (v) => setState(() => channel = v)),
          _gap,
          _input(
            'Intitulé facultatif',
            180,
            (v) => label = v,
            initial: label,
            hint: channel.label,
          ),
          _gap,
          _Select('Obligation', Icons.rule, required, const {
            true: 'Obligatoire',
            false: 'Facultative',
          }, (v) => setState(() => required = v)),
          _gap,
          _DateField(
            'Date limite',
            deadline,
            (v) => setState(() => deadline = v),
          ),
          _gap,
          noteField,
          _gap,
          const Text(
            'Une démarche ajoutée reste à faire jusqu’à votre confirmation.',
          ),
        ],
        _Mode.item => [
          _Select(
            'Type',
            Icons.fact_check_outlined,
            kind,
            _kinds,
            (v) => setState(() => kind = v),
          ),
          _gap,
          _input(
            'Nom ou consigne',
            240,
            (v) => setState(() => label = v),
            initial: label,
          ),
          _gap,
          _Select(
            'Exigence de l’organisme',
            Icons.rule,
            necessity,
            _necessities,
            (v) => setState(() => necessity = v),
          ),
          _gap,
          _Select('À quelle étape ?', Icons.timeline, stage, const {
            'deposit': 'Au dépôt',
            'later': 'Après acceptation',
          }, (v) => setState(() => stage = v)),
          if (stage == 'later') ...[
            _gap,
            const Text('Cette exigence ne bloque pas le dépôt.'),
          ],
        ],
        _Mode.confirm => _confirmation(),
        _Mode.status => _status(),
        _Mode.followup => [
          _input('Prochaine action', 240, (v) => action = v, initial: action),
          _gap,
          _DateField(
            'Échéance',
            actionDate,
            (v) => setState(() => actionDate = v),
          ),
          _gap,
          _input(
            'Délai de réponse en jours',
            4,
            (v) => setState(() => delay = v),
            initial: delay,
            number: true,
          ),
          if (!valid)
            const InlineError('Indiquez un délai de 1 à 3 650 jours.'),
          _gap,
          const Text(
            'Le délai court à partir de la date exacte du dépôt complet. RoLeap vous proposera de faire le point sans modifier le statut ni contacter l’organisme.',
          ),
        ],
      },
    ],
    button,
    valid ? save : null,
  );

  List<Widget> _confirmation() => [
    Panel(
      child: MemberRow(
        Icons.task_alt,
        step!.label,
        subtitle: step!.label == step!.channel.label
            ? (step!.required ? 'Obligatoire' : 'Facultative')
            : step!.channel.label,
      ),
    ),
    _gap,
    _DateField(
      'Date réelle du dépôt',
      date,
      (v) => setState(() => date = v),
      partial: true,
    ),
    _gap,
    noteField,
    _gap,
    LocalProof(account: widget.model.account, step: step!.id),
    _gap,
    if (!step!.confirmed) ...[
      if (d.items.any((i) => i.missing)) ...[
        Text(
          'À vérifier · ${d.items.where((i) => i.missing).map((i) => i.label).join(', ')}',
        ),
        _gap,
      ],
      Text(
        last
            ? 'Cette confirmation fera passer le dossier à « Envoyée ».'
            : !step!.required
            ? 'Cette démarche est facultative. Elle ne change pas le total des envois.'
            : 'Il restera ${_obligations(d.remaining.length - 1)} après cette confirmation.',
      ),
      _gap,
      const Text(
        'Confirmez uniquement ce que vous avez déjà fait. Aucun envoi ne sera effectué.',
      ),
      if (step!.state != 'verify')
        TextButton(
          onPressed: () =>
              submit({'action': 'verify', 'child': step!.id, 'note': note}),
          child: const Text('Je dois vérifier le dépôt'),
        ),
    ] else ...[
      const Text(
        'Toute correction conserve la confirmation précédente dans l’historique.',
      ),
      TextButton(
        onPressed: () async {
          if (await _ask(
                context,
                'Annuler cette confirmation ?',
                step!.required
                    ? 'Le dépôt sera recalculé. Le statut actuel pourra revenir à la préparation ou à l’envoi partiel.'
                    : 'La démarche redevient à faire.',
                'Annuler la confirmation',
              ) &&
              mounted) {
            await submit({'action': 'undo', 'child': step!.id});
          }
        },
        child: const Text('Annuler la confirmation'),
      ),
    ],
  ];

  Future<void> _meeting() async {
    final day = await _pickDate(context, appointment);
    if (!mounted || day == null) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(
        appointment ?? DateTime.now().toUtc(),
      ),
      helpText: 'Heure de Bamako (GMT)',
    );
    if (mounted && time != null) {
      setState(
        () => appointment = DateTime.utc(
          day.year,
          day.month,
          day.day,
          time.hour,
          time.minute,
        ),
      );
    }
  }

  List<Widget> _status() => [
    if (event == null)
      Text('Statut actuel · ${d.label}')
    else
      const Text(
        'La correction conserve l’activité d’origine. Un report ne crée pas un second entretien.',
      ),
    if (!d.sent) ...[
      _gap,
      const Text(
        'Pour déclarer un envoi, confirmez les dépôts dans Démarches.',
      ),
    ],
    if (d.status == Progress.silent) ...[
      _gap,
      const Text(
        'Un retour tardif conserve la période sans réponse dans votre historique.',
      ),
    ],
    _gap,
    _Select<Progress?>(
      'Nouveau statut',
      Icons.timeline,
      status,
      {
        for (final s in Progress.values.where(d.canSelect))
          s: '${s.phase.label} · ${s.forGoal(d.category)}',
      },
      (v) => setState(() => status = v),
      hint: status?.forGoal(d.category) ?? 'Choisir une étape',
    ),
    if (status != null) ...[
      _gap,
      if (status == Progress.silent) ...[
        const Text(
          'Le silence de l’organisme ne signifie pas un refus. Vous pourrez reprendre ce suivi à tout moment.',
        ),
        _gap,
      ],
      if (status!.meeting) ...[
        Panel(
          child: MemberRow(
            Icons.schedule,
            'Date et heure prévues',
            subtitle: appointment == null
                ? 'Non précisées'
                : instantLabel(appointment!),
            onTap: _meeting,
          ),
        ),
        if (appointment != null)
          TextButton(
            onPressed: () => setState(() => appointment = null),
            child: const Text('Effacer le rendez-vous'),
          ),
        _gap,
      ],
      if (status == Progress.proposal) ...[
        _DateField(
          'Répondre avant le',
          respondBy,
          (v) => setState(() => respondBy = v),
        ),
        _gap,
      ],
      _DateField(
        status!.meeting ? 'Date de l’invitation' : 'Date du changement',
        date,
        (v) => setState(() => date = v),
        partial: true,
      ),
      _gap,
      _input(
        'Source de la confirmation',
        120,
        (v) => origin = v,
        initial: origin,
        hint: 'Appel, courriel…',
      ),
      _gap,
      _input(
        status!.meeting ? 'Lieu, lien ou note' : 'Note personnelle',
        1000,
        (v) => note = v,
        initial: note,
        lines: 2,
      ),
      _gap,
      const Text(
        'Cette mise à jour concerne votre suivi. Aucun message ne sera envoyé.',
      ),
    ],
  ];
}
