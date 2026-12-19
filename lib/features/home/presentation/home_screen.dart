import 'package:material_ui/material_ui.dart';

import '../../../app/theme/roleap_colors.dart';
import '../../../shared/widgets/member_widgets.dart';
import '../../../shared/widgets/roleap_primary_button.dart';
import '../../applications/presentation/application_pages.dart';
import '../../opportunities/domain/feed.dart';
import '../../opportunities/presentation/offer_controller.dart';
import '../../opportunities/presentation/offer_detail.dart';
import '../../opportunities/presentation/offer_feed.dart';
import '../../opportunities/presentation/offer_widgets.dart';
import '../../profile/domain/profile.dart';
import '../../statistics/presentation/statistics_screen.dart';

enum Destination {
  home('Accueil', Icons.home_rounded),
  offers('Opportunités', Icons.search_rounded),
  assistant('Assistant IA', Icons.auto_awesome_rounded),
  applications('Candidatures', Icons.work_outline_rounded),
  agenda('Agenda', Icons.calendar_today_outlined);

  const Destination(this.label, this.icon);
  final String label;
  final IconData icon;
}

class _Motif extends StatelessWidget {
  const _Motif(this.size);
  final double size;
  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/roleap/motif_ia.png',
    width: size,
    height: size,
    cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
    excludeFromSemantics: true,
  );
}

