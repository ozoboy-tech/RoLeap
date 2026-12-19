import 'package:material_ui/material_ui.dart';

import '../../../core/operation_id.dart';
import '../../../shared/widgets/member_widgets.dart';
import '../domain/search.dart';
import '../../profile/domain/profile.dart';
import '../../profile/presentation/goals_screen.dart';
import '../domain/feed.dart';
import '../domain/offer.dart';
import 'offer_controller.dart';
import 'offer_detail.dart';
import 'offer_widgets.dart';

part 'search_filters.dart';
part 'saved_searches.dart';

class OfferFeed extends StatefulWidget {
  const OfferFeed({
    super.key,
    required this.model,
    required this.profile,
    required this.edit,
    required this.bottom,
  });
  final OfferController model;
  final Profile profile;
  final VoidCallback edit;
  final Widget bottom;
  @override
  State<OfferFeed> createState() => _OfferFeedState();
}

class _OfferFeedState extends State<OfferFeed> {
  final query = TextEditingController();
  bool compact = false, uncertain = false;
  Criteria filters = Criteria();
  Criteria? previous;
  bool get explore => !filters.personalized;
  bool get includeUnknown => filters.mixed;
  Order get order => filters.order;

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  void _clear() {
    query.clear();
    filters = Criteria(personalized: !explore);
    uncertain = false;
  }

  void _apply(Criteria value, {bool results = true}) {
    FocusScope.of(context).unfocus();
    setState(() {
      if (!explore && !value.personalized) previous = filters.copy();
      if (value.personalized) previous = null;
      filters = value.copy();
      query.text = filters.query;
      uncertain = false;
      _all = explore && results;
    });
  }

  void _mode(bool browse) {
    if (browse) {
      _apply(
        Criteria(personalized: false)..order = Order.recent,
        results: false,
      );
    } else {
      _apply(previous ?? Criteria());
    }
  }

  Future<void> _filters() async {
    FocusScope.of(context).unfocus();
    final draft = await offerPage<Criteria>(
      context,
      _FilterPage(filters.copy(), widget.profile),
    );
    if (mounted && draft != null) {
      _apply(draft);
      widget.model.remember(draft);
    }
  }

  Future<void> _saved() async {
    FocusScope.of(context).unfocus();
    final choice = await offerPage<Criteria>(
      context,
      _SearchList(widget.model, widget.profile),
    );
    if (mounted && choice != null) _apply(choice);
  }

  Future<void> _saveSearch() async {
    final saved = await offerPage<bool>(
      context,
      _SaveSearch(widget.model, widget.profile, filters.copy()),
    );
    if (mounted && saved == true) {
      feedbackMessage(context, 'Recherche enregistrée.');
    }
  }

