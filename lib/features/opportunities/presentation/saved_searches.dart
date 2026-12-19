part of 'offer_feed.dart';

Future<SavedSearch?> _choosePause(
  BuildContext context,
  List<SavedSearch> active,
  String name,
) {
  SavedSearch? selected;
  return memberSheet<SavedSearch>(
    context,
    '5 recherches actives',
    StatefulBuilder(
      builder: (sheet, update) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Pour activer cette recherche, choisissez celle à mettre en pause.',
          ),
          _gap,
          _Choice<SavedSearch?>(
            Icons.pause_circle_outline,
            'À mettre en pause',
            selected,
            {null: 'Choisir une recherche', for (final s in active) s: s.name},
            (s) => update(() => selected = s),
          ),
          MemberRow(Icons.play_circle_outline, 'À activer', subtitle: name),
          const Text(
            'La recherche en pause garde ses critères et sa préférence d’alerte. Les quatre autres restent actives.',
          ),
          _gap,
          FilledButton(
            onPressed: selected == null
                ? null
                : () => Navigator.pop(sheet, selected),
            child: const Text(
              'Confirmer le changement',
              textAlign: TextAlign.center,
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(sheet),
            child: const Text('Annuler'),
          ),
        ],
      ),
    ),
  );
}

class _SearchProblem extends StatelessWidget {
  const _SearchProblem(this.model);
  final OfferController model;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      if (model.searchError != null) InlineError(model.searchError!),
      if (model.searching)
        const Text('Chargement des recherches…')
      else if (!model.revoked)
        TextButton(
          onPressed: () => model.updateSearches(),
          child: const Text('Recharger mes recherches'),
        ),
    ],
  );
}

class _SearchList extends StatelessWidget {
  const _SearchList(this.model, this.profile);
  final OfferController model;
  final Profile profile;

