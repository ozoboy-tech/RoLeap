import 'package:material_ui/material_ui.dart';

import '../../features/applications/domain/application.dart';
import '../../features/applications/presentation/application_controller.dart';
import '../../features/auth/presentation/auth_controller.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/opportunities/domain/offer.dart';
import '../../features/opportunities/presentation/offer_controller.dart';
import '../../features/opportunities/presentation/offer_detail.dart';
import '../../features/profile/domain/profile.dart';
import '../../features/profile/presentation/goals_screen.dart';
import '../../features/profile/presentation/mobility_screen.dart';
import '../../features/profile/presentation/profile_controller.dart';
import '../../features/profile/presentation/profile_screen.dart';
import '../../shared/widgets/member_widgets.dart';

enum _Page {
  loading,
  goals,
  zone,
  firstAction,
  home,
  profile,
  priorities,
  details,
}

/// Cette racine n'existe qu'après une connexion vérifiée. La révision d'Accès
/// détruit aussi les panneaux, les brouillons et les réponses encore en vol.
class ProfileGate extends StatefulWidget {
  const ProfileGate({
    super.key,
    required this.access,
    required this.repository,
    this.offers,
    this.applications,
  });
  final AuthController access;
  final ProfileRepository repository;
  final ApplicationRepository? applications;
  final OfferRepository? offers;
  @override
  State<ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<ProfileGate> {
  late final account = widget.access.account!;
  late final model = ProfileController(widget.repository, account.id);
  late final applications = ApplicationController(
    widget.applications,
    account.id,
  );
  late final offers = OfferController(
    widget.offers,
    account.id,
    applications: applications,
  );
  void _loadMemberData() {
    offers.reload();
    applications.reload();
  }

  _Page page = _Page.loading;
  Destination tab = Destination.home;
  Detail field = Detail.displayName;
  List<Goal> selection = const [];
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    offers.dispose();
    applications.dispose();
    model.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final ok = await model.load();
    if (!mounted) return;
    if (ok && model.confirmed != null) _loadMemberData();
    setState(() {
      failed = !ok;
      if (ok) {
        selection = const [];
        tab = Destination.home;
        page = model.confirmed == null ? _Page.goals : _Page.home;
      }
    });
  }

  void _go(_Page next) {
    if (model.busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      failed = false;
      page = next;
    });
  }

  Future<void> _save(Profile value) async {
    if (model.busy) return;
    final initial = model.confirmed == null;
    final ok = await model.save(value);
    if (!mounted) return;
    if (!ok) {
      setState(() => failed = true);
      return;
    }
    if (initial) _loadMemberData();
    _go(
      initial
          ? _Page.firstAction
          : page == _Page.home
          ? _Page.home
          : _Page.profile,
    );
  }

  void _back() {
    if (model.busy) return;
    if (failed && page != _Page.loading) {
      setState(() => failed = false);
      return;
    }
    switch (page) {
      case _Page.zone:
        _go(model.confirmed == null ? _Page.goals : _Page.profile);
      case _Page.priorities:
      case _Page.details:
        _go(_Page.profile);
      case _Page.profile:
        _go(_Page.home);
      case _Page.firstAction:
      case _Page.home:
        _open(Destination.home);
      case _Page.loading:
      case _Page.goals:
        break;
    }
  }

  void _open(Destination value) {
    tab = value;
    _go(_Page.home);
  }

  Widget _content() {
    final profile = model.confirmed;
    return switch (page) {
      _Page.loading => MemberPage(
        children: [
          const Heading('Votre profil', center: true),
          const SizedBox(height: 16),
          Text(account.email, textAlign: TextAlign.center),
          if (failed) ...[
            InlineError(_message),
            FilledButton(onPressed: _load, child: const Text('Réessayer')),
          ],
          TextButton(
            onPressed: widget.access.logout,
            child: const Text('Se déconnecter'),
          ),
        ],
      ),
      _Page.goals => GoalPicker(
        initial: selection,
        email: account.email,
        onLogout: widget.access.logout,
        onNext: (choices) {
          selection = choices;
          _go(_Page.zone);
        },
      ),
      _Page.zone => MobilityScreen(
        goals: profile?.goals ?? selection,
        profile: profile,
        onBack: _back,
        onSave: _save,
      ),
      _Page.firstAction => FirstActionScreen(
        open: _open,
        add: () => addOffer(context, offers),
      ),
      _Page.home => HomeScreen(
        offers: offers,
        profile: profile!,
        tab: tab,
        open: _open,
        onProfile: () => _go(_Page.profile),
        hideHelp: () => _save(profile.change(showHelp: false)),
      ),
      _Page.profile => ProfileScreen(
        profile: profile!,
        account: account,
        onBack: _back,
        onLogout: widget.access.logout,
        onGoals: () => _go(_Page.priorities),
        onZone: () => _go(_Page.zone),
        onHelp: () => _save(profile.change(showHelp: !profile.showHelp)),
        onDetails: (item) {
          field = item;
          _go(_Page.details);
        },
      ),
      _Page.priorities => EditGoals(
        profile: profile!,
        onSave: _save,
        onBack: _back,
      ),
      _Page.details => DetailsScreen(
        profile: profile!,
        field: field,
        onSave: _save,
        onBack: _back,
      ),
    };
  }

  String get _message => switch (model.failure) {
    ProfileFailure.conflict => 'Le profil a changé depuis votre dernière lecture. Rechargez-le pour voir la version enregistrée.',
    ProfileFailure.invalid =>
      'Vérifiez les informations saisies. Les choix ne sont pas enregistrés.',
    ProfileFailure.session =>
      'Session indisponible. Déconnectez-vous puis reconnectez-vous.',
    ProfileFailure.setup => 'Le service de profil n’est pas encore configuré.',
    _ =>
      page == _Page.loading ? 'Profil inaccessible. Vérifiez votre connexion.' : 'Enregistrement non confirmé. Vérifiez votre connexion et réessayez.',
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: model,
    builder: (context, _) {
      final blocked = model.busy || (failed && page != _Page.loading);
      final root =
          page == _Page.goals ||
          page == _Page.loading ||
          (page == _Page.home && tab == Destination.home);
      return PopScope(
        canPop: root && !blocked,
        onPopInvokedWithResult: (popped, _) {
          if (!popped) _back();
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            ExcludeSemantics(
              excluding: blocked,
              child: AbsorbPointer(
                absorbing: blocked,
                child: KeyedSubtree(
                  key: ValueKey((page, tab)),
                  child: _content(),
                ),
              ),
            ),
            if (blocked) ...[
              const ModalBarrier(dismissible: false, color: Color(0x620a0b21)),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Material(
                      color: Theme.of(context).colorScheme.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(20),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Semantics(
                              liveRegion: true,
                              child: Text(
                                model.busy
                                    ? (page == _Page.loading
                                          ? 'Chargement du profil…'
                                          : 'Enregistrement…')
                                    : _message,
                                textAlign: TextAlign.center,
                              ),
                            ),
                            if (!model.busy) ...[
                              const SizedBox(height: 14),
                              if (model.failure == ProfileFailure.conflict)
                                FilledButton(
                                  onPressed: _load,
                                  child: const Text('Recharger le profil'),
                                ),
                              if (model.failure == ProfileFailure.session)
                                FilledButton(
                                  onPressed: widget.access.logout,
                                  child: const Text('Se déconnecter'),
                                ),
                              TextButton(
                                onPressed: _back,
                                child: const Text('Revenir à mes choix'),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      );
    },
  );
}
