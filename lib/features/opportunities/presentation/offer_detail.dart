import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/widgets/member_widgets.dart';
import '../../applications/presentation/application_pages.dart';
import '../../profile/presentation/goals_screen.dart';
import '../domain/offer.dart';
import 'offer_controller.dart';
import 'offer_editor.dart';
import 'offer_widgets.dart';

/// La création ouvre la fiche confirmée, jamais une copie locale du brouillon.
Future<void> addOffer(BuildContext context, OfferController model) async {
  final result = await offerPage<Offer>(context, OfferEditor(model));
  if (context.mounted && result != null) {
    await offerPage<void>(
      context,
      OfferDetail(model, result.key, created: true),
    );
  }
}

class OfferDetail extends StatelessWidget {
  const OfferDetail(this.model, this.target, {super.key, this.created = false});
  final OfferController model;
  final OfferKey target;
  final bool created;

  Future<void> _edit(BuildContext context, Offer item) async {
    final saved = await offerPage<Offer>(
      context,
      OfferEditor(model, initial: item),
    );
    if (context.mounted && saved != null) {
      feedbackMessage(context, 'Modifications enregistrées.');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) {
      final item = model.find(target);
      if (item == null) {
        return MemberPage(
          onBack: () => Navigator.pop(context),
          children: [
            const Heading(
              'Fiche indisponible',
              subtitle: 'Cette annonce n’est plus accessible.',
            ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Revenir à la liste'),
            ),
          ],
        );
      }
      final ended = item.ended(model.now);
      final title = item.personal ? 'Mon annonce' : 'Opportunité';
      final label = [
        item.category?.label,
        if (item.personal) 'Privée',
        if (ended) 'Clôturée' else item.mode?.label,
      ].nonNulls.join(' · ');
      final due = dueLabel(item.deadline, item.instant);
      final facts = [
        item.duration,
        item.occupation,
        item.experienceLabel,
        item.payLabel ??
            switch (item.pay) {
              Pay.paid => 'Rémunération prévue',
              Pay.unpaid => 'Non rémunéré',
              _ => null,
            },
      ].nonNulls;
      return MemberPage(
        header: OfferHeader(title, trailing: FavoriteButton(model, item)),
        children: [
          OfferBanner(
            label,
            item.title,
            item.byline,
            icon: item.category?.icon ?? Icons.lock_outline,
          ),
          if (created)
            const Padding(
              padding: EdgeInsets.only(top: 16),
              child: Text('Annonce enregistrée dans votre espace.'),
            ),
          const SizedBox(height: 16),
          Panel(
            child: Column(
              children: [
                MemberRow(
                  Icons.event_outlined,
                  ended ? 'Offre clôturée' : 'Date limite',
                  subtitle: item.end == null
                      ? (ended ? 'Date non précisée' : 'Inconnue')
                      : due,
                  tint: ended ? Theme.of(context).colorScheme.error : null,
                ),
                if (facts.isNotEmpty)
                  MemberRow(
                    Icons.info_outline,
                    'Conditions',
                    subtitle: facts.join(' · '),
                  ),
                if (item.published != null)
                  MemberRow(
                    Icons.schedule,
                    'Publication',
                    subtitle: dayLabel(item.published!),
                  ),
                if (item.source != null)
                  MemberRow(
                    Icons.chat_bubble_outline,
                    'Source ou référence',
                    subtitle: item.source,
                  ),
                if (item.reference != null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: SelectableText(item.reference!),
                  ),
              ],
            ),
          ),
          if (item.description != null) ...[
            const SizedBox(height: 22),
            Heading(
              item.personal ? 'Notes et consignes' : 'Annonce originale',
              small: true,
            ),
            const SizedBox(height: 10),
            SelectableText(item.description!),
          ],
          const SizedBox(height: 18),
          if (model.applications != null) ...[
            TrackOfferButton(model, item),
            const SizedBox(height: 10),
          ],
          if (item.personal) ...[
            FilledButton.icon(
              onPressed: () => _edit(context, item),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Modifier mon annonce'),
            ),
            if (!ended &&
                !model.linked(target) &&
                model.favorite(target) == null &&
                item.end != null)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text(
                  'Ajoutez cette fiche aux favoris pour la garder après la clôture.',
                ),
              ),
          ] else ...[
            Panel(
              child: Column(
                children: [
                  for (final group in const {
                    'condition': 'Conditions de l’offre',
                    'document': 'Pièces à fournir',
                    'instruction': 'Consignes',
                  }.entries)
                    if (item.requirements.any((r) => r.kind == group.key))
                      MemberRow(
                        group.key == 'document'
                            ? Icons.description_outlined
                            : Icons.checklist,
                        group.value,
                        onTap: () => memberSheet<void>(
                          context,
                          group.value,
                          Column(
                            children: [
                              for (final r in item.requirements.where(
                                (r) => r.kind == group.key,
                              ))
                                MemberRow(
                                  r.necessity == 'uncertain'
                                      ? Icons.help_outline
                                      : Icons.notes,
                                  r.label,
                                  subtitle: [
                                    r.status,
                                    if (r.quote != null) '« ${r.quote} »',
                                  ].join('\n'),
                                ),
                            ],
                          ),
                        ),
                      ),
                  MemberRow(
                    Icons.language,
                    'Sources et dates',
                    subtitle: item.sources.isEmpty
                        ? 'Source non renseignée'
                        : '${item.sources.length} publication${item.sources.length > 1 ? 's' : ''}${item.conflictingDates ? ' · Dates différentes' : ''}',
                    onTap: item.sources.isEmpty
                        ? null
                        : () => offerPage<void>(context, _Sources(item)),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          FavoriteButton(model, item, full: true),
          if (created)
            TextButton(
              onPressed: () =>
                  offerPage<void>(context, OfferLibrary(model, personal: true)),
              child: const Text('Voir mes ajouts'),
            ),
        ],
      );
    },
  );
}

class _Sources extends StatelessWidget {
  const _Sources(this.item);
  final Offer item;
  Future<void> _visit(BuildContext context, Uri url) async {
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      /* Aucun détail technique ni adresse dans les journaux. */
    }
    if (context.mounted) {
      feedbackMessage(context, 'Impossible d’ouvrir cette source.');
    }
  }

  @override
  Widget build(BuildContext context) => MemberPage(
    header: const OfferHeader('Sources et dates'),
    children: [
      Heading(item.title, small: true, subtitle: item.byline),
      const SizedBox(height: 18),
      if (item.conflictingDates)
        Panel(
          child: MemberRow(
            Icons.warning_amber_rounded,
            'Dates différentes',
            subtitle:
                'Vérifiez la publication officielle. Échéance retenue dans RoLeap : ${dueLabel(item.deadline, item.instant)}.',
          ),
        ),
      for (final s in item.sources) ...[
        const SizedBox(height: 14),
        Panel(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  s.official ? 'Publication officielle' : 'Autre publication',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
                Text(s.name, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  s.deadline == null && s.instant == null
                      ? 'Date limite inconnue'
                      : 'Clôture le ${dueLabel(s.deadline, s.instant)}',
                ),
                if (s.published != null)
                  Text('Publiée le ${dayLabel(s.published!)}'),
                if (s.checked != null)
                  Text('Vérifiée le ${instantLabel(s.checked!)}'),
                const SizedBox(height: 8),
                SelectableText(s.link),
                if (s.address case final Uri url)
                  TextButton.icon(
                    onPressed: () => _visit(context, url),
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: const Text('Consulter la source'),
                  )
                else
                  const Text('Source indisponible'),
              ],
            ),
          ),
        ),
      ],
    ],
  );
}

