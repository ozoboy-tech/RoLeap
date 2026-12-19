import 'package:material_ui/material_ui.dart';

import '../../../app/theme/roleap_colors.dart';
import '../../../shared/widgets/member_widgets.dart';
import '../../applications/presentation/application_controller.dart';
import '../../opportunities/presentation/offer_widgets.dart';
import '../domain/statistics.dart';

String percentage(double? value) {
  if (value == null) return '—';
  final n = value * 100;
  if (n > 0 && n < .1) return '< 0,1 %';
  if (n < 0 && n > -.1) return '> −0,1 %';
  if (n < 100 && n > 99.9) return '> 99,9 %';
  if (n > -100 && n < -99.9) return '< −99,9 %';
  return '${n.toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '').replaceFirst('.', ',')} %';
}

String periodTitle(String period) => switch (period) {
  '7' || '30' => '$period derniers jours',
  'all' => 'Tout l’historique',
  _ when period.length == 7 => dayLabel(
    DateTime.parse('$period-01'),
  ).substring(2),
  _ => 'Année $period',
};

String dateRange(DateTime start, DateTime end) =>
    start == end ? dayLabel(end) : '${dayLabel(start)} – ${dayLabel(end)}';

/// Un résumé ne relance pas une lecture à chaque changement de disposition.
/// La clé de ce composant dépend de la révision des dossiers.
class HomeStatistics extends StatefulWidget {
  const HomeStatistics(
    this.model, {
    super.key,
    required this.open,
    required this.fallback,
  });
  final ApplicationController model;
  final VoidCallback open;
  final Widget fallback;
  @override
  State<HomeStatistics> createState() => _HomeStatisticsState();
}

class _HomeStatisticsState extends State<HomeStatistics> {
  late final report = widget.model.statistics('all');
  @override
  Widget build(BuildContext context) => FutureBuilder<Statistics>(
    future: report,
    builder: (_, snapshot) {
      final r = snapshot.data;
      if (r == null) return widget.fallback;
      return Semantics(
        button: true,
        label: 'Mes candidatures, tout l’historique',
        child: Figures([
          ('${r.active}', 'En cours'),
          ('${r.replies}', r.replies == 1 ? 'Réponse' : 'Réponses'),
          ('${r.interviews}', r.interviews == 1 ? 'Entretien' : 'Entretiens'),
        ], onTap: widget.open),
      );
    },
  );
}

class Figures extends StatelessWidget {
  const Figures(this.values, {super.key, this.onTap});
  final List<(String, String)> values;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final vertical =
        MediaQuery.sizeOf(context).width < 355 ||
        MediaQuery.textScalerOf(context).scale(14) > 17 ||
        values.any((v) => v.$1.length > (values.length == 3 ? 6 : 9));
    final cells = [
      for (final (value, label) in values)
        MergeSemantics(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                value,
                textAlign: TextAlign.center,
                style: t.textTheme.titleLarge,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                textAlign: TextAlign.center,
                style: t.textTheme.bodySmall,
              ),
            ],
          ),
        ),
    ];
    return Panel(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
        child: vertical
            ? Column(
                children: [
                  for (final cell in cells) ...[
                    if (cell != cells.first) const Divider(height: 26),
                    cell,
                  ],
                ],
              )
            : Row(
                children: [
                  for (final cell in cells) ...[
                    if (cell != cells.first)
                      Container(
                        width: 1,
                        height: 40,
                        color: t.colorScheme.outlineVariant,
                      ),
                    Expanded(child: cell),
                  ],
                ],
              ),
      ),
    );
  }
}

class ReportBanner extends StatelessWidget {
  const ReportBanner(this.report, {super.key, this.detail = false});
  final Statistics report;
  final bool detail;
  @override
  Widget build(BuildContext context) {
    final r = report;
    final t = Theme.of(context).textTheme;
    final rate = r.rate(r.replies);
    final roomy =
        MediaQuery.sizeOf(context).width >= 370 &&
        MediaQuery.textScalerOf(context).scale(14) <= 16;
    final small = t.bodySmall?.copyWith(color: Colors.white);
    final replies = r.replies == 1
        ? '1 dossier avec réponse de fond'
        : '${r.replies} dossiers avec réponse de fond';
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xff5549df), Color(0xff4235bf), Color(0xff312879)],
        ),
      ),
      child: Stack(
        alignment: Alignment.centerRight,
        children: [
          Positioned(
            right: -38,
            child: ExcludeSemantics(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  for (double size = 106; size <= 182; size += 19)
                    Container(
                      width: size,
                      height: size,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withValues(alpha: .15),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(19),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        periodTitle(r.period).toUpperCase(),
                        style: small?.copyWith(
                          letterSpacing: .9,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        r.sent == 1
                            ? '1 envoi complet'
                            : '${r.sent} envois complets',
                        style: t.titleLarge?.copyWith(
                          color: Colors.white,
                          fontSize: 23,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        detail
                            ? r.global
                                  ? 'Toutes dates confondues'
                                  : 'Envois datés de la période'
                            : roomy
                            ? replies
                            : '$replies\n${percentage(rate)}',
                        style: small,
                      ),
                    ],
                  ),
                ),
                if (roomy) ...[
                  const SizedBox(width: 9),
                  if (detail)
                    const SizedBox.square(
                      dimension: 70,
                      child: Icon(
                        Icons.track_changes_rounded,
                        size: 40,
                        color: Colors.white,
                      ),
                    )
                  else
                    Semantics(
                      label: 'Taux de réponse, ${percentage(rate)}',
                      excludeSemantics: true,
                      child: SizedBox.square(
                        dimension: 70,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            CircularProgressIndicator(
                              value: rate,
                              color: Colors.white,
                              backgroundColor: Colors.white24,
                              strokeCap: StrokeCap.round,
                              strokeWidth: 5,
                            ),
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: FittedBox(
                                  child: Text(
                                    percentage(rate),
                                    style: t.titleMedium?.copyWith(
                                      color: Colors.white,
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
        ],
      ),
    );
  }
}

class ReportNote extends StatelessWidget {
  const ReportNote(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: t.colorScheme.primary.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: t.colorScheme.primary,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: t.textTheme.bodySmall?.copyWith(
                color: t.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class NoRates extends StatelessWidget {
  const NoRates(this.pick, {super.key});
  final VoidCallback pick;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Center(
        child: Container(
          width: 92,
          height: 92,
          margin: const EdgeInsets.symmetric(vertical: 25),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white38, width: 6),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xff877bff),
                RoLeapColors.indigo,
                RoLeapColors.deep,
              ],
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x464f46e5),
                blurRadius: 25,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: const Icon(
            Icons.trending_up_rounded,
            color: Colors.white,
            size: 42,
          ),
        ),
      ),
      const Heading(
        'Taux indisponibles',
        center: true,
        small: true,
        subtitle: 'Aucun envoi complet sur cette période.',
      ),
      const SizedBox(height: 22),
      const Figures([('—', 'Réponse'), ('—', 'Entretien'), ('—', 'Réussite')]),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: pick,
        child: const Text('Changer de période', textAlign: TextAlign.center),
      ),
    ],
  );
}
