part of 'application_pages.dart';

class TrackOfferButton extends StatelessWidget {
  const TrackOfferButton(this.offers, this.item, {super.key});
  final OfferController offers;
  final Offer item;
  @override
  Widget build(BuildContext context) {
    final model = offers.applications!;
    final existing = model.linked(item.key);
    final ended = item.ended(offers.now);
    return FilledButton.icon(
      onPressed: model.busy
          ? null
          : () async {
              if (!model.loaded || model.error != null) {
                await model.reload();
                if (!context.mounted) return;
                if (!model.loaded) {
                  feedbackMessage(context, model.error!.message);
                  return;
                }
              }
              final linked = model.linked(item.key);
              if (linked != null) {
                await openDossier(context, offers, linked);
                return;
              }
              if (ended) {
                await _start(context, offers, offer: item, history: true);
                return;
              }
              final fields = <String, dynamic>{
                'action': 'create',
                if (item.personal)
                  'personal_offer_id': item.key.id
                else
                  'opportunity_id': item.key.id,
              };
              final similar = model.similar(item.title, item.organization);
              if (similar != null) {
                final choice = await _duplicate(context, similar);
                if (!context.mounted || choice == null) return;
                if (!choice) {
                  await openDossier(context, offers, similar);
                  return;
                }
                fields['previous_attempt_id'] = similar.id;
              }
              final result = await _save(context, model, fields);
              if (context.mounted && result != null) {
                await openDossier(context, offers, result);
              }
            },
      icon: const Icon(Icons.work_outline),
      label: Text(
        existing != null
            ? 'Voir ma candidature'
            : ended
            ? 'Déclarer un dépôt passé'
            : 'Préparer ma candidature',
        textAlign: TextAlign.center,
      ),
    );
  }
}

