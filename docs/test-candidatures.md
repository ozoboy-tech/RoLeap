# RoLeap · Étape 4 sur 10

## Activer le suivi dans roleap-dev

Dans **Supabase → roleap-dev → SQL Editor → New query**, copier le contenu complet de [20261216232000_applications.sql](../supabase/migrations/20261216232000_applications.sql) et cliquer sur **Run** une seule fois. Les deux migrations précédentes sont déjà installées. Les scripts du dossier tests sont exclusivement réservés à PostgreSQL local.

Cette transaction crée cinq tables privées et deux points d’entrée pour lire et modifier ses dossiers. Elle adapte la visibilité des offres, l’édition d’une annonce privée, le retrait des signets et la purge. Elle ne supprime aucune annonce à l’installation, ne démarre aucun service de collecte et ne crée aucun exemple. Si l’éditeur avertit de modifications potentiellement sensibles, vérifier le projet et le fichier avant de continuer. En cas d’erreur, conserver uniquement le message et la ligne, sans identifiants ni clé.

Rouvrir RoLeap et choisir **Candidatures**. Si l’écran était déjà ouvert, toucher **Actualiser**. Une liste vide est normale au premier démarrage. Un message d’indisponibilité signifie que la lecture n’a pas abouti.

## Essais sur le Pixel 8

Utiliser seulement des démarches que vous souhaitez réellement conserver. Ne déclarer que des actions réellement effectuées. Les cas de double confirmation, de refus et de changement de compte sont couverts par les tests locaux.

| Parcours | Ce qu’il faut vérifier |
| --- | --- |
| **Mes ajouts → annonce → Préparer ma candidature** | La consultation et le signet seuls ne créent aucun dossier. Ajouter une pièce, la cocher puis rouvrir l’annonce. « Voir ma candidature » retrouve le même dossier. |
| **Candidatures → Démarches** | Définir les étapes obligatoires avant le premier dépôt. Une étape à vérifier reste ouverte. Un dépôt réel sur deux donne « Envoi partiel ». Le dernier donne « Envoyée ». Les démarches facultatives restent indépendantes. |
| **Ajouter → Suivre une candidature** | Commencer un dossier sans annonce ou reprendre un dossier existant. La date du dépôt peut être un jour, un mois, une année ou rester inconnue. Une ressemblance propose de reprendre ou de lier une tentative. La saisie rapide garde à l’écran les lignes à vérifier pendant l’enregistrement des autres. |
| **Ma candidature → Historique → Archives** | Vérifier les dates, corriger une activité si nécessaire, puis archiver et restaurer. Fermer et rouvrir l’application. Le statut, les étapes et l’historique persistent. Retirer un favori conserve la fiche liée. |

**Sans réponse** se propose après le délai en jours choisi dans **Prochaine action**, calculé depuis une date exacte de dépôt. Confirmer ce statut reste facultatif. Une invitation tardive et un nouvel entretien s’ajoutent à l’historique. Pour déplacer un entretien, corriger la ligne d’origine. Les rendez-vous sont exprimés à l’heure de Bamako (GMT). Les notifications et rappels relèvent de l’étape 7.

Les notes sont synchronisées. La preuve facultative est une copie locale JPEG ou PNG de 8 Mio maximum, rangée par compte et par démarche hors sauvegarde automatique. La copie est indépendante de la confirmation. Son retrait ne supprime pas l’original. Un autre appareil ne la récupère pas. Aucun message ni dossier n’est envoyé à un organisme.

## Vérifications locales

- Les [tests Flutter](../test/applications_test.dart) couvrent notamment les dates imprécises, la sélection du compte, les appels simulés, le retrait des favoris, le parcours depuis une fiche, le suivi manuel, le tri, les archives, la confirmation d’une décision et le stockage local avec un sélecteur simulé.
- Les [tests SQL](../supabase/tests/applications.sql) sont transactionnels et annulés à la fin. Ils requièrent une base jetable sur 127.0.0.1 dont le nom commence par test_, les rôles anon et authenticated, Auth simulé et les migrations dans l’ordre. Ils contrôlent les droits directs, les sessions révoquées, les liens entre comptes ou dossiers, les versions, le rejeu d’opérations et le calcul des obligations.
- Semgrep a couvert 55 fichiers avec les règles générales et de secrets. Aucun signalement sur les fichiers examinés. Les règles SQL injection et MindedSecurity n’ont couvert aucun fichier. Les règles Kotlin, Swift, federicodotta et akabe1 ont chacune examiné un fichier. La vérification des permissions repose aussi sur PostgreSQL local. Les six familles de règles d’insecure-defaults ont été parcourues localement, son moteur de workflow étant indisponible. Les correspondances de cryptographie étaient le mot français « des ».
- La [vérification des images](../lib/features/applications/presentation/local_proof.dart#L13) limite les deux dimensions avant décodage. Un redimensionnement fondé uniquement sur la largeur pouvait consommer trop de mémoire avec une image très haute. La recherche des variantes a identifié le décodage de contrôle et l’aperçu, tous deux bornés. La troisième occurrence de largeur imposée concerne une ressource intégrée à l’accueil. Risque local de disponibilité, sans autre entrée de fichier identifiée. Le test des dimensions couvre les extrêmes et le seuil de 40 millions de pixels.
- Les sélecteurs natifs restent à essayer sur appareil. La compilation iOS nécessite macOS. La signature Android de diffusion doit être configurée avant publication.

## Relecture de l’interface et des animations

| Avant | Après | Raison |
| --- | --- | --- |
| Trois boutons de liste indépendants | [Sélection groupée](../lib/features/applications/presentation/application_list.dart#L233) avec changement immédiat | Les passages fréquents entre les trois listes restent directs. |
| Cercle de progression à côté du titre en texte agrandi | [Progression écrite sous le statut](../lib/features/applications/presentation/application_list.dart#L72) sur les écrans étroits | Le titre dispose de toute la largeur. |

**Avis favorable sur les animations.** Les [pages](../lib/features/opportunities/presentation/offer_widgets.dart#L10) s’affichent immédiatement. Les [panneaux de choix](../lib/shared/widgets/member_widgets.dart#L270) conservent les durées de 220 ms à l’ouverture et 160 ms à la fermeture. Le réglage de réduction des animations désactive ce mouvement. Aucune animation décorative n’a été ajoutée.
