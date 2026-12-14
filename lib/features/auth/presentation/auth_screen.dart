import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import '../../../shared/widgets/roleap_background.dart';
import '../../../shared/widgets/roleap_primary_button.dart';

import 'widgets/auth_artwork.dart';
import 'widgets/auth_components.dart';

/// Les trois destinations actuellement disponibles.
enum AuthMode { signUp, signIn, recovery }

/// Écran commun au parcours d'accès.
///
/// Les différentes vues partagent leur identité visuelle
/// et adaptent leur contenu selon le mode demandé.
class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    required this.mode,
    required this.onNavigate,
    this.initialEmail = '',
  });

  final AuthMode mode;

  // Seule l'adresse e-mail peut être transmise entre les vues.
  final String initialEmail;

  final void Function(AuthMode destination, String email) onNavigate;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> with WidgetsBindingObserver {
  // ==========================================================
  // 1. ÉTAT DU FORMULAIRE
  // ==========================================================

  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _emailController;

  final _passwordController = TextEditingController();

  final _emailFocus = FocusNode();
  final _passwordFocus = FocusNode();

  bool _passwordVisible = false;

  bool get _signUp => widget.mode == AuthMode.signUp;

  bool get _recovery => widget.mode == AuthMode.recovery;

  @override
  void initState() {
    super.initState();

    // Réutiliser l'adresse déjà saisie dans le parcours.
    _emailController = TextEditingController(text: widget.initialEmail);

    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Remasquer le mot de passe lorsque l'application
    // perd son état actif.
    if (state != AppLifecycleState.resumed && _passwordVisible && mounted) {
      setState(() {
        _passwordVisible = false;
      });
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    // Libérer les contrôleurs et les ressources de saisie.
    _emailController.dispose();
    _passwordController.dispose();

    _emailFocus.dispose();
    _passwordFocus.dispose();

    super.dispose();
  }

  // ==========================================================
  // 2. VALIDATION LOCALE
  // ==========================================================

  String? _validateEmail(String? value) {
    final email = value?.trim() ?? '';

    if (email.isEmpty) {
      return 'Saisissez votre adresse e-mail.';
    }

    // Contrôle de format pour aider la personne à corriger
    // une erreur de saisie avant toute future requête.
    final emailPattern = RegExp(r'^[^@\s]+@[^@\s.]+(?:\.[^@\s.]+)+$');

    if (!emailPattern.hasMatch(email)) {
      return 'Vérifiez le format de votre adresse e-mail.';
    }

    return null;
  }

  String? _validatePassword(String? value) {
    // Ne pas modifier le mot de passe avec trim().
    // Les espaces peuvent faire partie de la saisie.
    if (value == null || value.isEmpty) {
      return _signUp
          ? 'Choisissez un mot de passe.'
          : 'Saisissez votre mot de passe.';
    }

    // La politique définitive de création des mots de passe
    // sera alignée sur celle du service d'authentification.
    return null;
  }

  // ==========================================================
  // 3. MESSAGES TEMPORAIRES DU PROTOTYPE
  // ==========================================================

  void _showMessage(String message) {
    final messenger = ScaffoldMessenger.of(context);

    // Éviter l'accumulation des messages après plusieurs appuis.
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
  // 4. VALIDATION DU FORMULAIRE
  // ==========================================================

  void _submit() {
    final valid = _formKey.currentState?.validate() ?? false;

    if (!valid) {
      // Placer le curseur sur le premier champ incorrect.
      if (_validateEmail(_emailController.text) != null) {
        _emailFocus.requestFocus();
      } else if (!_recovery) {
        _passwordFocus.requestFocus();
      }

      return;
    }

    FocusScope.of(context).unfocus();

    // Le prototype ne conserve pas le mot de passe
    // après une validation réussie.
    _passwordController.clear();

    if (_passwordVisible) {
      setState(() {
        _passwordVisible = false;
      });
    }

    // Aucun appel réseau, aucune création de session
    // et aucune simulation trompeuse d'authentification.
    final message = switch (widget.mode) {
      AuthMode.signUp =>
        'Formulaire valide. La création de compte reste inactive.',

      AuthMode.signIn => 'Formulaire valide. La connexion reste inactive.',

      AuthMode.recovery => 'Adresse valide. Aucun e-mail n’a été envoyé.',
    };

    _showMessage(message);
  }

  // ==========================================================
  // 5. CHANGEMENT D'ÉCRAN
  // ==========================================================

  void _navigate(AuthMode destination) {
    FocusScope.of(context).unfocus();

    ScaffoldMessenger.of(context).removeCurrentSnackBar();

    // Ne jamais transférer le mot de passe vers une autre vue.
    _passwordController.clear();

    if (_passwordVisible) {
      setState(() {
        _passwordVisible = false;
      });
    }

    widget.onNavigate(destination, _emailController.text.trim());
  }

  void _goBack() {
    FocusScope.of(context).unfocus();

    ScaffoldMessenger.of(context).removeCurrentSnackBar();

    Navigator.of(context).maybePop();
  }

  // ==========================================================
  // 6. STRUCTURE GÉNÉRALE
  // ==========================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;

    final titleColor = dark ? const Color(0xFFFAFAFF) : const Color(0xFF101128);

    final descriptionColor = dark
        ? const Color(0xFFC9CBE6)
        : const Color(0xFF545572);

    final linkColor = dark ? const Color(0xFFB9BFFF) : const Color(0xFF483DD6);

    // Tous les textes correspondent aux vues du lot 02.
    final title = switch (widget.mode) {
      AuthMode.signUp => 'Créer un compte',
      AuthMode.signIn => 'Se connecter',
      AuthMode.recovery => 'Mot de passe oublié ?',
    };

    final description = switch (widget.mode) {
      AuthMode.signUp => 'Vous pourrez compléter votre profil plus tard.',

      AuthMode.signIn =>
        'Utilisez le même mode de connexion que lors '
            'de votre inscription.',

      AuthMode.recovery =>
        'Indiquez l’adresse e-mail de votre compte '
            'pour recevoir un lien de réinitialisation.',
    };

    final action = switch (widget.mode) {
      AuthMode.signUp => 'Créer mon compte',
      AuthMode.signIn => 'Se connecter',
      AuthMode.recovery => 'Recevoir le lien',
    };

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,

      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,

        // Laisser Flutter adapter la hauteur au clavier.
        resizeToAvoidBottomInset: true,

        body: RoLeapBackground(
          lightOpacity: 0.26,
          darkOpacity: 0.24,

          child: SafeArea(
            minimum: const EdgeInsets.only(top: 52),

            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,

              padding: const EdgeInsets.only(bottom: 36),

              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 430),

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,

                    children: [
                      // Barre supérieure commune aux trois écrans.
                      _buildHeader(dark, titleColor),

                      if (_recovery) ...[
                        const SizedBox(height: 11),
                        const AuthRecoveryArtwork(),
                        const SizedBox(height: 5),
                      ] else
                        const SizedBox(height: 32),

                      // ----------------------------------------
                      // TITRE ET DESCRIPTION
                      // ----------------------------------------
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),

                        child: Column(
                          crossAxisAlignment: _recovery
                              ? CrossAxisAlignment.center
                              : CrossAxisAlignment.start,

                          children: [
                            Semantics(
                              header: true,

                              child: Text(
                                title,

                                textAlign: _recovery
                                    ? TextAlign.center
                                    : TextAlign.start,

                                style: theme.textTheme.headlineLarge?.copyWith(
                                  fontSize: _recovery ? 30.9 : 33.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -1.27,
                                  height: 1.20,
                                  color: titleColor,
                                ),
                              ),
                            ),

                            SizedBox(height: _recovery ? 15 : 9),

                            Text(
                              description,

                              textAlign: _recovery
                                  ? TextAlign.center
                                  : TextAlign.start,

                              style: TextStyle(
                                fontSize: 15.75,
                                fontWeight: const FontWeight(475),
                                letterSpacing: -0.27,
                                height: 23 / 15.75,
                                color: descriptionColor,
                              ),
                            ),
                          ],
                        ),
                      ),

                      SizedBox(
                        height: _recovery
                            ? 36
                            : _signUp
                            ? 32
                            : 21,
                      ),

                      // ----------------------------------------
                      // PANNEAU DU FORMULAIRE
                      // ----------------------------------------
                      AuthPanel(
                        child: Form(
                          key: _formKey,

                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,

                            children: [
                              // Les fournisseurs ne sont proposés
                              // que sur inscription et connexion.
                              if (!_recovery) ...[
                                AuthProviderButton(
                                  google: true,

                                  onPressed: () {
                                    _showMessage(
                                      'La connexion Google '
                                      'sera disponible ultérieurement.',
                                    );
                                  },
                                ),

                                const SizedBox(height: 12),

                                AuthProviderButton(
                                  google: false,

                                  onPressed: () {
                                    _showMessage(
                                      'La connexion Apple '
                                      'sera disponible ultérieurement.',
                                    );
                                  },
                                ),

                                const SizedBox(height: 24),

                                const AuthSeparator(),

                                const SizedBox(height: 22),
                              ],

                              // --------------------------------
                              // ADRESSE E-MAIL
                              // --------------------------------
                              AuthField(
                                label: 'Adresse e-mail',
                                hint: 'vous@exemple.com',

                                controller: _emailController,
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

                              // --------------------------------
                              // MOT DE PASSE
                              // --------------------------------
                              if (!_recovery) ...[
                                const SizedBox(height: 21),

                                AuthField(
                                  label: 'Mot de passe',

                                  hint: _signUp
                                      ? 'Choisissez un mot de passe'
                                      : 'Votre mot de passe',

                                  controller: _passwordController,
                                  focusNode: _passwordFocus,

                                  password: true,
                                  visible: _passwordVisible,
                                  lastField: true,

                                  validator: _validatePassword,
                                  onSubmitted: _submit,

                                  // Afficher ou masquer la saisie
                                  // sans modifier sa valeur.
                                  onToggle: () {
                                    setState(() {
                                      _passwordVisible = !_passwordVisible;
                                    });
                                  },
                                ),
                              ],

                              // --------------------------------
                              // LIEN DE RÉCUPÉRATION
                              // --------------------------------
                              if (widget.mode == AuthMode.signIn) ...[
                                const SizedBox(height: 4),

                                Align(
                                  alignment: Alignment.centerRight,

                                  child: TextButton(
                                    onPressed: () {
                                      _navigate(AuthMode.recovery);
                                    },

                                    style: TextButton.styleFrom(
                                      foregroundColor: linkColor,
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
                                SizedBox(height: _recovery ? 17 : 23),

                              // --------------------------------
                              // ACTION PRINCIPALE
                              // --------------------------------
                              RoLeapPrimaryButton(
                                label: action,
                                onPressed: _submit,
                              ),
                            ],
                          ),
                        ),
                      ),

                      // ----------------------------------------
                      // CONTENU SOUS LE FORMULAIRE
                      // ----------------------------------------
                      if (_recovery)
                        _buildRecoveryFooter(
                          titleColor,
                          descriptionColor,
                          linkColor,
                        )
                      else
                        _buildAccountFooter(descriptionColor, linkColor),
                    ],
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
  // 7. EN-TÊTE COMMUN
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
  // 8. PIED DES ÉCRANS INSCRIPTION ET CONNEXION
  // ==========================================================

  Widget _buildAccountFooter(Color secondary, Color link) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 0),

      child: Column(
        children: [
          // Wrap évite les débordements avec les grandes polices.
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
  // 9. PIED DE L'ÉCRAN DE RÉCUPÉRATION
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
            onPressed: _goBack,

            style: TextButton.styleFrom(
              foregroundColor: link,

              textStyle: const TextStyle(
                fontFamily: 'Inter',
                fontSize: 15.5,
                fontWeight: FontWeight(650),
                letterSpacing: -0.22,
              ),
            ),

            child: const Text('Retour à la connexion'),
          ),
        ],
      ),
    );
  }
}
