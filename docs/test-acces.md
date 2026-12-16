# Tester l’accès à RoLeap sur le Pixel 8

Sur le Pixel 8 de développement, le lancement habituel depuis le terminal et les profils **main.dart** et **RoLeap Dev** d’Android Studio ouvrent **Bienvenue** quand aucun compte n’est connecté. Si un compte est déjà affiché, choisis **Se déconnecter**.

Sur un nouveau poste, le lancement Android en mode debug sans arguments nécessite deux fichiers locaux à la racine Flutter. Le fichier `.env.dev.json` contient les paramètres publics de développement. Le fichier `.env.dev.target` contient uniquement `dev:<référence du projet de développement>`, à vérifier séparément dans le tableau de bord. Les deux sont exclus de Git. Une configuration déclarée au lancement reste prioritaire et doit être complète, même pour les tests. Le lancement iOS conserve ses paramètres explicites.

## Parcours à vérifier

| Sur le Pixel 8 | Résultat attendu |
| --- | --- |
| **Créer mon compte** → adresse e-mail de test et mot de passe unique de 8 caractères minimum | L’application demande de confirmer l’adresse. |
| Ouvrir le dernier e-mail depuis le Pixel et toucher son lien | Après la [configuration du profil](test-profil.md), RoLeap ouvre **Que cherchez-vous ?** ou l’accueil du compte. |
| Fermer RoLeap dans les applications récentes, puis le rouvrir avec Internet | Le même compte réapparaît. |
| **Se déconnecter**, puis Retour | Le compte reste inaccessible. À la réouverture, **Bienvenue** apparaît. |
| **Se connecter** → mot de passe incorrect, puis correct | Un message d’erreur apparaît, puis la connexion réussit. |
| Se déconnecter → **Se connecter** → **Mot de passe oublié ?** → **Recevoir le lien** | Le lien ouvert sur ce Pixel mène au choix du nouveau mot de passe. Après deux saisies identiques, la connexion est à refaire. L’ancien mot de passe échoue. |
| **Continuer avec Google** → **Annuler**, puis recommencer et choisir un compte de test | L’annulation ramène au choix de connexion. Après validation, l’adresse affichée est celle du compte choisi. |

Dans le tableau de bord Supabase, vérifier **roleap-dev → Authentication → Users**. Ne jamais partager de mot de passe, de lien de confirmation, de code de retour ou de secret OAuth.

## Si un test bloque

- **Adresse déjà confirmée** — Choisir **Se connecter** ou le fournisseur utilisé à l’inscription. Une nouvelle inscription avec la même adresse ne garantit aucun nouvel e-mail.
- **E-mail** — Avec [l’envoi par défaut de Supabase](https://supabase.com/docs/guides/auth/auth-smtp), utiliser une adresse membre de l’équipe du projet. Les envois sont limités. Utiliser un mot de passe propre à RoLeap.
- **Lien** — Ouvrir le dernier lien sur le Pixel qui a lancé la demande. [PKCE](https://supabase.com/docs/guides/auth/sessions/pkce-flow) utilise une preuve conservée sur ce téléphone. Le bouton de renvoi est disponible après une minute.
- **Google** — Si le navigateur est fermé sans réponse, toucher **Annuler la connexion** dans RoLeap. Si Google refuse l’accès à un projet en test, vérifier les utilisateurs de test du projet Google Cloud. Une adresse vérifiée déjà connue peut être [associée au même compte](https://supabase.com/docs/guides/auth/auth-identity-linking).
- **Apple** — Le bouton « Apple indisponible » reste désactivé. Une future activation demandera la [configuration du fournisseur Apple](https://supabase.com/docs/guides/auth/social-login/auth-apple) par le propriétaire du projet et l’activation de `ROLEAP_ENABLE_APPLE` à la compilation.
- **Configuration** — Dans Supabase, ajouter uniquement `io.roleap.mobile://auth/callback` aux URL de redirection de chaque environnement utilisé. Ne pas modifier Site URL. Côté Google ou Apple, utiliser l’URL HTTPS de retour indiquée par Supabase pour le projet correspondant.

## Contrôles avant validation

Les tests de l’application utilisent un transport local. Ils ne vérifient ni la délivrance des e-mails ni l’acceptation des identifiants par les fournisseurs. La vérification iOS demande un appareil ou un simulateur iOS.

| Avant | Après | Vérification |
| --- | --- | --- |
| Fenêtre de simulation du fournisseur | Accord explicite avant ouverture du navigateur | Dialogue sans transition ajoutée, `auth_screen.dart:321` |
| Navigation entre maquettes | Navigation native entre formulaires, historique réinitialisé au changement de session | Réduction des animations testée sur petit écran, `auth_navigation.dart:38` et `:75-76` |
| Retour simulé du lien | Résultat du serveur annoncé sans animation supplémentaire | `main.dart:69` et `auth_screen.dart:219` |

**Animations approuvées pour les essais Android.** Les changements de thème et les messages restent immédiats.

**Liens entrants.** Un paramètre mal encodé pouvait interrompre la lecture du lien avant l’échange avec le serveur. La lecture est protégée dans `auth_controller.dart:219`. La recherche des autres lectures de paramètres et décodages d’URL dans les sources mobiles n’a trouvé aucun autre cas. Conserver le test « Un lien illisible n’empêche pas le retour valide suivant » de `auth_flow_test.dart`.

**Sécurité.** Revue locale des chemins de connexion, du stockage et des réglages par défaut. Les outils Semgrep et CodeQL et le moteur d’audit automatisé des réglages par défaut n’étaient pas disponibles. La signature Android de développement reste réservée aux essais.
