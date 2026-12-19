import 'package:material_ui/material_ui.dart';

import '../../../app/theme/roleap_colors.dart';
import '../../../shared/widgets/member_widgets.dart';
import '../../applications/domain/application.dart';
import '../../applications/presentation/application_pages.dart';
import '../../opportunities/presentation/offer_controller.dart';
import '../../opportunities/presentation/offer_widgets.dart';
import '../domain/statistics.dart';
import 'statistics_details.dart';
import 'statistics_widgets.dart';

enum _View {
  overview('Statistiques'),
  indicators('Indicateurs'),
  rates('Taux et effectifs'),
  evolution('Évolution'),
  dates('Dates à préciser');

  const _View(this.title);
  final String title;
}

const _quick = {'7': '7 jours', '30': '30 jours', 'all': 'Tout'};
const _space = SizedBox(height: 18);
const _divider = Divider(height: 1, indent: 66, endIndent: 16);

class StatisticsScreen extends StatefulWidget {
  const StatisticsScreen(this.offers, {super.key, this.bottom});
  final OfferController offers;
  final Widget? bottom;
  @override
  State<StatisticsScreen> createState() => _StatisticsScreenState();
}

class _StatisticsScreenState extends State<StatisticsScreen> {
  late final model = widget.offers.applications!;
  _View view = _View.overview;
  String period = '30';
  late Future<Statistics> report = model.statistics(period);

  void load(String value) {
    setState(() {
      period = value;
      report = model.statistics(period);
    });
  }

  void show(_View next) => setState(() => view = next);

