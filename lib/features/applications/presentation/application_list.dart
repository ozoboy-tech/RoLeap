part of 'application_pages.dart';

class ApplicationSummary extends StatelessWidget {
  const ApplicationSummary(this.offers, this.open, {super.key});
  final OfferController offers;
  final VoidCallback open;
  @override
  Widget build(BuildContext context) {
    final model = offers.applications!;
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        final active = model.active;
        if (!model.loaded || model.error != null) return _Service(model);
        if (model.all.isEmpty) {
          return Panel(
            child: MemberRow(
              Icons.inbox_outlined,
              'Aucune candidature pour le moment',
              subtitle: 'Vos dossiers apparaîtront ici.',
              onTap: open,
            ),
          );
        }
        final sent = model.all.where((d) => d.sent).length;
        final archives = model.all.where((d) => d.archived).length;
        return HomeStatistics(
          model,
          key: ValueKey(model.revision),
          open: open,
          fallback: Panel(
            child: MemberRow(
              Icons.work_outline,
              '${active.length} en cours',
              subtitle:
                  '${sent == 1 ? '1 dépôt complet' : '$sent dépôts complets'} · ${archives == 1 ? '1 archive' : '$archives archives'}',
              onTap: open,
            ),
          ),
        );
      },
    );
  }
}

