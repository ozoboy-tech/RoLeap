import 'dart:async';

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/roleap_background.dart';
import '../../../shared/widgets/roleap_primary_button.dart';

import '../domain/auth_service.dart';
import 'auth_controller.dart';
import 'widgets/auth_artwork.dart';
import 'widgets/auth_components.dart';
import 'widgets/auth_feedback.dart';

// Rendre les états de confirmation disponibles
// au gestionnaire central de navigation.
export 'widgets/auth_feedback.dart' show AuthNotice;

/// Les différentes étapes du parcours Accès.
enum AuthMode {
  signUp,
  signIn,
  recovery,
  inbox,
  confirmEmail,
  unconfirmed,
  newPassword,
}

/// Écran partagé du module Accès.
///
/// Les vues de confirmation utilisent le formulaire de connexion
/// accompagné d'un bandeau adapté à la situation.
class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.mode,
    required this.onNavigate,
    this.initialEmail = '',
    this.notice,
  });

  final AuthMode mode;

  final String initialEmail;

  final AuthNotice? notice;

  // Les mots de passe ne font jamais partie des paramètres
  // transmis au gestionnaire de navigation.
  final void Function(AuthMode destination, String email, AuthNotice? notice)
  onNavigate;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with WidgetsBindingObserver {
  // ==========================================================
  // 1. CONTRÔLEURS ET ÉTAT LOCAL
  // ==========================================================

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _email;

  final _password = TextEditingController();
  final _confirmation = TextEditingController();

  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();
  final _confirmationFocus = FocusNode();

  bool _passwordVisible = false;
  bool _confirmationVisible = false;

  bool get _signUp => widget.mode == AuthMode.signUp;

  bool get _signIn => widget.mode == AuthMode.signIn;

  bool get _recovery => widget.mode == AuthMode.recovery;

  bool get _registration =>
      widget.mode == AuthMode.confirmEmail ||
      widget.mode == AuthMode.unconfirmed;
  bool get _inbox => widget.mode == AuthMode.inbox || _registration;

  Timer? _clock;
  int _remaining = 0;

  // Le serveur applique également sa propre limite, même après redémarrage.
  void _startCooldown() {
    _clock?.cancel();
    _remaining = 60;
    _clock = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _remaining <= 1) timer.cancel();
      if (mounted) setState(() => _remaining--);
    });
  }

  bool get _newPassword => widget.mode == AuthMode.newPassword;

  bool get _account => _signIn || _signUp;

  @override
  void initState() {
    super.initState();

    _email = TextEditingController(text: widget.initialEmail);

    if (_inbox && widget.mode != AuthMode.unconfirmed) _startCooldown();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Remasquer les deux champs lorsque l'application
    // perd son état actif.
    if (state != AppLifecycleState.resumed && mounted) {
      _hidePasswords();
    }
  }

  void _hidePasswords() {
    if (!_passwordVisible && !_confirmationVisible) {
      return;
    }

    setState(() {
      _passwordVisible = false;
      _confirmationVisible = false;
    });
  }

  @override
  void dispose() {
    _clock?.cancel();
    WidgetsBinding.instance.removeObserver(this);

    _email.dispose();
    _password.dispose();
    _confirmation.dispose();

    _emailFocus.dispose();
    _passwordFocus.dispose();
    _confirmationFocus.dispose();

    super.dispose();
  }

  // ==========================================================
  // 2. VALIDATION DES CHAMPS
  // ==========================================================

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Saisissez votre adresse e-mail.';
    }

    final pattern = RegExp(r'^[^@\s]+@[^@\s.]+(?:\.[^@\s.]+)+$');

    if (email.length > 254 || !pattern.hasMatch(email)) {
      return 'Vérifiez le format de votre adresse e-mail.';
    }

    return null;
  }

  String? _validatePassword(String? value) {
    if (value == null || value.isEmpty) {
      if (_newPassword) {
        return 'Saisissez votre nouveau mot de passe.';
      }

      return _signUp
          ? 'Choisissez un mot de passe.'
          : 'Saisissez votre mot de passe.';
    }

    // Ne pas bloquer les anciens mots de passe pendant la connexion.
    if (!_signIn && value.runes.length < 8) {
      return 'Utilisez au moins 8 caractères.';
    }
    return null;
  }

  String? _validateConfirmation(String? value) {
    if (value == null || value.isEmpty) {
      return 'Confirmez votre nouveau mot de passe.';
    }

    // Comparer exactement les deux saisies.
    // Aucune transformation et aucune suppression d'espace.
    if (value != _password.text) {
      return 'Les mots de passe ne correspondent pas.';
    }

    return null;
  }

  // ==========================================================
  // 3. MESSAGES TEMPORAIRES
  // ==========================================================

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);

    messenger.removeCurrentSnackBar();

    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
        behavior: SnackBarBehavior.floating,
      ),

      snackBarAnimationStyle: AnimationStyle.noAnimation,
    );
  }

  // ==========================================================
  // 4. NAVIGATION ET CONFIDENTIALITÉ
  // ==========================================================

  void _clearPasswords() {
    _password.clear();
    _confirmation.clear();

    _hidePasswords();
  }

  void _navigate(AuthMode destination, [AuthNotice? notice]) {
    FocusScope.of(context).unfocus();

    ScaffoldMessenger.of(context).removeCurrentSnackBar();

    // Les données de saisie sensibles restent limitées
    // à l'écran dans lequel elles ont été saisies.
    _clearPasswords();

    widget.onNavigate(destination, _email.text.trim(), notice);
  }

  void _goBack() {
    FocusScope.of(context).unfocus();

    ScaffoldMessenger.of(context).removeCurrentSnackBar();

    _clearPasswords();

    if (_newPassword) {
      unawaited(AuthScope.of(context).logout());
    } else {
      Navigator.of(context).maybePop();
    }
  }

  // ==========================================================
  // 5. VALIDATION DE L'ÉTAPE COURANTE
  // ==========================================================

  Future<void> _submit() async {
    final controller = AuthScope.of(context);
    if (controller.busy || controller.provider != null) return;
    final valid = _formKey.currentState?.validate() ?? false;

    if (!valid) {
      if (!_newPassword && _validateEmail(_email.text) != null) {
        _emailFocus.requestFocus();
      } else if (_validatePassword(_password.text) != null) {
        _passwordFocus.requestFocus();
      } else if (_newPassword) {
        _confirmationFocus.requestFocus();
      }

      return;
    }

    FocusScope.of(context).unfocus();

    _hidePasswords();
    if (_newPassword) {
      await controller.changePassword(_password.text);
      return;
    }
    final email = _email.text.trim();
    final result = _recovery
        ? await controller.sendLink(email)
        : await controller.submit(email, _password.text, register: _signUp);
    if (!mounted || controller.page != AccessPage.public) return;
    switch (result) {
      case FormResult.checkRecovery:
        _navigate(AuthMode.inbox);
      case FormResult.checkRegistration:
        _navigate(AuthMode.confirmEmail);
      case FormResult.unconfirmed:
        _navigate(AuthMode.unconfirmed);
      case FormResult.done:
      case null:
        return;
    }
  }

  Future<void> _resend() async {
    if (_remaining > 0) return;
    final result = await AuthScope.of(context)
        .sendLink(_email.text.trim(), registration: _registration);
    if (!mounted || result == null) return;
    setState(_startCooldown);
    // Le serveur accepte aussi une demande pour un compte déjà confirmé.
    // Ne jamais divulguer si une adresse est inscrite ni promettre la livraison.
    _showMessage(_registration
        ? 'Si votre adresse est déjà confirmée, connectez-vous directement.'
        : 'Demande envoyée. Vérifiez vos e-mails.');
  }

  // La connexion externe s'ouvre uniquement après un accord explicite.
  Future<void> _chooseProvider(ProviderChoice provider) async {
    FocusScope.of(context).unfocus();
    _clearPasswords();
    final accepted = await showDialog<bool>(
      context: context,
      animationStyle: AnimationStyle.noAnimation,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text('Connexion avec ${provider.label}'),
        content: const Text(
          'Choisissez votre compte habituel. Si votre adresse vérifiée '
          'correspond à un compte RoLeap, ce moyen de connexion peut '
          'y être associé. Aucun accès à vos messages n’est demandé.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Continuer'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    if (accepted == true) {
      await AuthScope.of(context).startProvider(provider);
    } else {
      _navigate(
        AuthMode.signIn,
        provider == ProviderChoice.google
            ? AuthNotice.googleCancelled
            : AuthNotice.appleCancelled,
      );
    }
  }

  // 7. TEXTES DES MAQUETTES
  // ==========================================================

  String get _title => switch (widget.mode) {
    AuthMode.signUp => 'Créer un compte',
    AuthMode.signIn => 'Se connecter',
    AuthMode.recovery => 'Mot de passe oublié ?',
    AuthMode.inbox => 'Vérifiez vos e-mails',
    AuthMode.confirmEmail || AuthMode.unconfirmed => 'Confirmez votre e-mail',
    AuthMode.newPassword => 'Nouveau mot de passe',
  };

  String get _description => switch (widget.mode) {
    AuthMode.signUp => 'Vous pourrez compléter votre profil plus tard.',

    AuthMode.signIn =>
      'Utilisez le même mode de connexion que lors '
          'de votre inscription.',

    AuthMode.recovery =>
      'Indiquez l’adresse e-mail de votre compte '
          'pour recevoir un lien de réinitialisation.',

    AuthMode.inbox =>
      'Si un compte est associé à cette adresse, ouvrez le dernier lien '
          'sur ce téléphone pour choisir un nouveau mot de passe.',
    AuthMode.confirmEmail =>
      'Pour une première inscription, ouvrez le dernier lien reçu sur ce '
          'téléphone. Adresse déjà confirmée ? Aucun nouvel e-mail n’est '
          'nécessaire. Revenez à la connexion.',
    AuthMode.unconfirmed =>
      'Votre adresse reste à confirmer. Demandez un nouveau lien '
          'et ouvrez-le sur ce téléphone.',

    AuthMode.newPassword =>
      'Choisissez un nouveau mot de passe '
          'pour votre compte RoLeap.',
  };

  String get _action => switch (widget.mode) {
    AuthMode.signUp => 'Créer mon compte',
    AuthMode.signIn => 'Se connecter',
    AuthMode.recovery => 'Recevoir le lien',
    AuthMode.inbox ||
    AuthMode.confirmEmail ||
    AuthMode.unconfirmed => 'Retour à la connexion',
    AuthMode.newPassword => 'Enregistrer le mot de passe',
  };

  // ==========================================================
  // 8. STRUCTURE GÉNÉRALE
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final dark = theme.brightness == Brightness.dark;

    final main = dark ? const Color(0xFFFAFAFF) : const Color(0xFF101128);

    final secondary = dark ? const Color(0xFFC9CBE6) : const Color(0xFF545572);

    final link = dark ? const Color(0xFFB9BFFF) : const Color(0xFF483DD6);

    final notice = widget.notice;
    final access = AuthScope.of(context);

    return PopScope(
      canPop: !_newPassword && !access.busy && access.provider == null,
      onPopInvokedWithResult: (popped, result) {
        if (popped || access.busy) return;
        if (access.provider != null) {
          unawaited(access.cancelProvider());
        } else if (_newPassword) {
          unawaited(access.logout());
        }
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,

        child: Scaffold(
          backgroundColor: theme.scaffoldBackgroundColor,
          resizeToAvoidBottomInset: true,

          body: RoLeapBackground(
            lightOpacity: 0.26,
            darkOpacity: 0.24,

            child: SafeArea(
              minimum: const EdgeInsets.only(top: 52),

              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,

                padding: const EdgeInsets.only(bottom: 36),

                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 430),

                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,

                      children: [
                        _buildHeader(dark, main),

                        // Illustration des vues 04, 05 et 06.
                        if (!_account) ...[
                          SizedBox(
                            height: _inbox
                                ? 43
                                : _newPassword
                                ? 6
                                : 11,
                          ),

                          AuthRecoveryArtwork(
                            symbol: _inbox
                                ? RecoverySymbol.email
                                : _newPassword
                                ? RecoverySymbol.lock
                                : RecoverySymbol.key,
                          ),

                          SizedBox(height: _inbox ? 12 : 5),
                        ] else
                          const SizedBox(height: 32),

                        // Titre principal.
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),

                          child: Semantics(
                            header: true,

                            child: Text(
                              _title,

                              textAlign: _account
                                  ? TextAlign.start
                                  : TextAlign.center,

                              style: theme.textTheme.headlineLarge?.copyWith(
                                fontSize: _account
                                    ? 33.5
                                    : _inbox
                                    ? 32
                                    : 30.9,

                                fontWeight: FontWeight.w700,
                                letterSpacing: -1.26,
                                height: 1.2,
                                color: main,
                              ),
                            ),
                          ),
                        ),

                        // Les vues 07 et 08 remplacent
                        // la description par un bandeau.
                        if (notice != null) ...[
                          const SizedBox(height: 13),

                          AuthNoticeBanner(notice: notice),

                          const SizedBox(height: 20),
                        ] else ...[
                          SizedBox(height: _account ? 9 : 15),

                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 24),

                            child: Text(
                              _description,

                              textAlign: _account
                                  ? TextAlign.start
                                  : TextAlign.center,

                              style: TextStyle(
                                fontSize: 15.75,
                                fontWeight: const FontWeight(475),
                                letterSpacing: -0.24,
                                height: 23 / 15.75,
                                color: secondary,
                              ),
                            ),
                          ),

                          SizedBox(
                            height: _signUp
                                ? 32
                                : _signIn
                                ? 21
                                : 36,
                          ),
                        ],

                        // Sélection du contenu courant.
                        if (_inbox)
                          _buildInbox(main, secondary, link)
                        else ...[
                          _buildForm(link),

                          if (_account)
                            _buildAccountFooter(secondary, link)
                          else if (_recovery)
                            _buildRecoveryFooter(main, secondary, link)
                          else
                            _buildPasswordFooter(link),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ==========================================================
  // 9. EN-TÊTE COMMUN
  // ==========================================================

  Widget _buildHeader(bool dark, Color color) {
    final logo = dark
        ? 'assets/roleap/horizontal_sombre.png'
        : 'assets/roleap/horizontal_clair.png';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 19),

      child: Row(
        children: [
          SizedBox.square(
            dimension: 48,

            child: Stack(
              alignment: Alignment.center,

              children: [
                Container(
                  width: 42,
                  height: 42,

                  decoration: BoxDecoration(
                    shape: BoxShape.circle,

                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,

                      colors: dark
                          ? const [
                              Color(0xCF313459),
                              Color(0xD1212345),
                              Color(0xBD292A51),
                            ]
                          : const [
                              Color(0xF0FFFFFF),
                              Color(0xBDFFFFFF),
                              Color(0xC2FAFAFF),
                            ],
                    ),

                    border: Border.all(
                      color: Colors.white.withValues(alpha: dark ? 0.22 : 0.75),
                      width: 1.3,
                    ),

                    boxShadow: [
                      BoxShadow(
                        color: dark
                            ? const Color(0x29050517)
                            : const Color(0x0E34347C),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                ),

                Positioned.fill(
                  child: IconButton(
                    tooltip: 'Retour',
                    onPressed: _goBack,

                    icon: Icon(
                      Icons.arrow_back_rounded,
                      size: 23,
                      color: color,
                    ),
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: Center(
              child: Image.asset(
                logo,
                width: 141,
                height: 38,
                fit: BoxFit.contain,
                semanticLabel: 'RoLeap',
              ),
            ),
          ),

          const SizedBox(width: 48),
        ],
      ),
    );
  }

  // ==========================================================
  // 10. FORMULAIRES PARTAGÉS
  // ==========================================================

  Widget _buildForm(Color link) {
    return AuthPanel(
      child: Form(
        key: _formKey,

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            // Fournisseurs disponibles sur les vues de compte.
            if (_account) ...[
              AuthProviderButton(
                google: true,
                onPressed: () => _chooseProvider(ProviderChoice.google),
              ),

              const SizedBox(height: 12),

              AuthProviderButton(
                google: false,
                onPressed: AuthScope.of(context).appleEnabled
                    ? () => _chooseProvider(ProviderChoice.apple)
                    : null,
              ),

              const SizedBox(height: 24),

              const AuthSeparator(),

              const SizedBox(height: 22),
            ],

            // Le nouveau mot de passe possède son propre
            // formulaire sans champ d'adresse e-mail.
            if (!_newPassword)
              AuthField(
                label: 'Adresse e-mail',
                hint: 'vous@exemple.com',

                controller: _email,
                focusNode: _emailFocus,
                validator: _validateEmail,

                lastField: _recovery,

                onSubmitted: () {
                  if (_recovery) {
                    _submit();
                  } else {
                    _passwordFocus.requestFocus();
                  }
                },
              ),

            // Premier champ de mot de passe.
            if (!_recovery) ...[
              if (!_newPassword) const SizedBox(height: 21),

              AuthField(
                label: _newPassword ? 'Nouveau mot de passe' : 'Mot de passe',

                hint: _newPassword
                    ? 'Votre nouveau mot de passe'
                    : _signUp
                    ? 'Choisissez un mot de passe'
                    : 'Votre mot de passe',

                controller: _password,
                focusNode: _passwordFocus,

                password: true,
                visible: _passwordVisible,
                lastField: !_newPassword,

                validator: _validatePassword,

                onSubmitted: () {
                  if (_newPassword) {
                    _confirmationFocus.requestFocus();
                  } else {
                    _submit();
                  }
                },

                onToggle: () {
                  setState(() {
                    _passwordVisible = !_passwordVisible;
                  });
                },
              ),
            ],

            // Deuxième saisie uniquement en récupération.
            if (_newPassword) ...[
              const SizedBox(height: 21),

              AuthField(
                label: 'Confirmer le mot de passe',
                hint: 'Saisissez-le à nouveau',

                controller: _confirmation,
                focusNode: _confirmationFocus,

                password: true,
                visible: _confirmationVisible,
                lastField: true,

                validator: _validateConfirmation,
                onSubmitted: _submit,

                onToggle: () {
                  setState(() {
                    _confirmationVisible = !_confirmationVisible;
                  });
                },
              ),
            ],

            // Accès à la récupération du compte.
            if (_signIn) ...[
              const SizedBox(height: 4),

              Align(
                alignment: Alignment.centerRight,

                child: TextButton(
                  onPressed: () {
                    _navigate(AuthMode.recovery);
                  },

                  style: TextButton.styleFrom(
                    foregroundColor: link,
                    padding: EdgeInsets.zero,

                    textStyle: const TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14.35,
                      fontWeight: FontWeight(635),
                      letterSpacing: -0.23,
                    ),
                  ),

                  child: const Text('Mot de passe oublié ?'),
                ),
              ),

              const SizedBox(height: 15),
            ] else
              SizedBox(
                height: _recovery
                    ? 17
                    : _newPassword
                    ? 20
                    : 23,
              ),

            RoLeapPrimaryButton(label: _action, onPressed: _submit),
          ],
        ),
      ),
    );
  }

  // ==========================================================
  // 11. VUE 05 — VÉRIFICATION DES E-MAILS
  // ==========================================================

  Widget _buildInbox(Color main, Color secondary, Color link) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        AuthEmailCard(
          email: _email.text,

          // La vue précédente conserve l'adresse saisie.
          onEdit: _goBack,
        ),

        const SizedBox(height: 35),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),

          child: Text(
            'Vous ne trouvez pas le message ?',
            textAlign: TextAlign.center,

            style: TextStyle(
              color: main,
              fontWeight: const FontWeight(635),
              fontSize: 15.3,
              letterSpacing: -0.22,
            ),
          ),
        ),

        const SizedBox(height: 6),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),

          child: Text(
            'Pensez à vérifier vos courriers indésirables.',
            textAlign: TextAlign.center,

            style: TextStyle(
              color: secondary,
              fontSize: 14.45,
              fontWeight: const FontWeight(470),
              letterSpacing: -0.22,
            ),
          ),
        ),

        const SizedBox(height: 57),

        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),

          child: RoLeapPrimaryButton(
            label: 'Retour à la connexion',

            onPressed: () {
              _navigate(AuthMode.signIn);
            },
          ),
        ),

        const SizedBox(height: 19),

        Center(
          child: TextButton(
            onPressed: _remaining > 0 ? null : _resend,

            style: TextButton.styleFrom(foregroundColor: link),

            child: Text(
              _remaining == 0
                  ? 'Renvoyer le lien'
                  : 'Renvoyer le lien dans $_remaining s',
            ),
          ),
        ),
      ],
    );
  }

  // ==========================================================
  // 12. PIED DES ÉCRANS DE COMPTE
  // ==========================================================

  Widget _buildAccountFooter(Color secondary, Color link) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),

      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,

            children: [
              Text(
                _signUp ? 'Déjà un compte ?' : 'Pas encore de compte ?',

                style: TextStyle(
                  color: secondary,
                  fontSize: 15,
                  fontWeight: const FontWeight(490),
                  letterSpacing: -0.24,
                ),
              ),

              TextButton(
                onPressed: () {
                  _navigate(_signUp ? AuthMode.signIn : AuthMode.signUp);
                },

                style: TextButton.styleFrom(
                  foregroundColor: link,
                  padding: const EdgeInsets.symmetric(horizontal: 8),

                  textStyle: const TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 15,
                    fontWeight: FontWeight(680),
                    letterSpacing: -0.24,
                  ),
                ),

                child: Text(_signUp ? 'Se connecter' : 'Créer un compte'),
              ),
            ],
          ),

          if (_signUp) ...[
            const SizedBox(height: 39),

            Text(
              'Aucun CV nécessaire pour commencer.',
              textAlign: TextAlign.center,

              style: TextStyle(
                fontSize: 13.5,
                color: secondary,
                fontWeight: FontWeight.w500,
                letterSpacing: -0.22,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ==========================================================
  // 13. PIED DE LA VUE MOT DE PASSE OUBLIÉ
  // ==========================================================

  Widget _buildRecoveryFooter(Color main, Color secondary, Color link) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 42, 24, 0),

      child: Column(
        children: [
          Text(
            'Vous utilisez Google ou Apple ?',
            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 15.3,
              fontWeight: const FontWeight(635),
              color: main,
              letterSpacing: -0.22,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'Récupérez votre accès auprès de ce service.',
            textAlign: TextAlign.center,

            style: TextStyle(
              fontSize: 14.45,
              fontWeight: const FontWeight(470),
              color: secondary,
              letterSpacing: -0.22,
            ),
          ),

          const SizedBox(height: 54),

          TextButton(
            onPressed: () {
              _navigate(AuthMode.signIn);
            },

            style: TextButton.styleFrom(foregroundColor: link),

            child: const Text('Retour à la connexion'),
          ),
        ],
      ),
    );
  }

  // ==========================================================
  // 14. PIED DE LA VUE NOUVEAU MOT DE PASSE
  // ==========================================================

  Widget _buildPasswordFooter(Color link) {
    return Padding(
      padding: const EdgeInsets.only(top: 37),
      child: Center(
        child: TextButton(
          onPressed: _goBack,
          style: TextButton.styleFrom(foregroundColor: link),
          child: const Text('Annuler la réinitialisation'),
        ),
      ),
    );
  }
}