  Future<void> pick(Statistics r) async {
    var value = await memberSheet<String>(
      context,
      'Choisir une période',
      Builder(
        builder: (sheet) => Column(
          children: [
            for (final entry in _quick.entries)
              if (view != _View.evolution || entry.key != 'all')
                MemberRow(
                  Icons.date_range_outlined,
                  periodTitle(entry.key),
                  selected: period == entry.key,
                  onTap: () => Navigator.pop(sheet, entry.key),
                ),
            MemberRow(
              Icons.calendar_month_outlined,
              'Mois ou année',
              subtitle: _quick.containsKey(period) ? null : periodTitle(period),
              onTap: () => Navigator.pop(sheet, 'calendar'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || value == null) return;
    if (value == 'calendar') {
      value = await chooseMonthOrYear(
        context,
        through: r.observed,
        value: _quick.containsKey(period) ? '${r.observed.year}' : period,
      );
    }
    if (mounted && value != null) load(value);
  }

  Widget selector(Statistics? r) {
    final t = Theme.of(context);
    final c = t.colorScheme;
    final vertical = MediaQuery.textScalerOf(context).scale(14) > 20;
    final choices = [
      for (final entry in _quick.entries)
        Semantics(
          button: true,
          selected: entry.key == period,
          child: Material(
            borderRadius: BorderRadius.circular(12),
            color: entry.key == period
                ? c.surfaceContainerLow
                : Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => load(entry.key),
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                alignment: Alignment.center,
                child: Text(
                  entry.value,
                  textAlign: TextAlign.center,
                  style: t.textTheme.labelLarge?.copyWith(
                    fontSize: 14,
                    color: entry.key == period ? c.primary : c.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
    ];
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        color: c.primary.withValues(alpha: .1),
      ),
      padding: const EdgeInsets.all(4),
      child: vertical
          ? Column(
              children: [
                ...choices,
                TextButton.icon(
                  onPressed: r == null ? null : () => pick(r),
                  icon: const Icon(Icons.date_range),
                  label: const Text('Mois ou année'),
                ),
              ],
            )
          : Row(
              children: [
                for (final choice in choices) Expanded(child: choice),
                IconButton(
                  tooltip: 'Mois ou année',
                  onPressed: r == null ? null : () => pick(r),
                  icon: Icon(Icons.calendar_month_outlined, color: c.primary),
                ),
              ],
            ),
    );
  }

  List<Widget> overview(Statistics r) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final count = r.dates.length;
    return [
      if (r.sent > 0) ...[
        ReportBanner(r),
        _space,
        Figures([
          ('${r.started}', r.started == 1 ? 'Commencé' : 'Commencés'),
          ('${r.interviews}', r.interviews == 1 ? 'Entretien' : 'Entretiens'),
          ('${r.accepted}', r.accepted == 1 ? 'Acceptation' : 'Acceptations'),
        ]),
      ] else ...[
        if (!_quick.containsKey(r.period))
          Heading(periodTitle(r.period), small: true, center: true),
        NoRates(() => pick(r)),
      ],
      const SizedBox(height: 25),
      const Heading('Explorer mes résultats', small: true),
      const SizedBox(height: 11),
      Panel(
        child: Column(
          children: [
            MemberRow(
              Icons.format_list_bulleted_rounded,
              'Indicateurs',
              subtitle: 'Dossiers et événements',
              onTap: () => show(_View.indicators),
            ),
            _divider,
            MemberRow(
              Icons.track_changes_rounded,
              'Taux et effectifs',
              subtitle: 'Réponse, entretien et réussite',
              tint: dark ? RoLeapColors.successDark : RoLeapColors.success,
              onTap: () => show(_View.rates),
            ),
            _divider,
            MemberRow(
              Icons.trending_up_rounded,
              'Évolution',
              tint: dark ? const Color(0xffc8a5ff) : const Color(0xff7234bc),
              subtitle: r.global
                  ? 'Comparer deux périodes'
                  : r.duration == 1
                  ? 'Comparaison sur un jour'
                  : 'Comparaison sur ${r.duration} jours',
              onTap: () => show(_View.evolution),
            ),
            if (count > 0) ...[
              _divider,
              MemberRow(
                Icons.event_outlined,
                count == 1 ? 'Une date à préciser' : '$count dates à préciser',
                tint: dark ? const Color(0xffffbc60) : const Color(0xff975000),
                subtitle: r.global
                    ? count == 1
                          ? 'Incluse dans le total général'
                          : 'Incluses dans le total général'
                    : 'Hors du bilan de la période',
                onTap: () => show(_View.dates),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  Future<void> edit(DateToReview date) async {
    final d = model.find(date.dossier);
    if (d == null || model.error != null) {
      await model.reload();
    }
    if (!mounted) return;
    final current = model.find(date.dossier);
    if (current != null && model.error == null) {
      await correctDate(context, widget.offers, current, eventId: date.event);
    }
    if (mounted) load(period);
  }

  Widget dates(Statistics r) => ListenableBuilder(
    listenable: model,
    builder: (context, _) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (r.dates.isEmpty)
          const ReportNote('Aucune date à préciser pour ce bilan.')
        else ...[
          ReportNote(
            r.global
                ? 'Le bilan global inclut les dates approximatives ou inconnues.'
                : 'Le bilan de la période exclut les activités dont la date est trop imprécise. Le bilan global les conserve.',
          ),
          _space,
          if (model.error != null) InlineError(model.error!.message),
          for (final date in r.dates) ...[
            _dateRow(date),
            const SizedBox(height: 12),
          ],
        ],
      ],
    ),
  );

  Widget _dateRow(DateToReview date) {
    final d = model.find(date.dossier);
    final name = switch (date.metric) {
      'sent' => 'Envoi complet',
      'interview' => 'Invitation à un entretien',
      'accepted' => 'Acceptation',
      'proposal' => 'Proposition reçue',
      'silent' => 'Sans réponse',
      'rejected' => 'Refus',
      'abandoned' => 'Abandon',
      _ => 'Activité',
    };
    final description = [
      d?.organization,
      name,
      date.date == null ? 'Date inconnue' : periodTitle(date.date!),
      if (d?.archived == true) 'Dossier archivé, à restaurer avant correction',
    ].nonNulls.join(' · ');
    return Panel(
      child: MemberRow(
        Icons.event_outlined,
        d?.title ?? 'Recharger le dossier',
        subtitle: description,
        onTap: model.busy ? null : () => edit(date),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final root = view == _View.overview;
    return PopScope(
      canPop: root,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && !root) show(_View.overview);
      },
      child: FutureBuilder<Statistics>(
        future: report,
        builder: (context, snapshot) {
          final ready = snapshot.connectionState == ConnectionState.done;
          final r = ready ? snapshot.data : null;
          final error = switch (snapshot.error) {
            TrackingFailure.setup =>
              'Les statistiques ne sont pas encore configurées.',
            TrackingFailure.session => TrackingFailure.session.message,
            _ => 'Impossible de charger le bilan. Vérifiez votre connexion.',
          };
          return MemberPage(
            key: ValueKey(view),
            bottom: root ? widget.bottom : null,
            header: OfferHeader(
              view.title,
              back: root ? null : () => show(_View.overview),
              trailing: IconButton(
                tooltip: 'Actualiser le bilan',
                onPressed: ready ? () => load(period) : null,
                icon: const Icon(Icons.refresh),
              ),
            ),
            children: [
              if (root) ...[selector(r), _space],
              if (!ready)
                Semantics(
                  liveRegion: true,
                  child: const Text(
                    'Chargement du bilan…',
                    textAlign: TextAlign.center,
                  ),
                )
              else if (r == null) ...[
                InlineError(error),
                FilledButton(
                  onPressed: () => load(period),
                  child: const Text('Réessayer'),
                ),
              ] else ...[
                ...switch (view) {
                  _View.overview => overview(r),
                  _View.indicators => [Indicators(r)],
                  _View.rates => [Rates(r)],
                  _View.evolution => [Evolution(r, () => pick(r))],
                  _View.dates => [dates(r)],
                },
                _space,
                Text(
                  [
                    if (!r.global &&
                        view != _View.indicators &&
                        view != _View.evolution)
                      dateRange(r.start!, r.end),
                    'Bilan au ${dayLabel(r.observed)} · Bamako',
                  ].join('\n'),
                  style: Theme.of(context).textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