Future<bool?> _duplicate(BuildContext context, Dossier dossier) =>
    memberSheet<bool>(
      context,
      'Dossier similaire',
      Builder(
        builder: (sheet) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Heading(
              dossier.title,
              small: true,
              subtitle: [
                dossier.organization,
                dossier.label,
              ].nonNulls.join(' · '),
            ),
            _gap,
            const Text(
              'Souhaitez-vous reprendre ce dossier ou suivre une autre tentative en gardant les deux historiques ?',
            ),
            _gap,
            FilledButton(
              onPressed: () => Navigator.pop(sheet, false),
              child: const Text(
                'Reprendre le dossier existant',
                textAlign: TextAlign.center,
              ),
            ),
            OutlinedButton(
              onPressed: () => Navigator.pop(sheet, true),
              child: const Text(
                'Créer une nouvelle tentative',
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );

Future<void> addApplication(
  BuildContext context,
  OfferController offers,
) async {
  final model = offers.applications!;
  if (!model.loaded || model.error != null) {
    await model.reload();
    if (!context.mounted) return;
    if (!model.loaded) {
      feedbackMessage(context, model.error?.message ?? 'Chargement en cours…');
      return;
    }
  }
  final choice = await memberSheet<int>(
    context,
    'Suivre une candidature',
    Builder(
      builder: (sheet) => Column(
        children: [
          MemberRow(
            Icons.create_new_folder_outlined,
            'Commencer un dossier',
            subtitle: 'Démarche spontanée ou offre trouvée ailleurs.',
            onTap: () => Navigator.pop(sheet, 0),
          ),
          MemberRow(
            Icons.history,
            'Reprendre une candidature',
            subtitle: 'Déjà déposée, en partie ou en totalité.',
            onTap: () => Navigator.pop(sheet, 1),
          ),
          MemberRow(
            Icons.playlist_add,
            'En saisir plusieurs',
            subtitle: 'Reprendre mon historique.',
            onTap: () => Navigator.pop(sheet, 2),
          ),
          MemberRow(
            Icons.bookmark_outline,
            'Depuis une offre enregistrée',
            subtitle: 'Retrouver mes annonces et favoris.',
            onTap: () => Navigator.pop(sheet, 3),
          ),
        ],
      ),
    ),
  );
  if (choice == null || !context.mounted) return;
  if (choice == 2) {
    await offerPage<void>(context, _Batch(offers));
    return;
  }
  if (choice == 3) {
    final personal = await memberSheet<bool>(
      context,
      'Choisir une liste',
      Builder(
        builder: (sheet) => Column(
          children: [
            MemberRow(
              Icons.lock_outline,
              'Mes ajouts',
              onTap: () => Navigator.pop(sheet, true),
            ),
            MemberRow(
              Icons.bookmark_outline,
              'Mes favoris',
              onTap: () => Navigator.pop(sheet, false),
            ),
          ],
        ),
      ),
    );
    if (context.mounted && personal != null) {
      await offerPage<void>(context, OfferLibrary(offers, personal: personal));
    }
    return;
  }
  await _start(context, offers, history: choice == 1);
}

Future<void> _start(
  BuildContext context,
  OfferController offers, {
  bool history = false,
  Offer? offer,
  Dossier? previous,
}) async {
  final result = await offerPage<Dossier>(
    context,
    _Manual(offers, history: history, offer: offer, previous: previous),
  );
  if (context.mounted && result != null) {
    await openDossier(context, offers, result);
  }
}

class _Draft {
  final operation = operationId();
  String title = '', organization = '';
  String? date;
  Goal? category;
  Progress status = Progress.preparing;
  Channel channel = Channel.other;
  bool get valid => title.isNotEmpty || organization.isNotEmpty;
  bool get historical => status != Progress.preparing;
  Fields get fields => {
    'title': title.isEmpty ? organization : title,
    'organization_label': organization.isEmpty ? null : organization,
    'category_code': category?.name,
  };
  Fields create({OfferKey? key, String? previous}) => {
    'action': 'create',
    ...fields,
    'initial': status.name,
    if (historical) ...{
      'declared': true,
      'date': date,
      'channel': channel.name,
    },
    if (key != null && key.personal) 'personal_offer_id': key.id,
    if (key != null && !key.personal) 'opportunity_id': key.id,
    'previous_attempt_id': ?previous,
  };
  List<Widget> inputs(
    VoidCallback refresh, {
    bool edit = false,
    bool linked = false,
    bool ended = false,
    bool compact = false,
  }) => [
    if (!linked) ...[
      _input('Poste ou repère', 180, (s) {
        title = s;
        refresh();
      }, initial: title),
      _gap,
      _input('Organisme', 160, (s) {
        organization = s;
        refresh();
      }, initial: organization),
      _gap,
      if (!compact) ...[
        _category(category, (v) {
          category = v;
          refresh();
        }),
        _gap,
      ],
    ],
    if (!edit) ...[
      _Select(
        'Où en êtes-vous ?',
        Icons.timeline,
        status,
        {
          if (!ended) Progress.preparing: 'En préparation',
          Progress.partial: 'Partiellement envoyée',
          Progress.sent: 'Envoyée',
        },
        (v) {
          status = v;
          refresh();
        },
      ),
      if (historical) ...[
        _gap,
        if (!compact) ...[
          _channel(channel, (v) {
            channel = v;
            refresh();
          }),
          _gap,
        ],
        _DateField('Date réelle du dépôt', date, (d) {
          date = d;
          refresh();
        }, partial: true),
        if (date == null && !compact)
          const Text(
            'Vous pourrez préciser cette date plus tard. Un envoi sans date reste hors des bilans par période.',
          ),
      ],
    ],
  ];
}

class _Manual extends StatefulWidget {
  const _Manual(
    this.offers, {
    this.history = false,
    this.offer,
    this.edit,
    this.previous,
  });
  final OfferController offers;
  final Offer? offer;
  final Dossier? edit, previous;
  final bool history;
  @override
  State<_Manual> createState() => _ManualState();
}

class _ManualState extends State<_Manual> {
  late final model = widget.offers.applications!;
  late final existing = widget.edit ?? widget.previous;
  late final draft = _Draft()
    ..title = widget.offer?.title ?? existing?.title ?? ''
    ..organization = widget.offer?.organization ?? existing?.organization ?? ''
    ..category = widget.offer?.category ?? existing?.category
    ..status = widget.history ? Progress.sent : Progress.preparing;
  Future<void> save() async {
    Dossier? result;
    if (widget.edit != null) {
      result = await _save(
        context,
        model,
        widget.edit!.command({'action': 'edit', ...draft.fields}),
      );
    } else {
      final match =
          widget.previous ??
          model.similar(draft.fields['title'], draft.organization);
      if (match != null) {
        final separate = await _duplicate(context, match);
        if (!mounted || separate == null) return;
        if (!separate) {
          Navigator.pop(context, match);
          return;
        }
      }
      if (draft.historical) {
        final ok = await _ask(
          context,
          'Confirmer le dépôt',
          '${draft.fields['title']} · ${_date(draft.date)}\n\n${draft.status == Progress.sent ? 'Toutes les démarches obligatoires sont-elles terminées ?' : 'Avez-vous déjà effectué une partie des démarches obligatoires ?'} Aucun message ne sera envoyé.',
          draft.status == Progress.sent
              ? 'Confirmer le dépôt complet'
              : 'Confirmer le dépôt partiel',
        );
        if (!mounted || !ok) return;
      }
      result = await _save(
        context,
        model,
        draft.create(key: widget.offer?.key, previous: match?.id),
        operation: draft.operation,
      );
    }
    if (mounted && result != null) Navigator.pop(context, result);
  }

  @override
  Widget build(BuildContext context) => _Editor(
    model,
    widget.edit != null ? 'Modifier le dossier' : 'Suivi manuel',
    [
      if (widget.offer != null)
        Heading(draft.title, small: true, subtitle: draft.organization)
      else
        const Text(
          'Un poste, un organisme ou un repère suffit. Vous pourrez compléter le dossier plus tard.',
        ),
      _space,
      ...draft.inputs(
        () => setState(() {}),
        edit: widget.edit != null,
        linked: widget.offer != null,
        ended: widget.offer?.ended(widget.offers.now) ?? false,
      ),
    ],
    widget.edit != null
        ? 'Enregistrer les modifications'
        : 'Enregistrer le suivi',
    draft.valid ? save : null,
  );
}

class _Batch extends StatefulWidget {
  const _Batch(this.offers);
  final OfferController offers;
  @override
  State<_Batch> createState() => _BatchState();
}

class _BatchState extends State<_Batch> {
  late final model = widget.offers.applications!;
  final drafts = [_Draft(), _Draft()];
  int saved = 0;
  bool running = false;
  Dossier? match(_Draft d) => model.similar(d.fields['title'], d.organization);
  bool duplicate(_Draft d) =>
      match(d) != null ||
      drafts
          .takeWhile((x) => x != d)
          .any(
            (x) =>
                normalize(x.fields['title']) == normalize(d.fields['title']) &&
                normalize(x.organization) == normalize(d.organization),
          );
  Future<void> process(List<_Draft> rows, {bool review = false}) async {
    if (running) return;
    if (rows.any((d) => d.historical)) {
      final ok = await _ask(
        context,
        'Confirmer les dépôts',
        'Je confirme avoir effectué les dépôts indiqués comme partiels ou complets. Aucun message ne sera envoyé.',
        'Confirmer les dépôts',
      );
      if (!mounted || !ok) return;
    }
    setState(() => running = true);
    for (final d in rows) {
      final existing = match(d);
      if (existing != null) {
        if (!review) continue;
        final separate = await _duplicate(context, existing);
        if (!mounted) return;
        if (separate == null) break;
        if (!separate) {
          await openDossier(context, widget.offers, existing);
          if (!mounted) return;
          setState(() => drafts.remove(d));
          break;
        }
      }
      final result = await _save(
        context,
        model,
        d.create(previous: existing?.id),
        operation: d.operation,
      );
      if (!mounted) return;
      if (result == null) break;
      setState(() {
        drafts.remove(d);
        saved++;
      });
    }
    if (mounted) setState(() => running = false);
  }

  @override
  Widget build(BuildContext context) {
    final ready = drafts.where((d) => d.valid && !duplicate(d)).toList();
    return PopScope(
      canPop: !running,
      child: MemberPage(
        header: const OfferHeader('Saisie rapide'),
        children: [
          Text(
            '$saved enregistrés · ${ready.length} prêts · ${drafts.where((d) => d.valid && duplicate(d)).length} à vérifier',
          ),
          _gap,
          if (model.error != null) _Service(model),
          for (final d in drafts) ...[
            AbsorbPointer(
              key: ObjectKey(d),
              absorbing: running,
              child: Panel(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              !d.valid
                                  ? 'Nouvelle saisie'
                                  : duplicate(d)
                                  ? 'Dossier similaire'
                                  : d.organization.isEmpty
                                  ? 'À compléter'
                                  : 'Prêt',
                            ),
                          ),
                          IconButton(
                            tooltip: 'Retirer la ligne',
                            onPressed: () => setState(() => drafts.remove(d)),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      ...d.inputs(() => setState(() {}), compact: true),
                      if (d.valid && match(d) != null)
                        TextButton(
                          onPressed: () => process([d], review: true),
                          child: const Text('Vérifier cette ligne'),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            _gap,
          ],
          OutlinedButton.icon(
            onPressed: running
                ? null
                : () => setState(() => drafts.add(_Draft())),
            icon: const Icon(Icons.add),
            label: const Text('Ajouter une ligne'),
          ),
          _gap,
          if (drafts.isNotEmpty)
            FilledButton(
              onPressed: running || ready.isEmpty ? null : () => process(ready),
              child: Text(
                running ? 'Enregistrement…' : 'Enregistrer les dossiers prêts',
              ),
            )
          else
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Terminer'),
            ),
          _gap,
          const Text(
            'Les lignes à vérifier restent ici pendant la saisie. Seuls les dossiers enregistrés seront conservés en quittant cet écran.',
          ),
        ],
      ),
    );
  }
}
