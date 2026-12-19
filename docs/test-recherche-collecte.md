# Étape 6 · Moteur de recherche et collecte

## Mise en place et essai sur Android

Sur un projet de développement où les étapes 2 à 5 sont déjà installées, appliquer une seule fois [la migration de l’étape 6](../supabase/migrations/20261219074000_search_collection.sql) dans SQL Editor. Les tests SQL sont exclusivement locaux. Le registre est vide à l’installation. La migration ne programme aucun appel et n’ajoute aucune offre.

1. Ouvrir **Opportunités**. Avec le registre vide, vérifier la mention **Aucune source activée** et la disponibilité des favoris et des ajouts privés.
2. Passer de **Pour moi** à **Explorer**, choisir une catégorie, puis revenir au fil. Les objectifs du profil restent inchangés.
3. Choisir un mot-clé et un lieu dans **Filtres**. Quand la liste est vide, retirer seulement le lieu. Le mot-clé reste visible. La loupe ouvre les suggestions tirées du catalogue et les cinq dernières recherches de la session. Les effacer ne touche pas aux recherches enregistrées.
4. Pour une recherche que l’on souhaite conserver dans son compte, vérifier le récapitulatif et la fréquence. La préférence d’alerte est enregistrée. L’envoi de notifications reste désactivé.
5. Dans **Mes recherches**, vérifier le compteur, la réouverture, la modification et la pause. La pause conserve les critères. Couper uniquement l’alerte laisse la recherche active. Le remplacement à cinq et la suppression demandent confirmation. Les scénarios nécessitant des données fictives sont couverts par les tests locaux.

## Règles du moteur

- **Pour moi** combine les objectifs et la mobilité actuels avec les critères choisis. **Explorer** retire les contraintes du profil. Le filtre de publication compte le jour courant et les jours précédents en UTC, sur l’heure du serveur. Une date de collecte ne remplace pas une date de publication inconnue.
- Une contradiction élimine l’offre. Une condition indispensable inconnue la place dans **À vérifier**. L’inclusion de ces offres dans la liste conserve leur signalement. Les montants se comparent à devise et unité identiques, sans conversion. Un maximum inférieur au seuil exclut l’offre. Une fourchette qui chevauche le seuil reste à vérifier.
- Les résultats et suggestions sont calculés sur le téléphone après lecture complète du catalogue autorisé par pages de 40. L’affichage progresse par groupes de 30. Ce choix convient au petit catalogue initial. Mesurer les temps et le volume transféré avant d’élargir la collecte. Les annonces privées ne participent pas au moteur.
- Les recherches enregistrées sont liées au compte. La base verrouille le compte pendant la modification, vérifie les versions et impose cinq emplacements uniques. Un conflit impose une relecture. Chaque recherche en pause garde sa préférence. La désactivation de la synchronisation par catégorie relève des paramètres à venir.

## Collecte désactivée par défaut

Le [point d’entrée serveur](../supabase/functions/collect/index.ts) traite une source par invocation. Aucun déploiement, aucune planification et aucune source externe ne sont nécessaires pour ces essais.

- Avant toute activation future, vérifier l’autorisation, les dates, la portée, les champs permis, la cadence et la destination réseau publique. Le registre privé et la liste d’URL exactes du serveur doivent tous deux permettre la source. Une page HTML seule n’est pas collectée. Les secrets restent côté serveur.
- Le [gestionnaire](../supabase/functions/collect/handler.mts) demande un appel POST authentifié par le planificateur. Le [lecteur](../supabase/functions/collect/worker.mts) demande du JSON par HTTPS sans redirection ni identifiants. Le contrat attend un tableau `items` de 50 entrées au plus, un éventuel `cursor` de 512 caractères au plus et une réponse limitée à 1 Mio. Une offre fournit `external_key`, `url`, `title`, `organization` et `category`. La publication doit rester sur l’origine approuvée. Les instants sont en UTC et les échéances au jour sont des dates civiles.
- Les identités de publication sont stables par source. Les copies partagent une fiche uniquement si leur rapprochement est confirmé dans le registre avant l’import. La publication officielle prime. Les autres liens et les divergences de dates restent visibles. Une absence dans un lot ne clôture rien.
- Un lot invalide est annulé intégralement. Le curseur reste inchangé et le délai avant réessai augmente. Un changement d’autorisation invalide un lot en vol. Une tâche abandonnée expire au bout de cinq minutes. Le journal conserve les compteurs et le motif technique, sans contenu brut. Une dernière collecte réussie ne garantit pas que la source fonctionne encore.
- Avant un déploiement réel, vérifier la fonction dans l’environnement Deno de destination, les restrictions de sortie du réseau, l’authentification de la passerelle et la compatibilité du flux autorisé. Aucun site, compte utilisateur ou service de messagerie n’a servi de source de test.

