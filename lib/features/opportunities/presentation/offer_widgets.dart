import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/member_widgets.dart';
import '../../profile/presentation/goals_screen.dart';
import '../domain/offer.dart';
import 'offer_controller.dart';

// Le navigateur est celui de la session. Aucun effet de transition ajouté
// aux allers-retours fréquents entre les cartes, la fiche et le formulaire.
Future<T?> offerPage<T>(BuildContext context, Widget page) => Navigator.push<T>(
  context,
  PageRouteBuilder<T>(
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    // Un message de signet ne doit jamais recouvrir le formulaire suivant.
    pageBuilder: (_, _, _) => ScaffoldMessenger(child: page),
  ),
);

String dayLabel(DateTime date) {
  const months = [
    'janv.',
    'févr.',
    'mars',
    'avr.',
    'mai',
    'juin',
    'juil.',
    'août',
    'sept.',
    'oct.',
    'nov.',
    'déc.',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String instantLabel(DateTime date) {
  final utc = date.toUtc();
  return '${dayLabel(utc)} à ${utc.hour} h ${utc.minute.toString().padLeft(2, '0')} GMT';
}

String dueLabel(DateTime? day, DateTime? instant) => instant != null
    ? instantLabel(instant)
    : day == null
    ? 'Date limite inconnue'
    : dayLabel(day);

void feedbackMessage(
  BuildContext context,
  String message, {
  VoidCallback? undo,
}) {
  ScaffoldMessenger.of(context)
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
        action: undo == null
            ? null
            : SnackBarAction(label: 'Annuler', onPressed: undo),
      ),
      snackBarAnimationStyle: AnimationStyle.noAnimation,
    );
}

class OfferHeader extends StatelessWidget {
  const OfferHeader(this.title, {super.key, this.trailing, this.back});
  final String title;
  final Widget? trailing;
  final VoidCallback? back;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton(
        tooltip: 'Retour',
        onPressed: back ?? () => Navigator.maybePop(context),
        icon: const Icon(Icons.arrow_back_rounded),
      ),
      Expanded(
        child: Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ),
      trailing ?? const SizedBox(width: 48),
    ],
  );
}