  Widget _explorer(BuildContext context) {
    final theme = Theme.of(context);
    final goals = widget.profile.goals;
    void select(Goal goal) => setState(() {
      filters.category = goal;
      uncertain = false;
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Heading('Mes objectifs', small: true),
            TextButton(onPressed: widget.edit, child: const Text('Modifier')),
          ],
        ),
        if (goals.isEmpty)
          const Text('Vous explorez toutes les catégories.')
        else
          Wrap(
            spacing: 8,
            children: [
              for (final g in goals)
                ActionChip(
                  avatar: Icon(g.icon, size: 18),
                  label: Text(g.label),
                  onPressed: () => select(g),
                ),
            ],
          ),
        const SizedBox(height: 18),
        const Heading('Toutes les catégories', small: true),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, size) {
            final columns =
                (size.maxWidth / MediaQuery.textScalerOf(context).scale(112))
                    .floor()
                    .clamp(1, 3);
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final goal in Goal.values)
                  SizedBox(
                    width: (size.maxWidth - 8 * (columns - 1)) / columns,
                    child: Panel(
                      onTap: () => select(goal),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 14,
                        ),
                        child: Column(
                          children: [
                            TileIcon(
                              goal.icon,
                              tint: goal.color(theme.colorScheme),
                            ),
                            const SizedBox(height: 8),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                minHeight: columns == 1
                                    ? 0
                                    : MediaQuery.textScalerOf(context)
                                          .scale(38),
                              ),
                              child: Text(
                                goal.label,
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        TextButton(
          onPressed: () => setState(() => _all = true),
          child: const Text('Toutes les offres'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    final narrow =
        MediaQuery.textScalerOf(context).scale(210) + 136 >
        MediaQuery.sizeOf(context).width;
    if (model.revoked) {
      return MemberPage(
        bottom: widget.bottom,
        header: Heading('Opportunités', small: narrow),
        children: [LibraryStatus(model)],
      );
    }
    final p = widget.profile;
    final filtered = filters.labels.isNotEmpty;
    final showGrid = explore && !filtered && !_all;
    final feed = filters.feed(p, model.now);
    final health = model.library;
    final unavailable = health?.unavailable == true;
    final yes = <Offer>[], maybe = <Offer>[];
    for (final item in model.catalog) {
      switch (feed.match(item)) {
        case Match.yes:
          yes.add(item);
        case Match.uncertain:
          maybe.add(item);
        case Match.no:
          break;
      }
    }
    final checking = uncertain && maybe.isNotEmpty && !includeUnknown;
    final visible = includeUnknown
        ? [...yes, ...maybe]
        : checking
        ? maybe
        : yes;
    visible.sort((a, b) => feed.compare(a, b, order));
    final active = Theme.of(context).colorScheme.primary;
    final tabs = [
      for (final browse in [false, true])
        TextButton(
          onPressed: () {
            _all = false;
            _mode(browse);
          },
          style: TextButton.styleFrom(
            foregroundColor: explore == browse
                ? active
                : Theme.of(context).colorScheme.onSurfaceVariant,
            padding: const EdgeInsets.symmetric(horizontal: 10),
          ),
          child: Semantics(
            selected: explore == browse,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: explore == browse ? active : Colors.transparent,
                    width: 2,
                  ),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(browse ? 'Explorer' : 'Pour moi'),
              ),
            ),
          ),
        ),
      TextButton(onPressed: _saved, child: const Text('Mes recherches')),
    ];
    return MemberPage(
      key: PageStorageKey(explore ? 'exploration' : 'fil'),
      bottom: widget.bottom,
      header: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Heading('Opportunités', small: narrow),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Saisir une annonce privée',
                onPressed: () => addOffer(context, model),
                icon: const Icon(Icons.add),
              ),
              IconButton(
                tooltip: 'Mes favoris',
                onPressed: () => offerPage<void>(
                  context,
                  OfferLibrary(model, explore: () => _mode(true)),
                ),
                icon: const Icon(Icons.bookmark_outline),
              ),
            ],
          ),
        ],
      ),
      children: [
        Wrap(alignment: WrapAlignment.spaceBetween, children: tabs),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: query,
                textInputAction: TextInputAction.search,
                maxLength: 120,
                onSubmitted: (_) => model.remember(filters),
                onChanged: (v) => setState(() {
                  filters.query = v;
                  uncertain = false;
                }),
                decoration: InputDecoration(
                  hintText: narrow
                      ? 'Chercher'
                      : 'Métier, mot-clé ou organisme',
                  counterText: '',
                  prefixIcon: IconButton(
                    tooltip: 'Suggestions et recherches récentes',
                    icon: const Icon(Icons.search),
                    onPressed: () async {
                      final choice = await offerPage<Criteria>(
                        context,
                        _SearchSuggestions(model, filters.copy()),
                      );
                      if (mounted && choice != null) {
                        model.remember(choice);
                        _apply(choice);
                      }
                    },
                  ),
                  suffixIcon: query.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Effacer',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() {
                            query.clear();
                            filters.query = '';
                            uncertain = false;
                          }),
                        ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: 'Filtres',
              style: IconButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onPrimary,
                backgroundColor: active,
                minimumSize: const Size(48, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              onPressed: _filters,
              icon: const Icon(Icons.tune),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (!explore)
          OfferBanner(
            'Votre sélection',
            p.goalSummary,
            p.area + (p.includeRemote ? ' et télétravail' : ''),
            edit: widget.edit,
          ),
        if (filtered || (explore && _all))
          Wrap(
            spacing: 7,
            children: [
              for (final entry in filters.labels.entries.where(
                (e) => e.key != 'query',
              ))
                InputChip(
                  label: Text(entry.value, overflow: TextOverflow.ellipsis),
                  onDeleted: () => setState(() {
                    filters.remove(entry.key);
                    uncertain = false;
                  }),
                ),
              if (filtered)
                TextButton(
                  onPressed: () => setState(_clear),
                  child: const Text('Tout effacer'),
                ),
              if (explore)
                TextButton(
                  onPressed: () {
                    _all = false;
                    _mode(false);
                  },
                  child: const Text('Retour au fil'),
                ),
            ],
          ),
        if (showGrid)
          _explorer(context)
        else if (!model.loaded)
          LibraryStatus(model)
        else ...[
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Heading(explore ? 'Résultats' : 'À découvrir', small: true),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (visible.isNotEmpty)
                    IconButton(
                      tooltip: compact ? 'Vue cartes' : 'Vue compacte',
                      icon: Icon(
                        compact
                            ? Icons.grid_view_rounded
                            : Icons.view_list_outlined,
                      ),
                      onPressed: () => setState(() => compact = !compact),
                    ),
                  IconButton(
                    tooltip: 'Actualiser',
                    onPressed: model.busy ? null : model.reload,
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
            ],
          ),
          if (model.busy)
            const Text('Actualisation…')
          else if (model.searching && health == null)
            const Text('Vérification des sources…'),
          if (model.searchError != null ||
              health != null &&
                  (health.enabled == 0 || health.partial || unavailable))
            _SourcesStatus(model),
          if (health?.checked != null)
            Text(
              'Dernière collecte réussie le ${instantLabel(health!.checked!)}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (visible.isNotEmpty && !unavailable)
            Text(
              visible.length > limit
                  ? '$limit offres affichées sur ${visible.length}'
                  : '${visible.length} offre${visible.length > 1 ? 's' : ''} affichée${visible.length > 1 ? 's' : ''}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          if (maybe.isNotEmpty)
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text('Confirmées (${yes.length})'),
                  selected: !checking && !includeUnknown,
                  showCheckmark: false,
                  onSelected: (_) => setState(() {
                    uncertain = false;
                    filters.mixed = false;
                  }),
                ),
                ChoiceChip(
                  label: Text('À vérifier (${maybe.length})'),
                  selected: checking || includeUnknown,
                  showCheckmark: false,
                  onSelected: (_) => setState(() {
                    uncertain = true;
                    filters.mixed = false;
                  }),
                ),
              ],
            ),
          if (visible.length > 1)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                icon: const Icon(Icons.sort_rounded),
                label: Text(order.label),
                onPressed: () async {
                  final next = await memberSheet<Order>(
                    context,
                    'Trier par',
                    Builder(
                      builder: (sheet) => Column(
                        children: [
                          for (final value in Order.values)
                            MemberRow(
                              Icons.sort,
                              value.label,
                              selected: order == value,
                              onTap: () => Navigator.pop(sheet, value),
                            ),
                        ],
                      ),
                    ),
                  );
                  if (mounted && next != null) {
                    setState(() => filters.order = next);
                  }
                },
              ),
            ),
          if (checking)
            TextButton.icon(
              onPressed: () => setState(() {
                filters.mixed = true;
                uncertain = false;
              }),
              icon: const Icon(Icons.playlist_add),
              label: const Text('Inclure ces offres dans la liste'),
            ),
          if (visible.isEmpty &&
              !unavailable &&
              health?.partial != true &&
              health?.enabled != 0 &&
              model.searchError == null &&
              !model.searching &&
              !model.busy)
            _empty(model, filtered, maybe.isNotEmpty),
          if (visible.isEmpty && filters.place.isNotEmpty)
            OutlinedButton(
              onPressed: () => setState(() {
                filters.place = '';
                uncertain = false;
              }),
              child: const Text('Retirer le lieu et relancer'),
            ),
          for (final item in visible.take(limit))
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: OfferCard(
                model,
                item,
                compact: compact,
                reason: feed.reason(item),
                open: () =>
                    offerPage<void>(context, OfferDetail(model, item.key)),
              ),
            ),
          if (visible.length > limit)
            TextButton(
              onPressed: () => setState(() => limit += 30),
              child: const Text('Voir plus d’offres'),
            ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: model.searching ? null : _saveSearch,
            icon: const Icon(Icons.notifications_none),
            label: const Text(
              'Enregistrer la recherche',
              textAlign: TextAlign.center,
            ),
          ),
        ],
        TextButton(
          onPressed: () =>
              offerPage<void>(context, OfferLibrary(model, personal: true)),
          child: const Text('Mes ajouts'),
        ),
      ],
    );
  }

  int limit = 30;
  bool _all = false;
  Widget _empty(OfferController model, bool filtered, bool unknown) {
    if (unknown) {
      return EmptyOffers(
        Icons.help_outline,
        'Aucune correspondance confirmée',
        'Certaines annonces ne précisent pas tous vos critères.',
        'Voir les offres à vérifier',
        () => setState(() => uncertain = true),
      );
    }
    if (model.catalog.isEmpty) {
      return EmptyOffers(
        Icons.travel_explore_rounded,
        'Aucune offre publiée pour le moment',
        'Vous pouvez déjà garder une annonce trouvée ailleurs. Elle sera visible dans Mes ajouts.',
        'Saisir une annonce privée',
        () => addOffer(context, model),
      );
    }
    return EmptyOffers(
      Icons.manage_search,
      'Aucun résultat',
      'Essayez une autre sélection sans changer votre profil.',
      filtered ? 'Effacer les critères' : 'Explorer les catégories',
      filtered ? () => setState(_clear) : () => _mode(true),
    );
  }
}