## Contrôles locaux du 19 décembre 2026

| Vérification | Résultat |
| --- | --- |
| Flutter | Analyse propre et 109 tests réussis. Les [parcours](../test/opportunities_test.dart) couvrent les filtres, les états des sources, les confirmations, les erreurs et la session. |
| PostgreSQL 18 local avec Auth simulé | Les cinq suites passent. Les [contrôles de collecte](../supabase/tests/search_collection.sql) vérifient notamment l’isolation, les permissions, la révocation, la priorité officielle et la conservation des dossiers. Deux connexions ont tenté d’occuper la dernière place. Une seule a réussi et l’autre a reçu un conflit. |
| Collecteur | [Cinq tests](../supabase/tests/collection.test.mts) sous Node avec transport simulé. Vérification TypeScript stricte avec déclarations locales pour les interfaces Deno et crypto. Aucun appel à une source réelle. |
| Android | APK de débogage installé sur RoLeap_Pixel_8 et empreinte vérifiée. Après migration, l’actualisation a confirmé « Aucune source activée ». Lecture et actualisation de « Mes recherches », filtres « Hybride » et « 7 derniers jours », ouverture puis abandon du formulaire, effacement des critères, exploration des bourses, retour au fil et ouverture des statistiques vérifiés. |

Les essais sur l’émulateur n’ont créé aucune recherche dans le compte. Les écritures, les résultats avec des offres et la collecte ont été vérifiés en local avec des données de test. iOS et téléphone physique restent à tester.

Semgrep libre a terminé dix groupes sans signalement. Les contrôles généraux, les secrets et Trail of Bits ont examiné 68 fichiers chacun. TypeScript et injection SQL ont porté sur les trois fichiers TypeScript. Les règles d’injection SQL n’ont donc pas analysé le contenu des migrations. MindedSecurity n’a couvert aucun fichier. Les quatre autres groupes ont chacun couvert un fichier. Les six familles de contrôles des réglages dangereux ont été relues localement avec les motifs d’insecure-defaults, le moteur de workflow étant indisponible. Les correspondances concernaient les variables de session, la configuration obligatoire du planificateur et le mot français « des ».

### Vérification des réponses tardives

Une lecture pouvait réafficher des données après un refus de session sur une autre requête du même contrôleur. Risque modéré, confiance élevée. Les [offres et recherches](../lib/features/opportunities/presentation/offer_controller.dart#L27) et les [dossiers et statistiques](../lib/features/applications/presentation/application_controller.dart#L18) rejettent désormais une réponse reçue après invalidation et vident les collections correspondantes.

| Recherche dans les contrôleurs avec ripgrep | Observations |
| --- | --- |
| `final refresh = updateSearches()` | Un point de départ dans le fil. |
| Lectures attendues de `load`, `searches` et `statistics` | Quatre lectures dans deux contrôleurs. Une seconde paire concernée dans le suivi. |
| Contrôleurs de profil et d’accès | Pas de paire équivalente. Le profil sérialise ses requêtes et la navigation est recréée lors d’un changement de session. |

Conserver en intégration continue les tests de révocation des [opportunités](../test/opportunities_test.dart) et des [statistiques](../test/statistics_test.dart). Les deux ordres de réponse sont exercés.

### Interface et animations

| Avant | Après | Raison |
| --- | --- | --- |
| Titre et actions sur une ligne imposée | [Actions sur une autre ligne si nécessaire](../lib/features/opportunities/presentation/offer_feed.dart#L274) | Éviter de couper « Opportunités » sur un écran de 320 pixels avec texte agrandi à 180 %. |
| Réinitialisation à côté d’un titre comprimé | [Disposition adaptable](../lib/features/opportunities/presentation/search_filters.dart#L87) | Conserver « Recherche » en entier. |

**Avis favorable sur les animations.** Les résultats changent immédiatement. Aucun mouvement supplémentaire entre les pages. Les [panneaux de choix](../lib/shared/widgets/member_widgets.dart#L270) réutilisent l’ouverture en 220 ms et la fermeture en 160 ms. Le réglage de réduction des animations supprime cette transition. Aperçus vérifiés en thème clair et sombre.