class PriorityCard extends StatelessWidget {
  const PriorityCard(this.offers, this.fallback, {super.key});
  final OfferController offers;
  final Widget fallback;
  @override
  Widget build(BuildContext context) {
    final model = offers.applications!;
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        final d = model.active.firstOrNull;
        if (d == null || model.error != null) return fallback;
        return _Banner(
          d,
          priority: true,
          open: () => openDossier(context, offers, d),
        );
      },
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner(this.dossier, {this.priority = false, this.open});
  final Dossier dossier;
  final bool priority;
  final VoidCallback? open;
  @override
  Widget build(BuildContext context) {
    final d = dossier;
    final theme = Theme.of(context);
    final compact =
        MediaQuery.sizeOf(context).width < 355 ||
        MediaQuery.textScalerOf(context).scale(14) > 19;
    final small = theme.textTheme.bodySmall?.copyWith(color: Colors.white);
    final name = [
      d.organization == d.title ? null : d.organization,
      d.category?.label,
    ].nonNulls.join(' · ');
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: theme.brightness == Brightness.dark
              ? const [Color(0xff494395), Color(0xff211d4c)]
              : const [Color(0xff6055dc), Color(0xff302788)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        priority
                            ? 'À SUIVRE'
                            : name.isEmpty
                            ? 'MON DOSSIER'
                            : name.toUpperCase(),
                        style: small?.copyWith(
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        d.title,
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                      if (priority && name.isNotEmpty) Text(name, style: small),
                      const SizedBox(height: 6),
                      Text(d.label, style: small?.copyWith(fontSize: 15)),
                      if (compact && d.mandatory.isNotEmpty)
                        Text(
                          '${d.done} sur ${d.mandatory.length} démarches',
                          style: small,
                        ),
                    ],
                  ),
                ),
                if (!compact && d.mandatory.isNotEmpty) ...[
                  const SizedBox(width: 10),
                  Semantics(
                    label:
                        '${d.done} sur ${d.mandatory.length} démarches obligatoires',
                    excludeSemantics: true,
                    child: SizedBox.square(
                      dimension: 64,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CircularProgressIndicator(
                            value: d.done / d.mandatory.length,
                            color: const Color(0xff80f2ce),
                            backgroundColor: Colors.white24,
                            strokeWidth: 5,
                            strokeCap: StrokeCap.round,
                          ),
                          Center(
                            child: Padding(
                              padding: const EdgeInsets.all(7),
                              child: FittedBox(
                                child: Text(
                                  d.progress,
                                  style: small?.copyWith(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
            if (priority) ...[
              _gap,
              Text(
                [d.next, if (d.due != null) dayLabel(d.due!)].join(' · '),
                style: small?.copyWith(fontSize: 15),
              ),
              _gap,
              FilledButton.icon(
                onPressed: open,
                style: FilledButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xff312987),
                ),
                label: const Text(
                  'Reprendre le dossier',
                  textAlign: TextAlign.center,
                ),
                icon: const Icon(Icons.arrow_forward),
                iconAlignment: IconAlignment.end,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

enum _Order { action, recent, name }

enum _Section { current, finished, archived }

class ApplicationList extends StatefulWidget {
  const ApplicationList(
    this.offers,
    this.bottom, {
    super.key,
    required this.statistics,
  });
  final VoidCallback statistics;
  final OfferController offers;
  final Widget bottom;
  @override
  State<ApplicationList> createState() => _ApplicationListState();
}

class _ApplicationListState extends State<ApplicationList> {
  late final model = widget.offers.applications!;
  var section = _Section.current;
  String search = '';
  _Order order = _Order.action;
  Goal? category;
  Phase? phase;
  bool thisMonth = false, success = false;
  bool get filtered =>
      category != null ||
      phase != null ||
      thisMonth ||
      search.isNotEmpty ||
      success;
  void reset() => setState(() {
    search = '';
    category = null;
    phase = null;
    thisMonth = false;
    success = false;
    order = _Order.action;
  });
  Widget sections(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final compact =
        MediaQuery.textScalerOf(context).scale(14) > 18 ||
        MediaQuery.sizeOf(context).width < 350;
    final entries = [
      for (final s in _Section.values)
        Semantics(
          selected: s == section,
          button: true,
          child: Material(
            borderRadius: BorderRadius.circular(12),
            color: s == section ? c.surface : Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() {
                section = s;
                success = false;
              }),
              child: Container(
                alignment: Alignment.center,
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  switch (s) {
                    _Section.current => 'En cours (${model.active.length})',
                    _Section.finished => 'Clôturées',
                    _Section.archived => 'Archives',
                  },
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelMedium?.copyWith(
                    fontSize: 13,
                    color: s == section ? c.primary : c.onSurfaceVariant,
                    fontWeight: s == section
                        ? FontWeight.bold
                        : FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
    ];
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.primary.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: compact
            ? Column(children: entries)
            : Row(
                children: [for (final entry in entries) Expanded(child: entry)],
              ),
      ),
    );
  }

  Widget card(BuildContext context, Dossier d) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final (icon, tint) = switch (d.status) {
      Progress.partial => (
        Icons.language,
        dark ? const Color(0xffffc16c) : const Color(0xff965009),
      ),
      Progress.interview || Progress.accepted || Progress.proposal => (
        Icons.handshake_outlined,
        dark ? const Color(0xff6bedd3) : const Color(0xff006852),
      ),
      Progress.rejected ||
      Progress.declined => (Icons.inventory_2_outlined, c.error),
      _ => (
        d.sent ? Icons.mark_email_read_outlined : Icons.work_outline,
        c.primary,
      ),
    };
    final info = [
      if (d.active && d.checkDue(widget.offers.now))
        'Délai de réponse écoulé'
      else if (d.active) ...[
        if (d.next != d.label) d.next,
        if (d.due != null)
          d.due == d.currentEvent?.appointment
              ? instantLabel(d.due!)
              : dayLabel(d.due!),
      ],
      if (d.incomplete) 'À compléter',
    ].join(' · ');
    return Panel(
      onTap: () => openDossier(context, widget.offers, d),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                TileIcon(icon, tint: tint),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d.title, style: theme.textTheme.titleMedium),
                      if (d.organization != null && d.title != d.organization)
                        Text(
                          d.organization!,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: c.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.onSurfaceVariant),
              ],
            ),
            _gap,
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: .11),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Text(
                    [
                      d.label,
                      if (d.status == Progress.partial) d.progress,
                    ].join(' · '),
                    style: theme.textTheme.labelMedium?.copyWith(color: tint),
                  ),
                ),
                if (info.isNotEmpty)
                  Text(info, style: theme.textTheme.labelMedium),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void filters() {
    var goal = category, stage = phase, sort = order;
    var term = search, month = thisMonth;
    memberSheet<void>(
      context,
      'Trier et filtrer',
      StatefulBuilder(
        builder: (sheet, update) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _input('Poste ou organisme', 180, (v) => term = v, initial: term),
            _gap,
            _Select<Goal?>('Catégorie', Icons.category_outlined, goal, {
              null: 'Toutes',
              for (final g in Goal.values) g: g.label,
            }, (v) => update(() => goal = v)),
            _gap,
            _Select<Phase?>('Étape du dossier', Icons.timeline, stage, {
              null: 'Toutes',
              for (final s in Phase.values) s: s.label,
            }, (v) => update(() => stage = v)),
            _gap,
            _Select('Trier par', Icons.sort, sort, const {
              _Order.action: 'Prochaine échéance',
              _Order.recent: 'Dernière activité',
              _Order.name: 'Intitulé',
            }, (v) => update(() => sort = v)),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Dépôts de ce mois'),
              value: month,
              onChanged: (v) => update(() => month = v!),
            ),
            FilledButton(
              onPressed: () {
                setState(() {
                  category = goal;
                  phase = stage;
                  order = sort;
                  search = term;
                  thisMonth = month;
                });
                Navigator.pop(sheet);
              },
              child: const Text('Afficher les dossiers'),
            ),
            TextButton(
              onPressed: () {
                reset();
                Navigator.pop(sheet);
              },
              child: const Text('Réinitialiser'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) {
      final month = isoDay(widget.offers.now).substring(0, 7);
      final rows =
          model.all.where((d) {
            if (section == _Section.archived
                ? !d.archived
                : d.archived ||
                      d.status.closed != (section == _Section.finished)) {
              return false;
            }
            return (!success || d.status == Progress.accepted) &&
                (phase == null || phase == d.status.phase) &&
                (category == null || category == d.category) &&
                (!thisMonth || (d.sentDate?.startsWith(month) ?? false)) &&
                normalize('${d.title} ${d.organization ?? ''}')
                    .contains(normalize(search));
          }).toList()..sort((a, b) {
            if (order == _Order.name) {
              return normalize(a.title).compareTo(normalize(b.title));
            }
            final time = order == _Order.action ? compareDate(a.due, b.due) : 0;
            return time != 0 ? time : b.updated.compareTo(a.updated);
          });
      return MemberPage(
        bottom: widget.bottom,
        header: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Heading(
              'Candidatures',
              small:
                  MediaQuery.sizeOf(context).width < 375 ||
                  MediaQuery.textScalerOf(context).scale(14) > 17,
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Statistiques',
                  icon: const Icon(Icons.bar_chart_rounded),
                  onPressed: widget.statistics,
                ),
                IconButton(
                  tooltip: 'Actualiser',
                  icon: const Icon(Icons.refresh),
                  onPressed: model.busy ? null : model.reload,
                ),
                IconButton.filled(
                  tooltip: 'Ajouter une candidature',
                  icon: const Icon(Icons.add),
                  onPressed: !model.loaded || model.busy
                      ? null
                      : () => addApplication(context, widget.offers),
                ),
              ],
            ),
          ],
        ),
        children: [
          if (!model.loaded || model.error != null)
            _Service(model)
          else ...[
            sections(context),
            _gap,
            Row(
              children: [
                Expanded(
                  child: Text(
                    section == _Section.current
                        ? 'À suivre'
                        : '${rows.length} dossiers',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                TextButton.icon(
                  onPressed: filters,
                  icon: const Icon(Icons.tune),
                  label: Text(filtered ? 'Filtres actifs' : 'Filtres'),
                ),
              ],
            ),
            if (section == _Section.archived)
              Align(
                alignment: Alignment.centerLeft,
                child: FilterChip(
                  label: const Text('Réussites'),
                  selected: success,
                  onSelected: (v) => setState(() => success = v),
                ),
              ),
            if (filtered)
              TextButton(
                onPressed: reset,
                child: const Text('Réinitialiser les filtres'),
              ),
            if (rows.isEmpty) ...[
              _space,
              Panel(
                child: MemberRow(
                  Icons.folder_open_outlined,
                  filtered
                      ? 'Aucun résultat'
                      : switch (section) {
                          _Section.current => 'Aucun dossier en cours',
                          _Section.finished => 'Aucune candidature clôturée',
                          _Section.archived => 'Aucune archive',
                        },
                  subtitle: filtered
                      ? 'Modifiez les filtres pour élargir la recherche.'
                      : section == _Section.current
                      ? 'Vous pouvez suivre une démarche, même sans annonce ni CV.'
                      : 'Vos dossiers et leur historique resteront accessibles ici.',
                ),
              ),
            ],
            for (final d in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: card(context, d),
              ),
            _gap,
            OutlinedButton.icon(
              icon: const Icon(Icons.add),
              onPressed: model.busy
                  ? null
                  : () => addApplication(context, widget.offers),
              label: const Text('Suivre une candidature'),
            ),
          ],
        ],
      );
    },
  );
}
