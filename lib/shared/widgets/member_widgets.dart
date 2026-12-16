import 'package:material_ui/material_ui.dart';

import 'roleap_background.dart';

/// La page défile d'un seul tenant, clavier ouvert ou texte agrandi.
/// Les commandes restent dans la zone sûre sur les deux plateformes.
class MemberPage extends StatelessWidget {
  const MemberPage({
    super.key,
    required this.children,
    this.onBack,
    this.onLogout,
    this.header,
    this.bottom,
  });
  final List<Widget> children;
  final VoidCallback? onBack;
  final VoidCallback? onLogout;
  final Widget? header;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) => Scaffold(
    bottomNavigationBar: bottom,
    body: RoLeapBackground(
      lightOpacity: .3,
      darkOpacity: .26,
      child: SafeArea(
        bottom: bottom == null,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header ??
                      Row(
                        children: [
                          SizedBox(
                            width: 48,
                            child: onBack == null
                                ? null
                                : IconButton(
                                    tooltip: 'Retour',
                                    onPressed: onBack,
                                    icon: const Icon(Icons.arrow_back_rounded),
                                  ),
                          ),
                          const Expanded(child: Center(child: MemberLogo())),
                          SizedBox(
                            width: 48,
                            child: onLogout == null
                                ? null
                                : IconButton(
                                    tooltip: 'Se déconnecter',
                                    onPressed: onLogout,
                                    icon: const Icon(Icons.logout_rounded),
                                  ),
                          ),
                        ],
                      ),
                  const SizedBox(height: 18),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class MemberLogo extends StatelessWidget {
  const MemberLogo({super.key, this.width = 132});
  final double width;
  @override
  Widget build(BuildContext context) => Image.asset(
    Theme.of(context).brightness == Brightness.dark
        ? 'assets/roleap/horizontal_sombre.png'
        : 'assets/roleap/horizontal_clair.png',
    width: width,
    fit: BoxFit.contain,
    semanticLabel: 'RoLeap',
  );
}

class Heading extends StatelessWidget {
  const Heading(
    this.text, {
    super.key,
    this.subtitle,
    this.small = false,
    this.center = false,
  });
  final String text;
  final String? subtitle;
  final bool small;
  final bool center;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final align = center ? TextAlign.center : TextAlign.start;
    return Column(
      crossAxisAlignment: center
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            text,
            textAlign: align,
            style: small
                ? theme.textTheme.titleLarge?.copyWith(fontSize: 21)
                : theme.textTheme.headlineLarge?.copyWith(fontSize: 29),
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle!,
            textAlign: align,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontSize: 15,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class Panel extends StatelessWidget {
  const Panel({
    super.key,
    required this.child,
    this.selected = false,
    this.onTap,
  });
  final Widget child;
  final bool selected;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Material(
      color: selected
          ? Color.alphaBlend(
              c.primary.withValues(alpha: .13),
              c.surfaceContainerLow,
            )
          : c.surfaceContainerLow.withValues(alpha: .88),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(
          color: selected ? c.primary : c.outlineVariant.withValues(alpha: .65),
          width: selected ? 1.6 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? child : InkWell(onTap: onTap, child: child),
    );
  }
}

class TileIcon extends StatelessWidget {
  const TileIcon(this.icon, {super.key, this.selected = false, this.tint});
  final IconData icon;
  final bool selected;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = tint ?? colors.primary;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(13),
        color: selected ? colors.primary : color.withValues(alpha: .12),
      ),
      child: Icon(icon, size: 22, color: selected ? colors.onPrimary : color),
    );
  }
}

/// Toute la ligne forme une cible tactile, avec un état explicite à la lecture.
class MemberRow extends StatelessWidget {
  const MemberRow(
    this.icon,
    this.title, {
    super.key,
    this.subtitle,
    this.onTap,
    this.tint,
    this.trailing = Icons.chevron_right_rounded,
    this.selected,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Color? tint;
  final IconData? trailing;
  final bool? selected;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      checked: selected,
      inMutuallyExclusiveGroup: selected != null,
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          child: Row(
            children: [
              TileIcon(icon, selected: selected == true, tint: tint),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.labelLarge?.copyWith(fontSize: 15),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 4),
                      Text(subtitle!, style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
              if (onTap != null && trailing != null) ...[
                const SizedBox(width: 6),
                Icon(
                  selected == null
                      ? trailing
                      : selected!
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  color: theme.colorScheme.primary,
                  size: 21,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Le panneau sert aux décisions courtes. La fermeture ne valide aucun choix.
Future<T?> memberSheet<T>(BuildContext context, String title, Widget content) =>
    showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Theme.of(context).colorScheme.surface,
      sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(
              duration: Duration(milliseconds: 220),
              reverseDuration: Duration(milliseconds: 160),
            ),
      builder: (sheet) => SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          10,
          20,
          24 +
              MediaQuery.viewInsetsOf(sheet).bottom +
              MediaQuery.paddingOf(sheet).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                height: 4,
                width: 46,
                decoration: BoxDecoration(
                  color: Theme.of(sheet).colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: Heading(title, small: true)),
                IconButton(
                  tooltip: 'Fermer',
                  onPressed: () => Navigator.pop(sheet),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            const SizedBox(height: 8),
            content,
          ],
        ),
      ),
    );

class InlineError extends StatelessWidget {
  const InlineError(this.message, {super.key});
  final String message;
  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Text(
        message,
        style: TextStyle(color: Theme.of(context).colorScheme.error),
      ),
    ),
  );
}
