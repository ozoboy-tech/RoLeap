import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/member_widgets.dart';
import '../../../shared/widgets/roleap_primary_button.dart';
import '../../auth/domain/auth_service.dart';
import '../domain/profile.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({
    super.key,
    required this.profile,
    required this.account,
    required this.onBack,
    required this.onLogout,
    required this.onGoals,
    required this.onZone,
    required this.onDetails,
    required this.onHelp,
  });
  final Account account;
  final Profile profile;
  final VoidCallback onBack, onLogout, onGoals, onZone, onHelp;
  final ValueChanged<Detail> onDetails;

  @override
  Widget build(BuildContext context) {
    final info = profile.details;
    final providers = account.providers
        .map(
          (p) => switch (p) {
            'google' => 'Google',
            'email' => 'E-mail',
            'apple' => 'Apple',
            _ => '',
          },
        )
        .where((p) => p.isNotEmpty)
        .join(' · ');
    return MemberPage(
      onBack: onBack,
      children: [
        const Heading('Mon profil'),
        const SizedBox(height: 20),
        Panel(
          child: MemberRow(
            Icons.person_outline_rounded,
            info[Detail.displayName] ?? account.email,
            subtitle: [
              if (info.containsKey(Detail.displayName))
                account.email
              else
                'Ajouter mon nom',
              if (providers.isNotEmpty) providers,
              if (info.containsKey(Detail.occupation)) info[Detail.occupation]!,
            ].join('\n'),
            onTap: () => onDetails(Detail.displayName),
          ),
        ),
        const SizedBox(height: 24),
        const Heading('Ma recherche', small: true),
        const SizedBox(height: 12),
        Panel(
          child: Column(
            children: [
              MemberRow(
                Icons.track_changes_rounded,
                'Mes objectifs',
                subtitle: [
                  if (profile.exploring)
                    'Exploration libre'
                  else
                    '${profile.goals.first.label} en priorité',
                  ...profile.goals.skip(1).map((g) => g.label),
                  if (profile.urgency != null)
                    profile.urgency == Urgency.soon
                        ? 'Dès que possible'
                        : 'Sans urgence',
                ].join(' · '),
                onTap: onGoals,
              ),
              const Divider(height: 1, indent: 16, endIndent: 16),
              MemberRow(
                Icons.place_outlined,
                'Zone et mobilité',
                subtitle:
                    profile.area +
                    (profile.includeRemote ? ' · Télétravail inclus' : ''),
                onTap: onZone,
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        const Heading(
          'Mon parcours',
          small: true,
          subtitle: 'Facultatif. Ajoutez ces informations à votre rythme.',
        ),
        const SizedBox(height: 12),
        Panel(
          child: Column(
            children: [
              for (final field in [
                Detail.experience,
                Detail.education,
                Detail.skills,
              ]) ...[
                if (field != Detail.experience)
                  const Divider(height: 1, indent: 16, endIndent: 16),
                MemberRow(
                  switch (field) {
                    Detail.experience => Icons.work_outline_rounded,
                    Detail.education => Icons.school_outlined,
                    _ => Icons.workspace_premium_outlined,
                  },
                  field.label,
                  subtitle: info[field],
                  onTap: () => onDetails(field),
                  trailing: info[field] == null
                      ? Icons.add
                      : Icons.edit_outlined,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        Panel(
          child: SwitchListTile(
            title: Text(
              'Aide au démarrage',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            value: profile.showHelp,
            onChanged: (_) => onHelp(),
          ),
        ),
        const SizedBox(height: 20),
        OutlinedButton.icon(
          onPressed: onLogout,
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Se déconnecter'),
        ),
      ],
    );
  }
}

/// Un champ vidé volontairement disparaît du profil. Le compte de connexion
/// reste géré par Accès et n'est jamais modifié depuis ce formulaire.
class DetailsScreen extends StatefulWidget {
  const DetailsScreen({
    super.key,
    required this.profile,
    required this.field,
    required this.onBack,
    required this.onSave,
  });
  final Profile profile;
  final Detail field;
  final VoidCallback onBack;
  final ValueChanged<Profile> onSave;
  @override
  State<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends State<DetailsScreen> {
  late final draft = {...widget.profile.details};
  Detail? tooLong;
  @override
  Widget build(BuildContext context) {
    final identity = widget.field == Detail.displayName;
    final fields = identity
        ? [Detail.displayName, Detail.residence, Detail.occupation, Detail.bio]
        : [widget.field];
    return MemberPage(
      onBack: widget.onBack,
      children: [
        Heading(
          identity ? 'Informations personnelles' : widget.field.label,
          subtitle: switch (widget.field) {
            Detail.experience => 'Précisez les missions, les périodes et ce que vous avez réalisé.',
            Detail.education =>
              'Indiquez vos formations, établissements et diplômes.',
            Detail.skills =>
              'Indiquez les compétences que vous souhaitez mettre en avant.',
            _ => 'Ces informations sont facultatives. Votre lieu de résidence peut différer de votre zone de recherche.',
          },
        ),
        const SizedBox(height: 24),
        for (final field in fields) ...[
          TextFormField(
            key: ValueKey(field),
            initialValue: draft[field],
            maxLength: field.limit,
            minLines: field.limit > 120 ? (identity ? 3 : 6) : 1,
            maxLines: field.limit > 120 ? null : 1,
            textCapitalization: field.limit > 120
                ? TextCapitalization.sentences
                : TextCapitalization.words,
            decoration: InputDecoration(
              labelText: field.label,
              alignLabelWithHint: true,
              errorText: tooLong == field ? 'Raccourcissez ce texte.' : null,
            ),
            onChanged: (value) {
              if (tooLong == field) setState(() => tooLong = null);
              if (value.trim().isEmpty) {
                draft.remove(field);
              } else {
                draft[field] = value.trim();
              }
            },
          ),
          const SizedBox(height: 14),
        ],
        RoLeapPrimaryButton(
          label: 'Enregistrer les modifications',
          onPressed: () {
            FocusScope.of(context).unfocus();
            // Un seul caractère visible peut contenir plusieurs points de
            // code Unicode, comptés séparément par PostgreSQL.
            for (final field in fields) {
              if ((draft[field]?.runes.length ?? 0) > field.limit) {
                setState(() => tooLong = field);
                return;
              }
            }
            widget.onSave(widget.profile.change(details: draft));
          },
        ),
        TextButton(onPressed: widget.onBack, child: const Text('Annuler')),
      ],
    );
  }
}
