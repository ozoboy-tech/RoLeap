import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/member_widgets.dart';
import '../../opportunities/presentation/offer_widgets.dart';
import '../domain/statistics.dart';
import 'statistics_widgets.dart';

const _space = SizedBox(height: 18);

class Indicators extends StatelessWidget {
  const Indicators(this.report, {super.key});
  final Statistics report;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final r = report;
    final figures = {
      'Opportunités enregistrées': '${r.saved}',
      'Dossiers commencés': '${r.started}',
      'Envois complets': '${r.sent}',
      'Abandons avant envoi': '${r.abandoned}',
      'Sans réponse': '${r.silent}',
      'Refus confirmés': '${r.rejected}',
      'Entretiens obtenus': '${r.interviews}',
      'Propositions reçues / acceptées': '${r.proposals} / ${r.accepted}',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Heading(
          periodTitle(r.period),
          small: true,
          subtitle: r.global ? null : dateRange(r.start!, r.end),
        ),
        _space,
        Panel(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                for (final entry in figures.entries) ...[
                  if (entry.key != figures.keys.first) const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 15),
                    child: MergeSemantics(
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: Text(
                              entry.key,
                              style: t.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: t.colorScheme.primary.withValues(
                                    alpha: .09,
                                  ),
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Text(
                                  entry.value,
                                  textAlign: TextAlign.center,
                                  style: t.textTheme.labelMedium?.copyWith(
                                    color: t.colorScheme.primary,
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
          ),
        ),
        _space,
        const ReportNote(
          'Un dossier peut figurer sur plusieurs lignes. Un entretien reporté ne compte qu’une fois. Les lignes ne s’additionnent pas.',
        ),
        _space,
        Text(
          'Les dates sont celles des actions confirmées, y compris dans les archives. « Sans réponse » retient les dossiers encore dans cet état à la date du bilan. Seules les préparations commencées dans RoLeap sont datées.',
          style: t.textTheme.bodySmall,
        ),
      ],
    );
  }
}

class Rates extends StatelessWidget {
  const Rates(this.report, {super.key});
  final Statistics report;
  @override
  Widget build(BuildContext context) {
    final r = report;
    final t = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReportBanner(r, detail: true),
        for (final (title, note, n) in [
          ('Réponse', 'Réponses de fond, hors accusés automatiques', r.replies),
          ('Entretien', 'Dossiers avec au moins un entretien', r.interviewed),
          ('Réussite', 'Dossiers avec une proposition acceptée', r.succeeded),
        ]) ...[
          _space,
          Panel(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 10,
                    children: [
                      Text(title, style: t.textTheme.titleMedium),
                      Text(
                        percentage(r.rate(n)),
                        style: t.textTheme.titleLarge?.copyWith(
                          color: t.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  if (r.sent > 0)
                    ExcludeSemantics(
                      child: LinearProgressIndicator(
                        value: r.rate(n),
                        minHeight: 7,
                        borderRadius: BorderRadius.circular(9),
                        backgroundColor: t.colorScheme.primary.withValues(
                          alpha: .14,
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  Text(
                    r.sent == 0 ? 'Taux indisponible' : '$n sur ${r.sent}',
                    style: t.textTheme.labelLarge,
                  ),
                  const SizedBox(height: 3),
                  Text(note, style: t.textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ],
        _space,
        ReportNote(
          'Chaque dossier envoyé compte une seule fois. Les suites connues au ${dayLabel(r.observed)} sont prises en compte, même après la période d’envoi.',
        ),
        _space,
        Text(
          'Une présélection, un test, une invitation à un entretien, une proposition, une décision sur celle-ci ou un refus comptent comme réponse de fond.',
          style: t.textTheme.bodySmall,
        ),
      ],
    );
  }
}

String _changeLabel(double? value) {
  final label = percentage(value);
  return value != null &&
          value > 0 &&
          !label.startsWith('<') &&
          !label.startsWith('>')
      ? '+$label'
      : label;
}

class Evolution extends StatelessWidget {
  const Evolution(this.report, this.pick, {super.key});
  final Statistics report;
  final VoidCallback pick;
  @override
  Widget build(BuildContext context) {
    final r = report;
    final t = Theme.of(context);
    final n = r.excluded;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            const Heading('Envois complets', small: true),
            TextButton.icon(
              onPressed: pick,
              iconAlignment: IconAlignment.end,
              icon: const Icon(Icons.expand_more),
              label: Text(r.global ? 'Choisir une période' : '${r.duration} j'),
            ),
          ],
        ),
        _space,
        if (r.global)
          const ReportNote(
            'Choisissez une période pour la comparer aux jours qui précèdent. Le bilan global regroupe toutes les dates.',
          )
        else ...[
          Panel(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Deux périodes de même durée',
                    style: t.textTheme.titleMedium,
                  ),
                  _space,
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (label, value, dates, color) in [
                        (
                          'Avant',
                          r.previousSent!,
                          dateRange(
                            r.previousStart!,
                            r.start!.subtract(const Duration(days: 1)),
                          ),
                          t.colorScheme.primary.withValues(alpha: .45),
                        ),
                        (
                          'Période choisie',
                          r.sent,
                          dateRange(r.start!, r.end),
                          t.colorScheme.primary,
                        ),
                      ])
                        Expanded(
                          child: Semantics(
                            label: '$label, $dates, $value envois complets',
                            excludeSemantics: true,
                            child: Column(
                              children: [
                                SizedBox(
                                  height:
                                      146 +
                                      MediaQuery.textScalerOf(context)
                                          .scale(26),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.end,
                                    children: [
                                      FittedBox(
                                        child: Text(
                                          '$value',
                                          style: t.textTheme.titleMedium,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Container(
                                        height:
                                            122 *
                                            value /
                                            math.max(
                                              1,
                                              math.max(r.previousSent!, r.sent),
                                            ),
                                        width: 80,
                                        decoration: BoxDecoration(
                                          color: color,
                                          borderRadius:
                                              const BorderRadius.vertical(
                                                top: Radius.circular(9),
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Divider(height: 1),
                                const SizedBox(height: 10),
                                Text(
                                  label,
                                  textAlign: TextAlign.center,
                                  style: t.textTheme.labelLarge,
                                ),
                                const SizedBox(height: 4),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                  ),
                                  child: Text(
                                    dates,
                                    textAlign: TextAlign.center,
                                    style: t.textTheme.bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          _space,
          Figures([
            ('${r.difference! > 0 ? '+' : ''}${r.difference}', 'Envois'),
            (_changeLabel(r.change), 'Évolution'),
          ]),
          if (r.previousSent == 0) ...[
            _space,
            const ReportNote(
              'Pourcentage indisponible. Aucun envoi complet sur la période précédente.',
            ),
          ],
          if (n > 0) ...[
            _space,
            ReportNote(
              n == 1
                  ? 'Un envoi sans date assez précise reste dans le total général, hors comparaison.'
                  : '$n envois sans date assez précise restent dans le total général, hors comparaison.',
            ),
          ],
        ],
      ],
    );
  }
}
