# RoLeap · Étape 2 sur 10

## Activer le profil dans roleap-dev

1. Ouvrir le tableau de bord Supabase et vérifier le nom **roleap-dev**. Laisser **roleap-test** intact.
2. Dans **SQL Editor → New query**, copier le fichier [20261215174553_professional_profile.sql](../supabase/migrations/20261215174553_professional_profile.sql) en entier. Lancer **Run** une seule fois. Les changements sont regroupés dans une transaction.
3. Une fois le succès affiché, lancer **RoLeap Dev** depuis Android Studio sur le Pixel 8. Si la nouvelle version est déjà ouverte sur « Le service de profil n’est pas encore configuré », toucher **Réessayer**.

Un compte confirmé suffit. Inutile de demander un autre e-mail. Les tables restent dans le schéma privé `roleap_private`. Les deux fonctions publiques utilisent la session du compte connecté. Aucune clé supplémentaire, aucune modification de la configuration Auth ou des schémas exposés.

## Vérifier le parcours sur le Pixel 8

Utiliser des renseignements fictifs. Le nom, la résidence, le métier, la présentation et le parcours sont facultatifs.

| Action | Résultat attendu |
| --- | --- |
| Sélectionner Emploi et Freelance puis Continuer | Un panneau demande la priorité. Fermer le panneau conserve la sélection. |
| Donner la priorité à Freelance, ajouter deux villes avec + et activer le télétravail | Après confirmation en ligne, le choix de la première action apparaît. Aucun CV demandé. |
| Ouvrir « Enregistrer ou suivre ? » puis revenir à l’accueil | L’aide ne crée aucun dossier. La carte reprend les choix dans le bon ordre. |
| Toucher le profil en haut à droite, ajouter un nom et renseigner le parcours | Le nom apparaît sur l’accueil. Rouvrir la fiche permet de modifier ou effacer les champs. |
| Changer la priorité puis annuler. Recommencer et enregistrer avec une urgence | Seul le second changement persiste. |
| Gérer la liste, choisir l’exploration puis modifier la zone pour « À distance uniquement » | Les neuf catégories restent accessibles. Le sélecteur de télétravail disparaît. |
| Masquer l’aide, fermer puis rouvrir RoLeap | L’accueil réapparaît avec les choix enregistrés. Le profil permet de réactiver l’aide. |
| Couper Internet pendant une modification | Sans confirmation, le brouillon reste disponible dans le formulaire. Après une réponse perdue, recharger en cas de conflit. |
| Se déconnecter puis utiliser un autre compte de test | Aucun renseignement du premier compte ne réapparaît. |

Tester aussi le clavier, le texte agrandi et le thème sombre. Le parcours [Opportunités](test-opportunites.md) utilise les critères du profil à partir de l’étape 3. Les destinations Assistant IA, Candidatures et Agenda indiquent les fonctions à venir. L’accueil ne contient aucune offre ni statistique de démonstration.

## Vérifications techniques

- Lancer `flutter analyze --no-pub` puis `flutter test --no-pub` depuis la racine Flutter. Les essais utilisent le client Supabase avec un transport en mémoire ou un dépôt de test.
- Sur une base Supabase locale jetable, appliquer la migration puis exécuter [profile.sql](../supabase/tests/profile.sql) avec arrêt à la première erreur. Ce fichier crée deux identités de test dans une transaction annulée. Ne pas l’exécuter sur le projet hébergé.
- Le test local a utilisé PostgreSQL 18 avec les rôles et les objets Auth nécessaires simulés. Créer les tables via une connexion normale au serveur. Une création en mode mono-utilisateur a produit des tables pour lesquelles PostgreSQL n’appliquait pas les politiques. Le test contrôle maintenant l’activation effective de la sécurité par ligne sur les trois tables.
- Le test vérifie les accès anonymes, la séparation des comptes, la suspension, la révocation, les modifications concurrentes et l’annulation d’une écriture partielle. Les champs passent par des paramètres sans SQL dynamique. Les noms de schémas sont explicites. Les fonctions privilégiées restent privées.
- L’analyse Semgrep a couvert 33 fichiers avec les règles générales et de recherche de secrets. Aucun signalement. Le jeu de règles d’injection SQL n’a reconnu aucun fichier compatible. La vérification des requêtes repose aussi sur la lecture du SQL et les tests PostgreSQL.

## Revue des interactions

| Avant | Après | Pourquoi |
| --- | --- | --- |
| Écran de confirmation isolé | Passage immédiat au profil ou à l’accueil | Le résultat dépend de la session et de la lecture confirmées. |
| Panneaux statiques des maquettes | Ouverture en 220 ms et fermeture en 160 ms, immédiates en mouvement réduit | L’utilisateur garde le contexte de la sélection. |
| Cinq libellés sur une ligne | En grand texte, seul le libellé actif est visible et les cinq noms restent accessibles | Les titres ne se chevauchent pas. |

**Avis favorable aux essais sur appareil.** Les changements d’onglet sont immédiats. Le clavier réel, TalkBack et iOS restent à vérifier.