class OfferBanner extends StatelessWidget {
  const OfferBanner(
    this.kicker,
    this.title,
    this.subtitle, {
    super.key,
    this.icon,
    this.edit,
  });
  final String kicker, title, subtitle;
  final IconData? icon;
  final VoidCallback? edit;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final roomy =
        MediaQuery.sizeOf(context).width >= 355 &&
        MediaQuery.textScalerOf(context).scale(14) < 19;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: dark
              ? const [Color(0xff54499c), Color(0xff2d2865), Color(0xff211d47)]
              : const [Color(0xff655be4), Color(0xff443ac9), Color(0xff30298d)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 18, 12, 18),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    kicker.toUpperCase(),
                    style: theme.textTheme.labelMedium?.copyWith(
                      letterSpacing: 1,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Text(
                    title,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: Colors.white,
                      fontSize: 21,
                    ),
                  ),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white,
                      ),
                    ),
                  ],
                  if (edit != null)
                    TextButton.icon(
                      onPressed: edit,
                      icon: const Icon(Icons.tune_rounded, size: 18),
                      label: const Text('Modifier mon profil'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.zero,
                      ),
                    ),
                ],
              ),
            ),
            if (roomy && icon == null)
              Image.asset(
                'assets/roleap/motif_ia.png',
                width: 68,
                excludeFromSemantics: true,
              ),
            if (roomy && icon != null)
              Padding(
                padding: const EdgeInsets.all(6),
                child: CircleAvatar(
                  radius: 25,
                  backgroundColor: Colors.white.withValues(alpha: .16),
                  child: Icon(icon, color: Colors.white),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class FavoriteButton extends StatelessWidget {
  const FavoriteButton(this.model, this.offer, {super.key, this.full = false});
  final OfferController model;
  final Offer offer;
  final bool full;

  Future<void> _set(
    BuildContext context,
    bool wanted, {
    bool confirm = true,
  }) async {
    final key = offer.key;
    bool acceptLoss = false;
    if (!wanted && confirm) {
      final linked = model.linked(key);
      final last = offer.ended(model.now) && !linked;
      final approved = await memberSheet<bool>(
        context,
        last ? 'Retirer cette offre ?' : 'Retirer ce favori ?',
        Builder(
          builder: (sheet) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(offer.title, style: Theme.of(sheet).textTheme.titleMedium),
              const SizedBox(height: 12),
              Text(
                last
                    ? 'Cette offre est clôturée. Si vous retirez ce dernier lien, vous perdrez l’accès à sa fiche.'
                    : linked
                    ? 'Votre candidature et sa fiche resteront accessibles.'
                    : offer.personal
                    ? 'Votre annonce restera dans Mes ajouts.'
                    : 'Cette action ne change aucune candidature.',
              ),
              const SizedBox(height: 18),
              FilledButton(
                onPressed: () => Navigator.pop(sheet, true),
                child: Text(
                  last ? 'Retirer et perdre l’accès' : 'Retirer des favoris',
                ),
              ),
              TextButton(
                onPressed: () => Navigator.pop(sheet, false),
                child: Text(last ? 'Conserver le favori' : 'Annuler'),
              ),
            ],
          ),
        ),
      );
      if (!context.mounted || approved != true) return;
      if (!last && !linked && offer.ended(model.now)) {
        return _set(context, false);
      }
      acceptLoss = last;
    }
    final messenger = ScaffoldMessenger.of(context);
    try {
      await model.mark(key, wanted, acceptLoss: acceptLoss);
      if (!context.mounted || !messenger.mounted) return;
      feedbackMessage(
        context,
        wanted
            ? 'Ajoutée aux favoris. Aucune candidature créée.'
            : 'Favori retiré.',
        undo: wanted
            ? () {
                if (context.mounted && model.favorite(key) != null) {
                  _set(context, false, confirm: offer.ended(model.now));
                }
              }
            : null,
      );
    } on OfferFailure catch (error) {
      if (context.mounted) feedbackMessage(context, error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = model.favorite(offer.key) != null;
    final label = active ? 'Retirer des favoris' : 'Ajouter aux favoris';
    final icon = Icon(
      active ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
    );
    final tap = model.busy ? null : () => _set(context, !active);
    return full
        ? OutlinedButton.icon(onPressed: tap, icon: icon, label: Text(label))
        : IconButton(
            onPressed: tap,
            tooltip: label,
            icon: icon,
            color: Theme.of(context).colorScheme.primary,
          );
  }
}

class OfferCard extends StatelessWidget {
  const OfferCard(
    this.model,
    this.offer, {
    super.key,
    required this.open,
    this.compact = false,
    this.reason = '',
  });
  final OfferController model;
  final Offer offer;
  final VoidCallback open;
  final bool compact;
  final String reason;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = theme.colorScheme;
    final ended = offer.ended(model.now);
    final info = [
      offer.mode?.label,
      offer.duration,
      offer.payLabel ??
          switch (offer.pay) {
            Pay.paid => 'Rémunéré',
            Pay.unpaid => 'Non rémunéré',
            _ => null,
          },
      offer.experienceLabel,
    ].nonNulls;
    final due = dueLabel(offer.deadline, offer.instant);
    return Panel(
      onTap: open,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TileIcon(
                  offer.category?.icon ?? Icons.lock_outline,
                  tint: offer.category?.color(c),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        offer.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (offer.byline.isNotEmpty)
                        Text(offer.byline, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                FavoriteButton(model, offer),
              ],
            ),
            if (!compact && info.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final text in info)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: c.primary.withValues(alpha: .08),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 5,
                          ),
                          child: Text(text, style: theme.textTheme.labelMedium),
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(
              ended
                  ? 'Clôturée${offer.end == null ? '' : ' · $due'}'
                  : offer.end == null
                  ? due
                  : 'Clôture le $due',
              style: theme.textTheme.bodySmall?.copyWith(
                color: ended ? c.error : c.onSurfaceVariant,
              ),
            ),
            if (!compact && offer.published != null)
              Text(
                'Publiée le ${dayLabel(offer.published!)}',
                style: theme.textTheme.bodySmall,
              ),
            if (reason.isNotEmpty) ...[
              const Divider(height: 18),
              Row(
                children: [
                  Icon(Icons.checklist_rounded, size: 18, color: c.primary),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      reason,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: c.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class LibraryStatus extends StatelessWidget {
  const LibraryStatus(this.model, {super.key});
  final OfferController model;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 16),
    child: Column(
      children: [
        if (model.busy)
          Semantics(
            liveRegion: true,
            child: const Text('Chargement des offres…'),
          )
        else ...[
          InlineError((model.failure ?? OfferFailure.unavailable).message),
          if (!model.revoked)
            OutlinedButton(
              onPressed: model.reload,
              child: const Text('Réessayer'),
            ),
        ],
      ],
    ),
  );
}

class EmptyOffers extends StatelessWidget {
  const EmptyOffers(
    this.icon,
    this.title,
    this.subtitle,
    this.action,
    this.tap, {
    super.key,
  });
  final IconData icon;
  final String title, subtitle, action;
  final VoidCallback tap;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        children: [
          CircleAvatar(
            backgroundColor: c.primary.withValues(alpha: .1),
            radius: 42,
            child: CircleAvatar(
              radius: 31,
              backgroundColor: c.primary,
              child: Icon(icon, color: c.onPrimary, size: 30),
            ),
          ),
          const SizedBox(height: 20),
          Heading(title, small: true, subtitle: subtitle, center: true),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: tap,
            child: Text(action, textAlign: TextAlign.center),
          ),
        ],
      ),
    );
  }
}
