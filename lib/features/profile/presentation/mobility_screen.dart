import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/member_widgets.dart';
import '../../../shared/widgets/roleap_primary_button.dart';
import '../domain/profile.dart';
import 'goals_screen.dart';

class MobilityScreen extends StatefulWidget {
  const MobilityScreen({
    super.key,
    required this.goals,
    this.profile,
    required this.onBack,
    required this.onSave,
  });
  final List<Goal> goals;
  final Profile? profile;
  final VoidCallback onBack;
  final ValueChanged<Profile> onSave;
  @override
  State<MobilityScreen> createState() => _MobilityScreenState();
}

class _MobilityScreenState extends State<MobilityScreen> {
  final input = TextEditingController();
  late Mobility? mode = widget.profile?.mobility;
  late bool remote = widget.profile?.includeRemote ?? false;
  late final places = <String>[...?widget.profile?.places];
  String? error;

  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  // La virgule peut séparer la ville du pays dans un même lieu.
  // L'utilisateur valide chaque destination avec + ou la touche Entrée.
  bool _add() {
    final place = input.text.trim();
    String? message;
    if (place.isEmpty) {
      message = 'Indiquez une ville ou un pays.';
    } else if (place.runes.length > 100) {
      message = 'Ce lieu est trop long. Raccourcissez son nom.';
    } else if (places.length >= 20) {
      message = 'Vous pouvez ajouter jusqu’à 20 destinations.';
    } else if (places.any((p) => p.toLowerCase() == place.toLowerCase())) {
      message = 'Cette destination est déjà dans la liste.';
    }
    setState(() {
      error = message;
      if (message == null) {
        places.add(place);
        input.clear();
      }
    });
    return message == null;
  }

  void _save() {
    final choice = mode;
    if (choice == null) {
      setState(
        () => error = 'Choisissez un lieu ou une préférence de mobilité.',
      );
      return;
    }
    final specific = choice == Mobility.places;
    if (specific &&
        (input.text.trim().isNotEmpty || places.isEmpty) &&
        !_add()) {
      return;
    }
    FocusScope.of(context).unfocus();
    // Changer de mode ne supprime pas la saisie tant qu'on n'a pas validé.
    // Seuls les choix encore visibles sont envoyés au serveur.
    final locations = specific ? places : <String>[];
    final includeRemote = choice != Mobility.remote && remote;
    widget.onSave(
      widget.profile?.change(
            mobility: choice,
            places: locations,
            includeRemote: includeRemote,
          ) ??
          Profile(
            goals: widget.goals,
            mobility: choice,
            places: locations,
            includeRemote: includeRemote,
          ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.profile != null;
    final theme = Theme.of(context);
    return MemberPage(
      onBack: widget.onBack,
      children: [
        if (!editing) const SetupProgress(2),
        Heading(
          editing ? 'Zone et mobilité' : 'Où cherchez-vous ?',
          subtitle: widget.goals.isEmpty
              ? null
              : 'Indiquez un lieu ou une préférence de mobilité.',
        ),
        const SizedBox(height: 18),
        if (widget.goals.isEmpty) ...[
          const Panel(
            child: MemberRow(
              Icons.explore_outlined,
              'Exploration libre',
              subtitle: 'Toutes les catégories sont incluses.',
            ),
          ),
          const SizedBox(height: 14),
        ],
        for (final choice in Mobility.values) ...[
          Panel(
            selected: mode == choice,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                MemberRow(
                  switch (choice) {
                    Mobility.places => Icons.place_outlined,
                    Mobility.anywhere => Icons.public,
                    Mobility.remote => Icons.laptop_mac_outlined,
                  },
                  switch (choice) {
                    Mobility.places => 'Villes ou pays de mon choix',
                    Mobility.anywhere => 'Toutes les destinations',
                    Mobility.remote => 'À distance uniquement',
                  },
                  subtitle: switch (choice) {
                    Mobility.places => 'Une ou plusieurs destinations',
                    Mobility.anywhere => 'Je peux changer de ville ou de pays.',
                    Mobility.remote => 'Je veux travailler de chez moi.',
                  },
                  selected: choice == mode,
                  onTap: () => setState(() {
                    mode = choice;
                    error = null;
                  }),
                ),
                if (mode == Mobility.places && choice == mode)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Wrap(
                          spacing: 6,
                          children: [
                            for (final place in places)
                              InputChip(
                                label: Text(
                                  place,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                deleteButtonTooltipMessage: 'Retirer $place',
                                onDeleted: () =>
                                    setState(() => places.remove(place)),
                              ),
                          ],
                        ),
                        TextField(
                          controller: input,
                          maxLength: 100,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.done,
                          onSubmitted: (_) => _add(),
                          onChanged: (_) {
                            if (error != null) setState(() => error = null);
                          },
                          decoration: InputDecoration(
                            labelText: 'Ville ou pays',
                            counterText: '',
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: IconButton(
                              tooltip: 'Ajouter ce lieu',
                              icon: const Icon(Icons.add),
                              onPressed: _add,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
        ],
        if (mode != Mobility.remote)
          Panel(
            child: SwitchListTile(
              title: Text(
                'Inclure aussi le télétravail',
                style: theme.textTheme.labelLarge,
              ),
              value: remote,
              onChanged: (v) => setState(() => remote = v),
            ),
          ),
        const SizedBox(height: 16),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              Icons.info_outline,
              size: 18,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'Certaines offres à distance exigent de résider dans un pays précis.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ],
        ),
        if (error != null) InlineError(error!),
        const SizedBox(height: 26),
        RoLeapPrimaryButton(label: 'Enregistrer mes choix', onPressed: _save),
        if (editing)
          TextButton(onPressed: widget.onBack, child: const Text('Annuler'))
        else
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Text(
              'Ces préférences pourront être modifiées à tout moment.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ),
      ],
    );
  }
}