class FirstActionScreen extends StatelessWidget {
  const FirstActionScreen({super.key, required this.open, required this.add});
  final VoidCallback add;
  final ValueChanged<Destination> open;
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return MemberPage(
      children: [
        Center(
          child: Stack(
            alignment: Alignment.bottomRight,
            children: [
              const _Motif(145),
              Container(
                margin: const EdgeInsets.all(7),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                ),
                child: const Icon(
                  Icons.check_circle,
                  color: RoLeapColors.success,
                  size: 38,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const Heading(
          'Par où commencer ?',
          subtitle: 'Vos préférences sont enregistrées.',
          center: true,
        ),
        const SizedBox(height: 28),
        Panel(
          child: MemberRow(
            Icons.search,
            'Trouver une opportunité',
            subtitle: 'Parcourir les offres qui vous intéressent.',
            onTap: () => open(Destination.offers),
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          child: MemberRow(
            Icons.bookmark_outline,
            'Enregistrer une offre',
            tint: dark ? RoLeapColors.successDark : RoLeapColors.success,
            subtitle: 'Garder une annonce trouvée ailleurs.',
            onTap: add,
          ),
        ),
        const SizedBox(height: 12),
        Panel(
          child: MemberRow(
            Icons.work_outline,
            'Suivre une candidature',
            subtitle: 'Ajouter un dossier en cours ou envoyé.',
            onTap: () => open(Destination.applications),
          ),
        ),
        const SizedBox(height: 12),
        TextButton.icon(
          onPressed: () => _help(context),
          icon: const Icon(Icons.help_outline),
          label: const Text('Enregistrer ou suivre ?'),
        ),
        const SizedBox(height: 24),
        OutlinedButton(
          onPressed: () => open(Destination.home),
          child: const Text('Accéder à l’accueil'),
        ),
      ],
    );
  }
}

void _help(BuildContext context) {
  memberSheet<void>(
    context,
    'Enregistrer ou suivre ?',
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Prenons une offre reçue sur WhatsApp.'),
        const SizedBox(height: 16),
        const MemberRow(
          Icons.bookmark_outline,
          'Je veux la garder',
          subtitle: 'Enregistrez l’offre pour la retrouver. Aucune candidature n’est créée.',
        ),
        const Divider(),
        const MemberRow(
          Icons.work_outline,
          'Je prépare déjà mon dossier',
          subtitle: 'Choisissez le suivi pour noter vos démarches et ce qu’il reste à faire, même si vous avez déjà postulé.',
        ),
        const SizedBox(height: 20),
        RoLeapPrimaryButton(
          label: 'Revenir aux choix',
          onPressed: () => Navigator.pop(context),
        ),
      ],
    ),
  );
}

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.profile,
    required this.tab,
    required this.open,
    required this.onProfile,
    required this.hideHelp,
    required this.offers,
  });
  final Profile profile;
  final Destination tab;
  final ValueChanged<Destination> open;
  final VoidCallback onProfile, hideHelp;
  final OfferController offers;

  void _statistics(BuildContext context) {
    offerPage<void>(
      context,
      StatisticsScreen(
        offers,
        bottom: _MemberNavigation(
          tab: Destination.applications,
          open: (value) {
            Navigator.pop(context);
            open(value);
          },
        ),
      ),
    );
  }

  void _add(BuildContext context) async {
    final choice = await memberSheet<Destination>(
      context,
      'Ajouter',
      Builder(
        builder: (sheet) => Column(
          children: [
            MemberRow(
              Icons.bookmark_outline,
              'Enregistrer une offre',
              subtitle: 'Saisir une annonce privée, même sans lien.',
              onTap: () => Navigator.pop(sheet, Destination.offers),
            ),
            MemberRow(
              Icons.work_outline,
              'Suivre une candidature',
              onTap: () => Navigator.pop(sheet, Destination.applications),
            ),
          ],
        ),
      ),
    );
    if (!context.mounted || choice == null) return;
    if (choice == Destination.offers) {
      await addOffer(context, offers);
    } else {
      await addApplication(context, offers);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = profile.details[Detail.displayName];
    if (tab == Destination.applications) {
      return ApplicationList(
        offers,
        _MemberNavigation(tab: tab, open: open),
        statistics: () => _statistics(context),
      );
    }
    if (tab == Destination.offers) {
      return ListenableBuilder(
        listenable: offers,
        builder: (context, _) => OfferFeed(
          model: offers,
          profile: profile,
          edit: onProfile,
          bottom: _MemberNavigation(tab: tab, open: open),
        ),
      );
    }
    final words = name?.split(RegExp(r'\s+'));
    final c = theme.colorScheme;
    return MemberPage(
      header: Row(
        children: [
          const Flexible(child: MemberLogo(width: 108)),
          const Spacer(),
          IconButton(
            tooltip: 'Ajouter',
            onPressed: () => _add(context),
            icon: Icon(Icons.add, color: c.primary),
          ),
          IconButton(
            tooltip: 'Notifications',
            icon: const Icon(Icons.notifications_none_rounded),
            onPressed: () => memberSheet<void>(
              context,
              'Notifications',
              const Text(
                'Les rappels et les notifications seront disponibles avec l’agenda.',
              ),
            ),
          ),
          IconButton(
            tooltip: 'Mon profil',
            onPressed: onProfile,
            icon: CircleAvatar(
              radius: 19,
              backgroundColor: c.primary.withValues(alpha: .14),
              child: words == null
                  ? Icon(Icons.person_outline, color: c.primary)
                  : FittedBox(
                      child: Text(
                        words
                            .take(2)
                            .map((w) => w.characters.first)
                            .join()
                            .toUpperCase(),
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: c.primary,
                        ),
                      ),
                    ),
            ),
          ),
        ],
      ),
      bottom: _MemberNavigation(tab: tab, open: open),
      children: tab == Destination.home
          ? [
              ListenableBuilder(
                listenable: offers.applications!,
                builder: (context, _) => Heading(
                  name == null ? 'Bienvenue !' : 'Bonjour $name',
                  subtitle: offers.applications!.active.isEmpty
                      ? 'Votre recherche est prête à démarrer.'
                      : 'Retrouvez vos démarches en cours.',
                ),
              ),
              const SizedBox(height: 20),
              PriorityCard(
                offers,
                _SearchCard(
                  profile: profile,
                  onTap: () => open(Destination.offers),
                ),
              ),
              if (profile.showHelp) ...[
                const SizedBox(height: 16),
                Row(
                  children: [
                    const Expanded(
                      child: Heading('Pour bien démarrer', small: true),
                    ),
                    TextButton(
                      onPressed: hideHelp,
                      child: const Text('Masquer'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Panel(
                  child: Column(
                    children: [
                      MemberRow(
                        Icons.bookmark_outline,
                        'Enregistrer une offre',
                        tint: theme.brightness == Brightness.dark
                            ? RoLeapColors.successDark
                            : RoLeapColors.success,
                        subtitle: 'Gardez une annonce sous la main.',
                        onTap: () => addOffer(context, offers),
                      ),
                      const Divider(height: 1, indent: 16, endIndent: 16),
                      MemberRow(
                        Icons.work_outline,
                        'Suivre une candidature',
                        subtitle: 'Ajoutez un dossier déjà commencé.',
                        onTap: () => open(Destination.applications),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 22),
              ListenableBuilder(
                listenable: offers,
                builder: (context, _) {
                  final feed = Feed(profile: profile);
                  final matches =
                      offers.catalog
                          .where((o) => feed.match(o) == Match.yes)
                          .toList()
                        ..sort((a, b) => feed.compare(a, b, Order.relevance));
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Heading('Opportunités', small: true),
                          ),
                          TextButton(
                            onPressed: () => open(Destination.offers),
                            child: const Text('Tout voir'),
                          ),
                        ],
                      ),
                      if (matches.isNotEmpty)
                        OfferCard(
                          offers,
                          matches.first,
                          compact: true,
                          open: () => offerPage<void>(
                            context,
                            OfferDetail(offers, matches.first.key),
                          ),
                        ),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          TextButton.icon(
                            onPressed: () => offerPage<void>(
                              context,
                              OfferLibrary(offers, personal: true),
                            ),
                            icon: const Icon(Icons.lock_outline),
                            label: const Text('Mes ajouts'),
                          ),
                          TextButton.icon(
                            onPressed: () => offerPage<void>(
                              context,
                              OfferLibrary(
                                offers,
                                explore: () => open(Destination.offers),
                              ),
                            ),
                            icon: const Icon(Icons.bookmark_outline),
                            label: const Text('Mes favoris'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                    ],
                  );
                },
              ),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  const Heading('Mes candidatures', small: true),
                  TextButton(
                    onPressed: () => _statistics(context),
                    child: const Text('Statistiques'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              ApplicationSummary(offers, () => open(Destination.applications)),
            ]
          : [
              Heading(tab.label),
              const SizedBox(height: 18),
              Panel(
                child: MemberRow(tab.icon, switch (tab) {
                  Destination.offers || Destination.applications => '',
                  Destination.assistant =>
                    'L’assistant n’est pas encore disponible.',
                  Destination.agenda =>
                    'L’agenda et les rappels seront disponibles prochainement.',
                  Destination.home => '',
                }),
              ),
              const SizedBox(height: 24),
              OutlinedButton(
                onPressed: () => open(Destination.home),
                child: const Text('Retour à l’accueil'),
              ),
            ],
    );
  }
}

/// La carte de recherche occupe la place de la priorité du jour tant
/// qu'aucune démarche réelle ne peut alimenter l'accueil.
class _SearchCard extends StatelessWidget {
  const _SearchCard({required this.profile, required this.onTap});
  final Profile profile;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: const Color(0x508f88ff)),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: dark
              ? const [Color(0xff484198), Color(0xff211e54), Color(0xff191736)]
              : const [Color(0xff7069ed), Color(0xff443ac9), RoLeapColors.deep],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x264f46e5),
            blurRadius: 20,
            offset: Offset(0, 7),
          ),
        ],
      ),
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
                      'VOTRE RECHERCHE',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: Colors.white,
                        fontSize: 11.5,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      profile.goalSummary,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontSize: 23,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.place_outlined,
                          color: Colors.white,
                          size: 17,
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            profile.area +
                                (profile.includeRemote
                                    ? ' et télétravail'
                                    : ''),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (MediaQuery.sizeOf(context).width >= 365 &&
                  MediaQuery.textScalerOf(context).scale(14) < 19)
                const _Motif(94),
            ],
          ),
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: onTap,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: RoLeapColors.deep,
              iconColor: RoLeapColors.deep,
              minimumSize: const Size(48, 50),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            ),
            iconAlignment: IconAlignment.end,
            icon: const Icon(Icons.arrow_forward_rounded),
            label: const Text(
              'Découvrir les offres',
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}

