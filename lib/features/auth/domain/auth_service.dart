const authCallback = 'io.roleap.mobile://auth/callback';

/// Seules ces données sont nécessaires à l'écran du compte.
/// Les jetons et le vérificateur PKCE restent dans la couche technique.
final class Account {
  const Account(this.email, this.providers, {required this.id});
  // Deux comptes ne sont jamais associés sur la seule base de l'adresse.
  final String id;
  final String email;
  final List<String> providers;
}

enum ProviderChoice {
  google('Google'),
  apple('Apple');

  const ProviderChoice(this.label);
  final String label;
}

enum LinkPurpose { registration, recovery, google, apple }

/// Une session de récupération n'ouvre jamais l'espace personnel.
typedef LinkResult = ({Account account, bool recovery});

/// Contrat commun au client Supabase et au double utilisé dans les tests.
abstract interface class AuthService {
  bool get appleEnabled;
  Stream<void> get invalidations;
  Future<Account?> restore();
  Future<Account?> register(String email, String password);
  Future<Account> login(String email, String password);
  Future<void> sendLink(String email, {required bool registration});
  Future<void> openProvider(ProviderChoice provider);
  Future<void> cancelLink();
  Future<LinkResult> exchange(String code);
  Future<void> changePassword(String password);
  Future<void> logout();
  Future<void> dispose();
}

/// Messages maîtrisés, seuls autorisés à sortir de la couche d'accès.
/// Aucune réponse brute du serveur n'est présentée à l'utilisateur.
enum AccessError implements Exception {
  credentials('Adresse e-mail ou mot de passe incorrect.'),
  unconfirmed('Confirmez votre adresse avant de vous connecter.'),
  weakPassword('Choisissez un mot de passe plus long et difficile à deviner.'),
  samePassword('Choisissez un mot de passe différent du précédent.'),
  rateLimit('Trop de demandes. Patientez avant de réessayer.'),
  mail('Envoi indisponible. Vérifiez votre adresse et réessayez plus tard.'),
  unavailable('Ce mode de connexion est indisponible pour le moment.'),
  invalidLink(
    'Lien invalide ou expiré. Ouvrez le dernier lien sur ce téléphone.',
  ),
  expired('Votre session a expiré. Reconnectez-vous.'),
  network('Connexion interrompue. Vérifiez votre accès à Internet.'),
  storage(
    'Stockage sécurisé indisponible. Déverrouillez le téléphone et réessayez.',
  ),
  failed('Impossible de terminer cette action. Réessayez.'),
  offlineLogout(
    'Déconnexion sur ce téléphone effectuée. Révocation en ligne non confirmée.',
  );

  const AccessError(this.message);
  final String message;
}
