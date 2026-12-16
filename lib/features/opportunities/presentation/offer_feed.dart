import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/member_widgets.dart';
import '../../profile/domain/profile.dart';
import '../../profile/presentation/goals_screen.dart';
import '../domain/feed.dart';
import '../domain/offer.dart';
import 'offer_controller.dart';
import 'offer_detail.dart';
import 'offer_widgets.dart';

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
  bool explore = false,
      compact = false,
      uncertain = false,
      includeUnknown = false;
  bool paid = false, remote = false;
  String place = '';
  Goal? category;
  Order order = Order.relevance;
  // Les filtres ponctuels d'Explorer ne remplacent jamais ceux du fil.
  ({
    String query,
    String place,
    bool paid,
    bool remote,
    bool mixed,
    bool uncertain,
    Order order,
  })?
  _previous;

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  void _clear() {
    query.clear();
    category = null;
    paid = remote = uncertain = includeUnknown = false;
    place = '';
  }

  void _mode(bool browse) {
    FocusScope.of(context).unfocus();
    setState(() {
      if (!explore && browse) {
        _previous = (
          query: query.text,
          place: place,
          paid: paid,
          remote: remote,
          mixed: includeUnknown,
          uncertain: uncertain,
          order: order,
        );
      }
      explore = browse;
      _clear();
      _all = false;
      order = explore ? Order.recent : Order.relevance;
      final saved = _previous;
      if (!browse && saved != null) {
        query.text = saved.query;
        place = saved.place;
        paid = saved.paid;
        remote = saved.remote;
        includeUnknown = saved.mixed;
        uncertain = saved.uncertain;
        order = saved.order;
        _previous = null;
      }
    });
  }

  Future<void> _filters() async {
    FocusScope.of(context).unfocus();
    var location = place;
    var money = paid;
    var distance = remote;
    var mixed = includeUnknown;
    final ok = await memberSheet<bool>(
      context,
      'Filtres',
      StatefulBuilder(
        builder: (sheet, refresh) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              initialValue: location,
              decoration: const InputDecoration(labelText: 'Ville ou pays'),
              onChanged: (v) => location = v,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('À distance uniquement'),
              value: distance,
              onChanged: (v) => refresh(() => distance = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Rémunération confirmée'),
              value: money,
              onChanged: (v) => refresh(() => money = v),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Inclure les offres à vérifier'),
              value: mixed,
              onChanged: (v) => refresh(() => mixed = v),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(sheet, true),
              child: const Text('Appliquer'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(sheet, false),
              child: const Text('Réinitialiser les filtres'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || ok == null) return;
    setState(() {
      place = ok ? location.trim() : '';
      paid = ok && money;
      remote = ok && distance;
      includeUnknown = ok && mixed;
      uncertain = false;
    });
  }

  Widget _explorer(BuildContext context) {
    final theme = Theme.of(context);
    final goals = widget.profile.goals;
    void select(Goal goal) => setState(() {
      category = goal;
      uncertain = false;
    });
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Expanded(child: Heading('Mes objectifs', small: true)),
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
    final p = widget.profile;
    final filtered =
        query.text.isNotEmpty ||
        place.isNotEmpty ||
        paid ||
        remote ||
        category != null;
    final showGrid = explore && !filtered && !_all;
    final feed = Feed(
      profile: explore ? null : p,
      category: category,
      query: query.text,
      paid: paid,
      remote: remote,
      place: place,
    );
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
      TextButton(
        onPressed: () =>
            offerPage<void>(context, OfferLibrary(model, personal: true)),
        child: const Text('Mes ajouts'),
      ),
    ];
    return MemberPage(
      key: PageStorageKey(explore ? 'exploration' : 'fil'),
      bottom: widget.bottom,
      header: Row(
        children: [
          const Expanded(child: Heading('Opportunités')),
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
      children: [
        Wrap(alignment: WrapAlignment.spaceBetween, children: tabs),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: query,
                textInputAction: TextInputAction.search,
                onChanged: (_) => setState(() => uncertain = false),
                decoration: InputDecoration(
                  hintText: 'Métier, mot-clé ou organisme',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: query.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Effacer',
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(query.clear),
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
              if (category != null)
                InputChip(
                  label: Text(category!.label),
                  onDeleted: () => setState(() => category = null),
                ),
              if (place.isNotEmpty)
                InputChip(
                  label: Text(place),
                  onDeleted: () => setState(() => place = ''),
                ),
              if (remote)
                InputChip(
                  label: const Text('À distance'),
                  onDeleted: () => setState(() => remote = false),
                ),
              if (paid)
                InputChip(
                  label: const Text('Rémunéré'),
                  onDeleted: () => setState(() => paid = false),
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
          Row(
            children: [
              Expanded(
                child: Heading(
                  explore ? 'Résultats' : 'À découvrir',
                  small: true,
                ),
              ),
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
          if (model.busy) const Text('Actualisation…'),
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
                    includeUnknown = false;
                  }),
                ),
                ChoiceChip(
                  label: Text('À vérifier (${maybe.length})'),
                  selected: checking || includeUnknown,
                  showCheckmark: false,
                  onSelected: (_) => setState(() {
                    uncertain = true;
                    includeUnknown = false;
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
                          for (final value in Order.values.where(
                            (v) => !explore || v != Order.relevance,
                          ))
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
                  if (mounted && next != null) setState(() => order = next);
                },
              ),
            ),
          if (visible.isEmpty) _empty(model, filtered, maybe.isNotEmpty),
          for (final item in visible)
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
        ],
      ],
    );
  }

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
