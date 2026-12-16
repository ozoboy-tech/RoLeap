# RoLeap · Étape 3 sur 10

## Activer les opportunités dans roleap-dev

1. Ouvrir **Supabase → roleap-dev → SQL Editor → New query**.
2. Copier en entier [20261216181327_opportunities_and_favorites.sql](../supabase/migrations/20261216181327_opportunities_and_favorites.sql) et choisir **Run** une seule fois. La migration du profil est déjà appliquée. Les scripts du dossier tests sont réservés à une base locale jetable.
3. Sur le Pixel 8, ouvrir **Opportunités** et toucher **Réessayer** si le service était indisponible. La session existante suffit.

Si SQL Editor affiche **Potential issue detected**, vérifier le projet et le nom du fichier avant de confirmer. Le script installe cinq nouvelles tables et leurs règles d’accès. Il définit aussi les suppressions liées au retrait d’un favori et à la purge des annonces expirées. Aucune de ces suppressions ne s’exécute pendant l’installation. Ne pas relancer une migration déjà réussie.

Aucune source de collecte n’est activée. Un catalogue vide après la migration est donc normal. Si le service ne répond pas, RoLeap indique une erreur distincte et conserve les critères à l’écran.

## Recette sur le Pixel 8

| Parcours | Résultat attendu |
| --- | --- |
| Accueil → Découvrir les offres → Pour moi | Les objectifs et la mobilité correspondent au profil. |
| Explorer → une catégorie → Retour au fil | Les neuf catégories sont disponibles. Le choix ponctuel laisse les objectifs intacts. |
| Accueil → + → Enregistrer une offre | Saisir une vraie annonce personnelle. Le titre suffit. La fiche reste privée sans lien, date ou organisme. |
| Mes ajouts → ouvrir la fiche → Modifier mon annonce | Ajouter une note, une source ou une date, puis enregistrer. Les renseignements modifiés apparaissent dans la fiche. |
| Ajouter aux favoris → Mes favoris | La fiche apparaît une fois. Aucune candidature n’est créée. Pour une offre encore ouverte, retirer le signet laisse la fiche privée dans Mes ajouts. |
| Fermer puis rouvrir RoLeap | La connexion, le profil, les ajouts et les signets confirmés sont conservés. |
| Fiche déjà en favori → modifier la date pour une date passée | La fiche passe dans Clôturées. Choisir **Conserver le favori** lors du retrait pour garder la fiche. Confirmer la perte du dernier accès supprime cette fiche clôturée. |

Une date civile reste valable jusqu’à la fin de la journée à Bamako. Une date absente ne déclenche aucune clôture. Pour conserver une annonce privée après son échéance, la mettre en favori avant la clôture. Les liens privés sont enregistrés comme texte. Seules les sources publiques HTTPS disponibles peuvent ouvrir le navigateur sur demande.

## Vérifications locales

Les tests Flutter couvrent le client Supabase avec un transport en mémoire, la session, les parcours en clair et sombre, le texte agrandi et le clavier. Les offres de test existent uniquement dans les tests.

Les tests [opportunities.sql](../supabase/tests/opportunities.sql) nécessitent un serveur PostgreSQL jetable sur 127.0.0.1, une base dont le nom commence par test_, les rôles anon et authenticated, les objets Auth simulés et les deux migrations dans l’ordre. Ils contrôlent les permissions réelles, deux comptes, la révocation, le rejeu, les conflits, la pagination, les publications regroupées, les dates divergentes et la clôture. Les données sont annulées en fin de test.

La visibilité des fiches clôturées est coupée immédiatement par les politiques de ligne, sauf pour le détenteur d’un signet. Le retrait du dernier signet d’une fiche clôturée déclenche la suppression. La fonction privée de purge des autres fiches expirées n’est pas planifiée. Avant d’activer les candidatures à l’étape 4, intégrer leurs liens aux règles de visibilité, de retrait et de purge. La collecte, le moteur de recherche et les alertes ont leurs propres étapes.

### Relecture de l’interface et des animations

| Avant | Après | Raison |
| --- | --- | --- |
| La confirmation du favori pouvait couvrir le formulaire suivant. | Chaque page garde son propre messager dans [offer_widgets.dart](../lib/features/opportunities/presentation/offer_widgets.dart#L16). | Le bouton d’enregistrement reste disponible immédiatement. |
| Les cartes des catégories avaient des hauteurs différentes. | Les libellés disposent de deux lignes sur la grille et grandissent avec le texte. | Les colonnes restent alignées sans rogner le texte. |

**Avis favorable sur les animations.** Les allers-retours du fil et les confirmations sont immédiats. Les [panneaux existants](../lib/shared/widgets/member_widgets.dart#L270) s’ouvrent en 220 ms et se ferment en 160 ms. Le réglage de réduction des animations supprime ce mouvement.

### Portée des contrôles du 16 décembre

Les 72 tests Flutter et les scénarios PostgreSQL locaux sont passés. L’analyse Flutter n’a signalé aucun problème. Sur l’émulateur Pixel 8, l’accueil connecté, les catégories, le formulaire vide et l’état avant migration ont été vérifiés. La persistance distante des nouvelles données reste à confirmer après activation par le propriétaire du projet. iOS reste à tester.

Semgrep a examiné 42 fichiers Dart et SQL avec les règles générales et de secrets sans signalement. Les règles d’injection SQL n’ont trouvé aucun fichier compatible. Le contrôle SQL repose donc aussi sur la lecture des fonctions et les essais de permissions. Les six familles de règles d’insecure-defaults ont été appliquées par recherche locale et vérification manuelle, son moteur de workflow étant indisponible. Ces contrôles ne garantissent pas l’absence de défaut.
