import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/member_widgets.dart';
import '../../../shared/widgets/roleap_primary_button.dart';
import '../domain/profile.dart';

extension GoalAppearance on Goal {
  IconData get icon => switch (this) {
    Goal.employment => Icons.work_outline_rounded,
    Goal.internship => Icons.school_outlined,
    Goal.apprenticeship => Icons.swap_horiz_rounded,
    Goal.freelance => Icons.laptop_mac_rounded,
    Goal.civilService => Icons.account_balance_outlined,
    Goal.scholarship => Icons.workspace_premium_outlined,
    Goal.training => Icons.menu_book_rounded,
    Goal.international => Icons.language_rounded,
    Goal.volunteering => Icons.favorite_border_rounded,
  };

  Color? color(ColorScheme c) => switch (this) {
    Goal.apprenticeship || Goal.volunteering =>
      c.brightness == Brightness.dark
          ? const Color(0xff69deb9)
          : const Color(0xff08785b),
    Goal.scholarship =>
      c.brightness == Brightness.dark
          ? const Color(0xffffd184)
          : const Color(0xff935b00),
    Goal.training || Goal.civilService =>
      c.brightness == Brightness.dark
          ? const Color(0xffdfb7ff)
          : const Color(0xff7837aa),
    _ => null,
  };
}

class SetupProgress extends StatelessWidget {
  const SetupProgress(this.step, {super.key});
  final int step;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            Text(
              step == 1 ? 'Vos objectifs' : 'Votre zone de recherche',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: c.primary, fontWeight: FontWeight.w600),
            ),
            Text(
              'Étape $step sur 2',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          spacing: 8,
          children: [
            for (var i = 1; i <= 2; i++)
              Expanded(
                child: Container(
                  height: 5,
                  decoration: BoxDecoration(
                    color: i <= step ? c.primary : c.outlineVariant,
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 22),
      ],
    );
  }
}

class GoalPicker extends StatefulWidget {
  const GoalPicker({
    super.key,
    required this.initial,
    required this.onNext,
    this.email,
    this.onLogout,
    this.onBack,
  });
  final List<Goal> initial;
  final String? email;
  final ValueChanged<List<Goal>> onNext;
  final VoidCallback? onLogout;
  final VoidCallback? onBack;
  @override
  State<GoalPicker> createState() => _GoalPickerState();
}

class _GoalPickerState extends State<GoalPicker> {
  late final selected = [...widget.initial];
  bool missing = false;