// Les deux bibliothèques ont les mêmes actions de tri et de consultation.
// Un ajout privé et un signet restent deux notions indépendantes.
class OfferLibrary extends StatefulWidget {
  const OfferLibrary(
    this.model, {
    super.key,
    this.personal = false,
    this.explore,
  });
  final VoidCallback? explore;
  final OfferController model;
  final bool personal;
  @override
  State<OfferLibrary> createState() => _OfferLibraryState();
}

class _OfferLibraryState extends State<OfferLibrary> {
  int section = 0;
  bool byDeadline = false;
  @override
  Widget build(BuildContext context) {
    final model = widget.model;
    final mine = widget.personal;
    return ListenableBuilder(
      listenable: model,
      builder: (context, _) {
        final all = model.offers
            .where((o) => mine ? o.personal : model.favorite(o.key) != null)
            .toList();
        final closed = all.where((o) => o.ended(model.now)).length;
        final visible = all
            .where((o) => section == 0 || o.ended(model.now) == (section == 2))
            .toList();
        DateTime added(Offer o) => mine ? o.created : model.favorite(o.key)!;
        visible.sort((a, b) {
          if (byDeadline) {
            final order = (a.end?.millisecondsSinceEpoch ?? 8640000000000000)
                .compareTo(b.end?.millisecondsSinceEpoch ?? 8640000000000000);
            if (order != 0) return order;
          }
          return added(b).compareTo(added(a));
        });
        final labels = [
          'Toutes (${all.length})',
          'Ouvertes (${all.length - closed})',
          'Clôturées ($closed)',
        ];
        return MemberPage(
          header: OfferHeader(
            mine ? 'Mes ajouts' : 'Mes favoris',
            trailing: IconButton(
              tooltip: 'Actualiser',
              onPressed: model.busy ? null : model.reload,
              icon: const Icon(Icons.refresh),
            ),
          ),
          children: [
            if (!model.loaded)
              LibraryStatus(model)
            else if (all.isEmpty)
              EmptyOffers(
                mine ? Icons.lock_outline : Icons.bookmark_outline,
                mine ? 'Aucune annonce privée' : 'Aucun favori pour le moment',
                mine
                    ? 'Gardez une annonce reçue par message, sur une affiche ou de vive voix.'
                    : 'Utilisez le signet pour retrouver une offre ici. Aucune candidature ne sera créée.',
                mine
                    ? 'Saisir une annonce privée'
                    : 'Explorer les opportunités',
                mine
                    ? () => addOffer(context, model)
                    : () {
                        Navigator.pop(context);
                        widget.explore?.call();
                      },
              )
            else ...[
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                children: [
                  for (var i = 0; i < labels.length; i++)
                    ChoiceChip(
                      label: Text(labels[i]),
                      selected: section == i,
                      showCheckmark: false,
                      onSelected: (_) => setState(() => section = i),
                    ),
                ],
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  icon: const Icon(Icons.sort_rounded),
                  label: Text(byDeadline ? 'Date limite' : 'Ajouts récents'),
                  onPressed: () => setState(() => byDeadline = !byDeadline),
                ),
              ),
              if (visible.isEmpty)
                const Text('Aucune offre dans cette sélection.'),
              for (final o in visible)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: OfferCard(
                    model,
                    o,
                    compact: true,
                    open: () =>
                        offerPage<void>(context, OfferDetail(model, o.key)),
                  ),
                ),
              if (mine)
                OutlinedButton.icon(
                  icon: const Icon(Icons.add),
                  onPressed: () => addOffer(context, model),
                  label: const Text('Saisir une annonce privée'),
                ),
            ],
          ],
        );
      },
    );
  }
}