class _MemberNavigation extends StatelessWidget {
  const _MemberNavigation({required this.tab, required this.open});
  final Destination tab;
  final ValueChanged<Destination> open;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    // En texte agrandi, afficher le libellé actif et conserver les noms
    // complets des autres destinations pour TalkBack et l'appui prolongé.
    final compact =
        MediaQuery.textScalerOf(context).scale(11) > 12 ||
        MediaQuery.sizeOf(context).width < 370;
    return Material(
      color: c.surfaceContainerLow,
      shape: Border(top: BorderSide(color: c.outlineVariant)),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                for (final item in Destination.values)
                  Expanded(
                    child: Semantics(
                      key: ValueKey(item),
                      button: true,
                      selected: item == tab,
                      label: item.label,
                      child: Tooltip(
                        message: item.label,
                        excludeFromSemantics: true,
                        child: InkWell(
                          onTap: () => open(item),
                          child: ExcludeSemantics(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 8,
                                horizontal: 2,
                              ),
                              child: Column(
                                children: [
                                  SizedBox(
                                    height: 40,
                                    child: Center(
                                      child: item == Destination.assistant
                                          ? Container(
                                              width: 40,
                                              height: 40,
                                              decoration: const BoxDecoration(
                                                shape: BoxShape.circle,
                                                gradient: LinearGradient(
                                                  begin: Alignment.topCenter,
                                                  end: Alignment.bottomCenter,
                                                  colors: [
                                                    Color(0xff998cff),
                                                    RoLeapColors.indigo,
                                                    RoLeapColors.deep,
                                                  ],
                                                ),
                                              ),
                                              child: Icon(
                                                item.icon,
                                                color: Colors.white,
                                                size: 23,
                                              ),
                                            )
                                          : Icon(
                                              item.icon,
                                              color: item == tab
                                                  ? c.primary
                                                  : c.onSurfaceVariant,
                                              size: 25,
                                            ),
                                    ),
                                  ),
                                  if (!compact)
                                    Text(
                                      item.label,
                                      textAlign: TextAlign.center,
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(
                                            fontSize: 10.6,
                                            letterSpacing: -.3,
                                            color: item == tab
                                                ? c.primary
                                                : c.onSurfaceVariant,
                                            fontWeight: item == tab
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                    ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (compact)
              Text(
                tab.label,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(color: c.primary),
              ),
          ],
        ),
      ),
    );
  }
}
