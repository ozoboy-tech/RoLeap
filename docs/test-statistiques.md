# RoLeap · Étape 5 sur 10

## Activer les statistiques dans roleap-dev

Dans **Supabase → roleap-dev → SQL Editor → New query**, copier uniquement [20261217054500_statistics.sql](../supabase/migrations/20261217054500_statistics.sql) et choisir **Run** une seule fois. Les trois migrations précédentes sont déjà installées. Ne pas exécuter les tests dans SQL Editor.

Cette transaction ajoute une fonction de lecture du bilan. Elle vérifie le compte et la session, conserve les politiques d’accès aux données et ne crée aucune donnée d’exemple. Les notes, les pièces et les coordonnées ne font pas partie de la réponse.

## Essais sur le Pixel 8

| Parcours | Résultat à vérifier |
| --- | --- |
| Accueil → Mes candidatures → Statistiques | Le bilan s’ouvre sur les 30 derniers jours. L’icône de graphique dans Candidatures ouvre le même écran. Le résumé de l’accueil affiche les dossiers actifs, les dossiers avec réponse et les entretiens sur tout l’historique. |
| 7 jours, 30 jours, Tout et calendrier | Les dates du bilan changent. Le calendrier permet de choisir un mois ou toute une année. Sur une période vide, les autres indicateurs restent accessibles et les taux sont indisponibles. Une erreur de lecture propose de réessayer. |
| Indicateurs → retour → Taux et effectifs | Les compteurs et les trois fractions peuvent différer. Deux invitations pour une candidature donnent deux entretiens et un seul dossier avec entretien. |
| Évolution | Comparer les dates et les nombres d’envois complets. Si la période précédente est vide, seul l’écart en nombre est calculé. Depuis « Tout », choisir une période pour comparer. |
| Dates à préciser | Si une ligne existe, vérifier la démarche ou l’activité avant de la corriger. Annuler conserve la date. Une correction enregistrée recalcule le bilan. Restaurer une archive depuis son dossier avant de la modifier. |

N’enregistrer que des faits réels. Les cas chiffrés sont couverts par les tests locaux. Aucune saisie particulière n’est nécessaire pour essayer la navigation.

## Lire les chiffres

- Le serveur utilise les jours de Bamako. Aujourd’hui est inclus. Le mois et l’année en cours s’arrêtent au jour du bilan. La comparaison porte sur les jours immédiatement précédents, en nombre égal.
- Une estimation compte si elle tient entièrement dans la période. Un envoi daté seulement de 2025 compte dans l’année 2025 et dans « Tout ». Un envoi sans date reste dans « Tout ». La date de saisie ne sert jamais de date de remplacement.
- Les annonces privées encore visibles et les favoris du catalogue comptent une fois par annonce. Marquer sa propre annonce comme favorite ne double pas le total. La date de préparation est celle du début de la préparation dans RoLeap. Reprendre un envoi ancien ne crée pas de début de préparation aujourd’hui.
- Chaque tentative est indépendante. Les archives conservent leurs résultats. Seuls les envois complets confirmés entrent dans les taux. Un retrait ne vaut pas abandon et un silence ne vaut pas refus. « Sans réponse » exige que le statut soit encore actuel et tient compte de la date de sa confirmation.
- Les invitations sont comptées à la date de l’invitation. Un report corrigé conserve la même référence. Une décision est rattachée à la dernière proposition déclarée du dossier, dans l’ordre d’origine des événements. Une acceptation directe compte sans inventer une réception datée.
- Les taux suivent les dossiers envoyés dans la période, y compris leurs suites connues plus tard à la date du bilan. Une suite antérieure avec certitude à l’envoi est écartée. Une présélection, un test, une invitation, une proposition, une décision sur celle-ci ou un refus sont des réponses de fond. Un simple accusé, un examen en cours ou l’attente ne suffisent pas.
- Une activité confirmée sans date peut établir qu’un dossier a reçu une réponse sans pouvoir être rattachée à un mois. Les invitations et les acceptations affichées dans les indicateurs correspondent aux événements de la période, indépendamment du mois d’envoi du dossier.

## Vérifications locales

Les [tests PostgreSQL](../supabase/tests/statistics.sql) sont transactionnels et réservés à une base jetable sur 127.0.0.1 avec Auth simulé. Ils couvrent notamment les cohortes de quatre et dix dossiers, les corrections, les tentatives, les bornes des périodes, les sessions révoquées et le changement de compte. Les [tests Flutter](../test/statistics_test.dart) vérifient les calculs et les réponses incohérentes. Les [parcours](../test/applications_test.dart) vérifient les six vues, le thème sombre, les erreurs et le texte agrandi.

Semgrep libre a exécuté huit groupes de règles. Les règles générales et de secrets ont porté sur 61 fichiers, sans signalement. Les règles SQL injection et MindedSecurity n’ont couvert aucun fichier. Les quatre groupes Kotlin, Swift, federicodotta et akabe1 ont examiné un fichier chacun. Les six familles de règles d’insecure-defaults ont été vérifiées localement, le moteur de workflow étant indisponible. Les correspondances concernaient le mot « des » et les variables de session sans secret de secours. Les droits de la fonction ont aussi été testés dans PostgreSQL.

## Relecture de l’interface et des animations

| Avant | Après | Raison |
| --- | --- | --- |
| Pourcentage en fin de phrase sur écran étroit | [Pourcentage sur sa propre ligne](../lib/features/statistics/presentation/statistics_widgets.dart#L215) | Garder le nombre et son unité ensemble avec un texte agrandi. |
| Hauteur fixe pour les colonnes | [Espace adapté à la taille des chiffres](../lib/features/statistics/presentation/statistics_details.dart#L260) | Maintenir la même échelle et laisser la place aux libellés. |

**Avis favorable sur les animations.** La navigation entre vues et les graphiques sont immédiats. Les [panneaux de sélection](../lib/shared/widgets/member_widgets.dart#L270) réutilisent l’ouverture en 220 ms et la fermeture en 160 ms. La réduction des animations désactive ce mouvement. Le confort tactile sur téléphone physique et la compilation iOS restent à vérifier.