  Future<void> _manage(BuildContext context, SavedSearch search) async {
    final action = await memberSheet<String>(
      context,
      search.name,
      Builder(
        builder: (sheet) => Column(
          children: [
            MemberRow(
              Icons.edit_outlined,
              'Modifier la recherche',
              onTap: () => Navigator.pop(sheet, 'edit'),
            ),
            MemberRow(
              search.active
                  ? Icons.pause_circle_outline
                  : Icons.play_circle_outline,
              search.active ? 'Mettre en pause' : 'Activer',
              onTap: () => Navigator.pop(sheet, 'toggle'),
            ),
            MemberRow(
              Icons.delete_outline,
              'Supprimer',
              onTap: () => Navigator.pop(sheet, 'remove'),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted ||
        action == null ||
        model.library == null ||
        model.searching) {
      return;
    }
    if (action == 'edit') {
      await offerPage<bool>(
        context,
        _SaveSearch(model, profile, search.filters.copy(), existing: search),
      );
      return;
    }
    if (action == 'remove') {
      final yes = await memberSheet<bool>(
        context,
        'Supprimer cette recherche ?',
        Builder(
          builder: (sheet) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '« ${search.name} » sera supprimée. Vos favoris et vos candidatures seront conservés.',
              ),
              _gap,
              FilledButton(
                onPressed: () => Navigator.pop(sheet, true),
                child: const Text('Supprimer la recherche'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(sheet),
                child: const Text('Annuler'),
              ),
            ],
          ),
        ),
      );
      if (yes == true && context.mounted) {
        await model.updateSearches({
          'id': search.id,
          'version': search.version,
          'delete': true,
          'confirmed': true,
        });
      }
      return;
    }
    SavedSearch? pause;
    final active = model.library!.active;
    if (!search.active && active.length >= 5) {
      pause = await _choosePause(context, active, search.name);
      if (pause == null || !context.mounted) return;
    }
    await model.updateSearches(
      search.command(activate: !search.active, pause: pause),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) {
      final library = model.library;
      final active = library?.active ?? [];
      final paused = library?.searches.where((s) => !s.active).toList() ?? [];
      return PopScope(
        canPop: !model.changingSearch,
        child: MemberPage(
          header: OfferHeader(
            'Mes recherches',
            trailing: IconButton(
              tooltip: 'Actualiser mes recherches',
              onPressed: model.searching || model.revoked
                  ? null
                  : () => model.updateSearches(),
              icon: const Icon(Icons.refresh),
            ),
          ),
          children: [
            if (library == null)
              _SearchProblem(model)
            else ...[
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Heading('Recherches actives', small: true),
                  Text(
                    '${active.length} sur 5',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ],
              ),
              _gap,
              Text(
                active.isEmpty
                    ? 'Recherchez une offre, puis choisissez « Enregistrer la recherche ».'
                    : 'Ouvrez une recherche pour retrouver ses résultats. La mettre en pause libère une place et conserve ses critères.',
              ),
              if (model.searching) const Text('Mise à jour…'),
              for (final s in [...active, ...paused]) ...[
                _gap,
                if (!s.active && s == paused.first)
                  const Heading('En pause', small: true),
                Panel(
                  child: Row(
                    children: [
                      Expanded(
                        child: MemberRow(
                          s.active ? Icons.search : Icons.pause_circle_outline,
                          s.name,
                          subtitle:
                              '${s.filters.summary}\n${!s.active
                                  ? 'En pause'
                                  : s.frequency == AlertFrequency.off
                                  ? s.frequency.label
                                  : 'Fréquence prévue · ${s.frequency.label.toLowerCase()}'}',
                          trailing: null,
                          onTap: model.searching
                              ? null
                              : () => Navigator.pop(context, s.filters.copy()),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Gérer ${s.name}',
                        onPressed: model.searching
                            ? null
                            : () => _manage(context, s),
                        icon: const Icon(Icons.more_horiz),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ],
        ),
      );
    },
  );
}

class _SaveSearch extends StatefulWidget {
  const _SaveSearch(this.model, this.profile, this.initial, {this.existing});
  final OfferController model;
  final Profile profile;
  final Criteria initial;
  final SavedSearch? existing;
  @override
  State<_SaveSearch> createState() => _SaveSearchState();
}

class _SaveSearchState extends State<_SaveSearch> {
  late final id = widget.existing?.id ?? operationId();
  late Criteria draft = widget.initial;
  late String name = widget.existing?.name ?? '';
  late bool active = widget.existing?.active ?? true;
  late AlertFrequency frequency =
      widget.existing?.frequency ?? AlertFrequency.off;

  Future<void> submit() async {
    FocusScope.of(context).unfocus();
    final model = widget.model;
    final list = model.library;
    if (list == null || model.searching) return;
    SavedSearch? pause;
    if (active && widget.existing?.active != true && list.active.length >= 5) {
      pause = await _choosePause(context, list.active, name);
      if (!mounted || pause == null) return;
    }
    final command = {
      'id': id,
      'version': widget.existing?.version ?? 0,
      'name': name,
      'filters': draft.toJson(),
      'frequency': frequency.name,
      'active': active,
      if (pause != null) ...{
        'pause_id': pause.id,
        'pause_version': pause.version,
        'confirmed': true,
      },
    };
    final ok = await model.updateSearches(command);
    if (mounted && ok) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    final editing = widget.existing != null;
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        final used = model.library?.active.length;
        return PopScope(
          canPop: !model.changingSearch,
          child: MemberPage(
            header: OfferHeader(
              editing ? 'Modifier la recherche' : 'Enregistrer la recherche',
            ),
            children: [
              if (model.revoked)
                _SearchProblem(model)
              else ...[
                TextFormField(
                  initialValue: name,
                  enabled: !model.searching,
                  maxLength: 80,
                  decoration: const InputDecoration(
                    labelText: 'Nom de la recherche',
                    counterText: '',
                    border: OutlineInputBorder(),
                  ),
                  onChanged: (v) => setState(() => name = v.trim()),
                ),
                _gap,
                Panel(
                  child: MemberRow(
                    Icons.tune,
                    'Critères retenus',
                    subtitle: draft.summary,
                    trailing: Icons.edit_outlined,
                    onTap: model.searching
                        ? null
                        : () async {
                            final next = await offerPage<Criteria>(
                              context,
                              _FilterPage(draft.copy(), widget.profile),
                            );
                            if (mounted && next != null) {
                              setState(() => draft = next);
                            }
                          },
                  ),
                ),
                _gap,
                Panel(
                  child: Column(
                    children: [
                      SwitchListTile(
                        title: const Text('Recherche active'),
                        value: active,
                        subtitle: Text(
                          active
                              ? 'Utilise une place sur cinq.'
                              : 'Conserver les critères sans occuper de place.',
                        ),
                        onChanged: model.searching
                            ? null
                            : (v) => setState(() => active = v),
                      ),
                      const Divider(height: 1),
                      _Choice<AlertFrequency>(
                        Icons.notifications_none,
                        'Alerte de nouvelles offres',
                        frequency,
                        {for (final f in AlertFrequency.values) f: f.label},
                        (v) => setState(() => frequency = v),
                      ),
                    ],
                  ),
                ),
                _gap,
                const Text(
                  'Les critères sont enregistrés dans votre compte. La fréquence prépare les alertes. Aucune notification n’est envoyée pour le moment.',
                ),
                _gap,
                if (used == null)
                  _SearchProblem(model)
                else ...[
                  if (active && widget.existing?.active != true)
                    Text(
                      used >= 5
                          ? '5 recherches actives. Choisissez laquelle mettre en pause à l’étape suivante.'
                          : 'Cette recherche utilisera la place ${used + 1} sur 5.',
                      textAlign: TextAlign.center,
                    ),
                  _gap,
                  FilledButton(
                    onPressed: model.searching || name.isEmpty ? null : submit,
                    child: Text(
                      model.searching
                          ? 'Enregistrement…'
                          : editing
                          ? 'Enregistrer les modifications'
                          : 'Enregistrer la recherche',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}