  Future<void> _next() async {
    if (selected.isEmpty) {
      setState(() => missing = true);
      return;
    }
    // Aucun objectif n'est présumé prioritaire lors de la première sélection.
    if (selected.length > 1) {
      Goal? primary = selected.contains(widget.initial.firstOrNull)
          ? widget.initial.firstOrNull
          : null;
      final choice = await memberSheet<Goal>(
        context,
        'Votre objectif principal',
        StatefulBuilder(
          builder: (sheet, refresh) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Quelle catégorie voulez-vous voir en premier ? Les autres resteront dans votre fil.',
              ),
              const SizedBox(height: 18),
              ..._priorityRows(
                selected,
                primary,
                (goal) => refresh(() => primary = goal),
              ),
              const SizedBox(height: 16),
              if (primary == null)
                const FilledButton(
                  onPressed: null,
                  child: Text('Confirmer ma priorité'),
                )
              else
                RoLeapPrimaryButton(
                  label: 'Confirmer ma priorité',
                  onPressed: () => Navigator.pop(sheet, primary),
                ),
              TextButton(
                onPressed: () => Navigator.pop(sheet),
                child: const Text('Modifier ma sélection'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || choice == null) return;
      widget.onNext([choice, ...selected.where((g) => g != choice)]);
    } else {
      widget.onNext([...selected]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    return MemberPage(
      onBack: widget.onBack,
      onLogout: widget.onLogout,
      children: [
        if (widget.onBack == null) const SetupProgress(1),
        const Heading(
          'Que cherchez-vous ?',
          subtitle: 'Choisissez une ou plusieurs catégories.',
        ),
        const SizedBox(height: 22),
        // Les lignes grandissent avec les libellés. Aucun texte n'est rogné.
        LayoutBuilder(
          builder: (context, size) {
            final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
            final count = size.maxWidth / scale >= 345
                ? 3
                : size.maxWidth / scale >= 232
                ? 2
                : 1;
            return Column(
              spacing: 9,
              children: [
                for (var start = 0; start < Goal.values.length; start += count)
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 9,
                      children: [
                        for (final goal in Goal.values.skip(start).take(count))
                          Expanded(
                            child: Builder(
                              builder: (context) {
                                final active = selected.contains(goal);
                                return Semantics(
                                  checked: active,
                                  button: true,
                                  child: Panel(
                                    selected: active,
                                    onTap: () => setState(() {
                                      missing = false;
                                      if (!selected.remove(goal)) {
                                        selected.add(goal);
                                      }
                                    }),
                                    child: Stack(
                                      children: [
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            4,
                                            15,
                                            4,
                                            12,
                                          ),
                                          child: Column(
                                            mainAxisAlignment:
                                                MainAxisAlignment.center,
                                            children: [
                                              TileIcon(
                                                goal.icon,
                                                selected: active,
                                                tint: goal.color(c),
                                              ),
                                              const SizedBox(height: 11),
                                              SizedBox(
                                                width: double.infinity,
                                                child: Text(
                                                  goal.label,
                                                  textAlign: TextAlign.center,
                                                  style: theme
                                                      .textTheme
                                                      .labelLarge
                                                      ?.copyWith(
                                                        fontSize: 13.3,
                                                        letterSpacing: -.35,
                                                        height: 1.22,
                                                      ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (active)
                                          Positioned(
                                            right: 5,
                                            top: 5,
                                            child: Icon(
                                              Icons.check_circle,
                                              size: 19,
                                              color: c.primary,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        for (
                          var i = 0;
                          i < start + count - Goal.values.length;
                          i++
                        )
                          const Spacer(),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        Panel(
          child: MemberRow(
            Icons.explore_outlined,
            'Je préfère explorer',
            subtitle: 'Découvrir les neuf catégories',
            onTap: () => widget.onNext(const []),
          ),
        ),
        if (missing)
          const InlineError(
            'Choisissez une catégorie ou « Je préfère explorer ».',
          ),
        const SizedBox(height: 26),
        RoLeapPrimaryButton(
          label: 'Continuer',
          showArrow: true,
          onPressed: _next,
        ),
        const SizedBox(height: 14),
        if (widget.onBack != null)
          TextButton(onPressed: widget.onBack, child: const Text('Annuler'))
        else
          Text(
            'Vous pourrez modifier ces choix dans votre profil.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        if (widget.email != null) ...[
          const SizedBox(height: 8),
          Text(
            widget.email!,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall,
          ),
        ],
      ],
    );
  }
}

List<Widget> _priorityRows(
  List<Goal> goals,
  Goal? primary,
  ValueChanged<Goal> choose,
) => [
  for (final goal in goals)
    Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Panel(
        selected: primary == goal,
        child: MemberRow(
          goal.icon,
          goal.label,
          subtitle: primary == null
              ? null
              : primary == goal
              ? 'Objectif principal'
              : 'Objectif secondaire',
          selected: primary == goal,
          onTap: () => choose(goal),
        ),
      ),
    ),
];

/// La liste et son ordre restent provisoires jusqu'au bouton Enregistrer.
class EditGoals extends StatefulWidget {
  const EditGoals({
    super.key,
    required this.profile,
    required this.onSave,
    required this.onBack,
  });
  final Profile profile;
  final ValueChanged<Profile> onSave;
  final VoidCallback onBack;
  @override
  State<EditGoals> createState() => _EditGoalsState();
}

class _EditGoalsState extends State<EditGoals> {
  late List<Goal> goals = widget.profile.goals;
  late Urgency? urgency = widget.profile.urgency;
  // La route temporaire laisse le bouton Retour Android fermer uniquement
  // le choix de catégories. Les changements d'urgence restent en mémoire.
  Future<void> _pick() async {
    if (ModalRoute.of(context)?.isCurrent != true) return;
    final choices = await Navigator.of(context).push<List<Goal>>(
      PageRouteBuilder<List<Goal>>(
        transitionDuration: Duration.zero,
        reverseTransitionDuration: Duration.zero,
        pageBuilder: (route, _, _) => GoalPicker(
          initial: goals,
          onBack: () => Navigator.pop(route),
          onNext: (choices) => Navigator.pop(route, choices),
        ),
      ),
    );
    if (mounted && choices != null) setState(() => goals = choices);
  }

  @override
  Widget build(BuildContext context) {
    final primary = goals.firstOrNull;
    return MemberPage(
      onBack: widget.onBack,
      children: [
        const Heading(
          'Mes objectifs',
          subtitle: 'Quel objectif voulez-vous privilégier maintenant ?',
        ),
        const SizedBox(height: 22),
        if (primary == null)
          const Panel(
            child: MemberRow(
              Icons.explore_outlined,
              'Exploration libre',
              subtitle: 'Toutes les catégories sont incluses.',
            ),
          ),
        ..._priorityRows(
          goals,
          primary,
          (g) => setState(() => goals = [g, ...goals.where((e) => e != g)]),
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            if (goals.length < Goal.values.length)
              TextButton.icon(
                onPressed: _pick,
                icon: const Icon(Icons.add),
                label: const Text('Ajouter un objectif'),
              ),
            TextButton(onPressed: _pick, child: const Text('Gérer la liste')),
          ],
        ),
        const SizedBox(height: 24),
        Heading(
          'Urgence de la recherche',
          small: true,
          subtitle: primary == null ? 'En exploration libre' : primary.label,
        ),
        const SizedBox(height: 14),
        for (final value in Urgency.values)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Panel(
              selected: value == urgency,
              child: MemberRow(
                value == Urgency.soon ? Icons.bolt_outlined : Icons.schedule,
                value == Urgency.soon ? 'Dès que possible' : 'Sans urgence',
                selected: value == urgency,
                onTap: () =>
                    setState(() => urgency = value == urgency ? null : value),
              ),
            ),
          ),
        const SizedBox(height: 10),
        Text(
          primary == null
              ? 'Toutes les catégories restent accessibles.'
              : 'Le fil affichera « ${primary.label} » en premier. Vos candidatures resteront inchangées.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 26),
        RoLeapPrimaryButton(
          label: 'Enregistrer les modifications',
          onPressed: () => widget.onSave(
            widget.profile.change(priorities: (goals: goals, urgency: urgency)),
          ),
        ),
        TextButton(onPressed: widget.onBack, child: const Text('Annuler')),
      ],
    );
  }
}
