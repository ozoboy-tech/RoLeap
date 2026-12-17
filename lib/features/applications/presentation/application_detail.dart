part of 'application_pages.dart';

enum _View { summary, steps, items, history }

class _Detail extends StatelessWidget {
  const _Detail(this.offers, this.id, [this.view = _View.summary]);
  final OfferController offers;
  final String id;
  final _View view;
  ApplicationController get model => offers.applications!;
  Future<void> _open(BuildContext context, _View target) =>
      offerPage<void>(context, _Detail(offers, id, target));
  Future<void> _edit(
    BuildContext context,
    Dossier d,
    _Mode mode, {
    Procedure? step,
    ChecklistItem? item,
    Activity? activity,
    Progress? status,
  }) => offerPage<void>(
    context,
    _Change(
      model,
      d,
      mode,
      step: step,
      item: item,
      activity: activity,
      status: status,
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: offers,
    builder: (context, _) {
      final d = model.find(id);
      return MemberPage(
        header: OfferHeader(
          switch (view) {
            _View.summary => 'Ma candidature',
            _View.steps => 'Mes démarches',
            _View.items => 'Pièces et conditions',
            _View.history => 'Historique',
          },
          trailing: view == _View.summary && d != null && !d.archived
              ? IconButton(
                  tooltip: 'Modifier le dossier',
                  onPressed: model.busy
                      ? null
                      : () => offerPage<Dossier>(
                          context,
                          _Manual(offers, edit: d),
                        ),
                  icon: const Icon(Icons.edit_outlined),
                )
              : null,
        ),
        children: [
          if (model.error != null || d == null)
            _Service(model)
          else ...[
            if (view == _View.summary || view == _View.steps)
              _Banner(d)
            else
              Heading(d.title, small: true, subtitle: d.organization),
            _space,
            if (d.archived) ...[
              const Text(
                'Dossier archivé. Restaurez-le pour modifier le suivi.',
              ),
              _gap,
            ],
            ...switch (view) {
              _View.summary => _summary(context, d),
              _View.steps => _steps(context, d),
              _View.items => _items(context, d),
              _View.history => _history(context, d),
            },
          ],
        ],
      );
    },
  );

  List<Widget> _summary(BuildContext context, Dossier d) {
    final offer = d.offer == null ? null : offers.find(d.offer!);
    final latest = d.currentEvent;
    final previous = d.previous == null ? null : model.find(d.previous!);
    final others = model.all.where((s) => s.previous == d.id);
    final editable = !d.archived && !model.busy;
    return [
      if (d.sent) ...[
        Text(
          'Dépôt complet · ${_date(d.sentDate)}',
          style: Theme.of(context).textTheme.labelLarge,
        ),
        _gap,
      ],
      if (d.active) ...[
        Panel(
          child: MemberRow(
            Icons.flag_outlined,
            'Prochaine action',
            subtitle: [
              d.next,
              if (d.due != null)
                d.due == latest?.appointment
                    ? instantLabel(d.due!)
                    : dayLabel(d.due!),
              if (d.delay != null &&
                  d.checkDate == null &&
                  d.sentDate?.length != 10)
                'Délai de ${d.delay} jours · précisez la date du dépôt',
            ].join('\n'),
            trailing: Icons.edit_outlined,
            onTap: () => _edit(context, d, _Mode.followup),
          ),
        ),
        _gap,
        if (d.checkDue(offers.now)) ...[
          Panel(
            selected: true,
            child: MemberRow(
              Icons.schedule,
              'Toujours sans réponse ?',
              subtitle:
                  'Le délai choisi est passé. Le silence ne vaut pas refus.',
              onTap: () =>
                  _edit(context, d, _Mode.status, status: Progress.silent),
            ),
          ),
          _gap,
        ],
        if (d.status == Progress.silent) ...[
          OutlinedButton(
            onPressed: () =>
                _edit(context, d, _Mode.status, status: Progress.interview),
            child: const Text('J’ai reçu une réponse'),
          ),
          _gap,
        ],
        if (d.status == Progress.proposal) ...[
          OutlinedButton(
            onPressed: () =>
                _edit(context, d, _Mode.status, status: Progress.accepted),
            child: const Text('Indiquer ma décision'),
          ),
          _gap,
        ],
      ],
      Panel(
        child: Column(
          children: [
            MemberRow(
              Icons.alt_route,
              'Démarches',
              subtitle: d.mandatory.isEmpty
                  ? 'Définir la procédure'
                  : d.sent
                  ? 'Toutes les obligations sont confirmées'
                  : 'Démarches obligatoires confirmées · ${d.progress}',
              onTap: () => _open(context, _View.steps),
            ),
            const Divider(height: 1, indent: 16, endIndent: 16),
            MemberRow(
              Icons.fact_check_outlined,
              'Pièces et conditions',
              subtitle: d.items.isEmpty
                  ? 'Ajouter les pièces et les consignes'
                  : '${d.items.where((i) => i.ready).length} sur ${d.items.length} vérifiées',
              onTap: () => _open(context, _View.items),
            ),
            const Divider(height: 1, indent: 16, endIndent: 16),
            MemberRow(
              Icons.history,
              'Historique',
              subtitle: 'Dernière activité le ${dayLabel(d.updated)}',
              onTap: () => _open(context, _View.history),
            ),
            if (d.offer != null)
              MemberRow(
                Icons.description_outlined,
                'Voir l’offre',
                subtitle: offer == null
                    ? 'Fiche indisponible'
                    : offer.ended(offers.now)
                    ? 'Offre clôturée'
                    : offer.title,
                onTap: offer == null
                    ? null
                    : () => offerPage<void>(
                        context,
                        OfferDetail(offers, offer.key),
                      ),
              ),
          ],
        ),
      ),
      _space,
      if (!d.archived) ...[
        FilledButton(
          onPressed: !editable
              ? null
              : () => d.sent
                    ? _edit(context, d, _Mode.status)
                    : _open(context, _View.steps),
          child: Text(
            d.sent
                ? 'Changer le statut'
                : d.steps.isEmpty
                ? 'Préparer les démarches'
                : 'Voir le dépôt',
          ),
        ),
        if (!d.sent)
          TextButton(
            onPressed: editable ? () => _edit(context, d, _Mode.status) : null,
            child: const Text('Changer le statut'),
          ),
      ],
      if (previous != null || others.isNotEmpty) ...[
        _space,
        const Heading('Tentatives liées', small: true),
        _gap,
        for (final s in [?previous, ...others])
          Panel(
            child: MemberRow(
              Icons.link,
              s.title,
              subtitle: '${s.label} · ${dayLabel(s.created)}',
              onTap: () => openDossier(context, offers, s),
            ),
          ),
      ],
      _gap,
      if ((d.sent || !d.active) &&
          (d.offer == null ||
              (offer != null && model.linked(offer.key)?.id == d.id)))
        TextButton.icon(
          icon: const Icon(Icons.add_link),
          label: const Text('Nouvelle tentative'),
          onPressed: model.busy
              ? null
              : () => _start(
                  context,
                  offers,
                  previous: d,
                  offer: offer,
                  history: offer?.ended(offers.now) ?? false,
                ),
        ),
      TextButton.icon(
        icon: Icon(
          d.archived ? Icons.unarchive_outlined : Icons.archive_outlined,
        ),
        label: Text(
          d.archived ? 'Restaurer le dossier' : 'Archiver le dossier',
        ),
        onPressed: model.busy
            ? null
            : () async {
                if (!d.archived &&
                    !await _ask(
                      context,
                      'Archiver ce dossier ?',
                      'Son résultat, son historique et l’offre liée resteront accessibles dans Archives.',
                      'Archiver',
                    )) {
                  return;
                }
                if (context.mounted) {
                  await _save(
                    context,
                    model,
                    d.command({'action': 'archive', 'archived': !d.archived}),
                  );
                }
              },
      ),
    ];
  }

  List<Widget> _steps(BuildContext context, Dossier d) => [
    if (d.sent)
      Text(
        'Dépôt complet · ${_date(d.sentDate)}. Ce dossier compte pour une candidature envoyée.',
      )
    else if (d.done > 0)
      Text(
        'Il reste ${_obligations(d.remaining.length)}. Le dépôt reste partiel.',
      )
    else
      const Text(
        'Ajoutez toutes les démarches obligatoires avant de confirmer vos dépôts. RoLeap n’envoie aucun message.',
      ),
    if (d.items.any((i) => i.missing) && !d.sent) ...[
      _gap,
      Panel(
        child: MemberRow(
          Icons.info_outline,
          'À vérifier avant le dépôt',
          subtitle: d.items
              .where((i) => i.missing)
              .map((i) => i.label)
              .join(' · '),
          onTap: () => _open(context, _View.items),
        ),
      ),
    ],
    for (final required in [true, false])
      if (d.steps.any((s) => s.required == required)) ...[
        _space,
        Heading(required ? 'Obligatoires' : 'Facultatives', small: true),
        _gap,
        for (final s in d.steps.where((s) => s.required == required)) ...[
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MemberRow(
                  s.confirmed
                      ? Icons.check_circle_outline
                      : s.state == 'verify'
                      ? Icons.help_outline
                      : Icons.radio_button_unchecked,
                  s.label,
                  subtitle: [
                    if (s.label != s.channel.label) s.channel.label,
                    if (s.confirmed)
                      'Confirmé · ${_date(s.confirmedDate)}'
                    else if (s.state == 'verify')
                      'Dépôt à vérifier'
                    else
                      'À faire',
                    if (!s.confirmed && s.deadline != null)
                      'Échéance le ${dayLabel(s.deadline!)}',
                    if (s.note != null) s.note!,
                  ].join('\n'),
                  onTap: d.archived
                      ? null
                      : () => _edit(context, d, _Mode.confirm, step: s),
                ),
                if (!d.archived)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      children: [
                        if (!s.confirmed)
                          TextButton(
                            onPressed: () =>
                                _edit(context, d, _Mode.step, step: s),
                            child: const Text('Modifier'),
                          ),
                        TextButton(
                          onPressed: () =>
                              _edit(context, d, _Mode.confirm, step: s),
                          child: Text(
                            s.confirmed
                                ? 'Voir ou corriger'
                                : 'Confirmer le dépôt',
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          _gap,
        ],
      ],
    if (!d.archived) ...[
      _space,
      FilledButton.icon(
        onPressed: () => _edit(context, d, _Mode.step),
        icon: const Icon(Icons.add),
        label: const Text('Ajouter une démarche'),
      ),
    ],
    if (d.offer != null && offers.find(d.offer!) != null) ...[
      _gap,
      TextButton(
        onPressed: () =>
            offerPage<void>(context, OfferDetail(offers, d.offer!)),
        child: const Text('Consulter l’offre et ses sources'),
      ),
      const Text(
        'Ouvrir une source ne confirme aucun dépôt. Après l’envoi sur le site, revenez ici pour le déclarer.',
      ),
    ],
  ];

  List<Widget> _items(BuildContext context, Dossier d) => [
    const Text(
      'Cochez ce que vous avez préparé ou vérifié. Aucun fichier n’est transmis à l’organisme.',
    ),
    _gap,
    for (final group in _necessities.entries)
      if (d.items.any((i) => i.necessity == group.key)) ...[
        Heading(group.value, small: true),
        _gap,
        for (final i in d.items.where((i) => i.necessity == group.key)) ...[
          Panel(
            child: Row(
              children: [
                Expanded(
                  child: CheckboxListTile(
                    value: i.ready,
                    title: Text(i.label),
                    subtitle: Text(
                      [
                        _kinds[i.kind],
                        i.stage == 'later' ? 'Après acceptation' : 'Au dépôt',
                        i.quote,
                      ].nonNulls.join(' · '),
                    ),
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: d.archived || model.busy
                        ? null
                        : (v) => _save(context, model, d.command(i.change(v!))),
                  ),
                ),
                if (!d.archived)
                  IconButton(
                    tooltip: 'Modifier cette exigence',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _edit(context, d, _Mode.item, item: i),
                  ),
              ],
            ),
          ),
          _gap,
        ],
      ],
    if (!d.archived)
      FilledButton.icon(
        icon: const Icon(Icons.add),
        onPressed: () => _edit(context, d, _Mode.item),
        label: const Text('Ajouter une pièce'),
      ),
  ];

  List<Widget> _history(BuildContext context, Dossier d) {
    final replaced = d.history.map((e) => e.correction).nonNulls.toSet();
    return [
      if (!d.archived) ...[
        OutlinedButton.icon(
          icon: const Icon(Icons.add),
          onPressed: () => _edit(context, d, _Mode.status),
          label: const Text('Ajouter une activité'),
        ),
        _gap,
      ],
      for (final e in d.history) ...[
        Panel(
          child: MemberRow(
            e.correction != null ? Icons.edit_calendar_outlined : Icons.history,
            switch (e.kind) {
              'create' =>
                d.history.last.after == Progress.preparing
                    ? 'Dossier commencé'
                    : 'Dépôt déclaré',
              'step' => 'Démarche enregistrée',
              'confirm' => 'Dépôt confirmé',
              'undo' => 'Confirmation annulée',
              'verify' => 'Dépôt à vérifier',
              'item' => 'Liste mise à jour',
              'archive' => 'Dossier archivé',
              'restore' => 'Dossier restauré',
              'edit' => 'Dossier modifié',
              'followup' => 'Suivi modifié',
              _ => e.after.forGoal(d.category),
            },
            subtitle: [
              if (e.correction != null) 'Correction',
              if (replaced.contains(e.id)) 'Corrigé depuis',
              if (e.step != null)
                d.steps.where((s) => s.id == e.step).firstOrNull?.label,
              if (e.before != e.after)
                [e.before?.label, e.after.label].nonNulls.join(' → '),
              if (e.kind == 'confirm' ||
                  e.kind == 'status' ||
                  (e.kind == 'create' && e.after != Progress.preparing))
                _date(e.date),
              if (e.appointment != null)
                'Prévu le ${instantLabel(e.appointment!)}',
              if (e.respondBy != null)
                'Réponse avant le ${dayLabel(e.respondBy!)}',
              e.note,
              e.source,
              'Saisie le ${instantLabel(e.recorded)}',
            ].nonNulls.join('\n'),
            trailing: Icons.edit_outlined,
            onTap: d.archived || replaced.contains(e.id) || e.kind != 'status'
                ? null
                : () => _edit(context, d, _Mode.status, activity: e),
          ),
        ),
        _gap,
      ],
    ];
  }
}
