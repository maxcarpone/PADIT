[English](CHANGELOG.md) | **Français**

# Journal des modifications — PADIT Community 1.8.3 RC1

Ce document présente les évolutions depuis WAPT Community 1.8.2.7393 (`75a5de09`). Il décrit les fonctionnalités et corrections de la RC1, et distingue les travaux historiques ou expérimentaux qui ne font pas partie des livrables.

- Binaires de référence pour la RC1 **1.8.3.7812** (`release/1.8.3`, `407c3682`).
- Jalon précédent `1.8.3.7808` (`790f3933`). Le correctif `fd1c3b2b` initialise les répertoires de sauvegarde et préserve les paquets machines lors de la migration.
- Périmètre : serveur Debian 12 amd64 et agent/console Windows x86 (y compris les systèmes x64 testés).
- Historique : [416 commits recensés](https://github.com/maxcarpone/PADIT/compare/75a5de09...fd1c3b2b), comprenant également des travaux intermédiaires, des fusions et de la documentation.

Les liens de référence pointent vers des commits fixes. Les anciens jalons ne constituent pas une qualification de la version finale.

## Évolutions depuis 7808

- `c87522a1` préserve PythonWin avec la gestion conditionnelle de VC9 x86. La signature Authenticode est facultative sur les parcours qui le permettent. La signature des paquets WAPT reste distincte.
- Le même commit intègre le port Windows de dmidecode adapté par PADIT à partir de [GLPI](https://github.com/glpi-project/dmidecode), base mingw32 3.7, révision `547034108c8f7bd3935b860d8939282c04735a5a`.
- Le gestionnaire TLS natif Pascal utilise OpenSSL 3.5.9 depuis `777de952`. Il remplace le transport TLS historique d’Indy qui dépendait d’OpenSSL 1.0.2. Indy assure toujours la couche HTTP. Le défaut de vérification HTTPS observé en 7808 est corrigé.
- Le correctif `407c3682` normalise le chemin du certificat HTTPS embarqué sous `{app}\ssl\server` lors du contrôle de l’inventaire de l’agent. L’empreinte attendue du code Inno reste inchangée.

## Principales évolutions

- Modernisation du serveur pour Debian 12 et du runtime Windows, avec OpenSSL 3.5.9 et maintien temporaire de Python 2.7.18.
- Migration de la console vers Lazarus 4.8 / FPC 3.2.2 et nombreuses corrections d’ergonomie.
- Génération de paquets de transition depuis le menu Outils, migration au prochain démarrage naturel et suivi par colonne Transition et filtre Non migré / Migré / Natif.
- Sauvegarde et restauration du serveur historique Debian 10 vers Debian 12, y compris les paquets machines et les affectations.
- Correction de la reconnexion Socket.IO et de la gestion des connexions PostgreSQL.
- Modernisation des constructeurs, signature des livrables et remédiation des dépendances.

## Console Windows, grilles et interfaces

### Console Community

Compilation Community sans unités Enterprise, restauration du fork SOGrid compatible WAPT et extension du chargement des jeux de données en lecture seule. Dépendances Lazarus corrigées.

Références : [3882380d](https://github.com/maxcarpone/PADIT/commit/3882380d) [0ea123e0](https://github.com/maxcarpone/PADIT/commit/0ea123e0) [06f71f28](https://github.com/maxcarpone/PADIT/commit/06f71f28) [895cb759](https://github.com/maxcarpone/PADIT/commit/895cb759) ; Historique §4–5 et 17 ; SOGrid `e2fa563`/`540d181`.

### Préférences Community

Masquage des préférences Enterprise selon l’édition et réglage des valeurs par défaut de la colonne WUA. On distingue les préférences persistées de l’affichage initial.

Références : [a0ce8f4f](https://github.com/maxcarpone/PADIT/commit/a0ce8f4f) [285509ee](https://github.com/maxcarpone/PADIT/commit/285509ee) ; checkpoint W33/RC2.

### SOGrid / compatibilité

Accesseurs d’interfaces FPC 3.2.2 et création à la demande des handles de menus Win32 pour corriger les exceptions sur les menus contextuels. Rétablissement de la traduction des légendes de colonnes.

Références : [df53a3ae](https://github.com/maxcarpone/PADIT/commit/df53a3ae) [c28936d4](https://github.com/maxcarpone/PADIT/commit/c28936d4) [d58cb63f](https://github.com/maxcarpone/PADIT/commit/d58cb63f) ; SOGrid `04490d7`, `64cb5e3`, `e65c40f`.

### Grille hôtes

Rétablissement de la sélection et du focus après actualisation. À l’initialisation, l’affichage par défaut inclut Adresse MAC. Le chargement des préférences enregistrées est conservé. Aucune modification de la collecte MAC.

Références : [e79b928e](https://github.com/maxcarpone/PADIT/commit/e79b928e) [790f3933](https://github.com/maxcarpone/PADIT/commit/790f3933) ; W109-333.

### Colonne Transition

Intégration dans la disposition, migration ciblée des anciennes dispositions, filtre à boutons Non migré / Migré / Natif indépendant de la joignabilité et possibilité de redimensionner la colonne par la poignée native de SOGrid. Les largeurs restent gérées par la persistance habituelle de la grille.

Références : [96e14617](https://github.com/maxcarpone/PADIT/commit/96e14617) [d406a388](https://github.com/maxcarpone/PADIT/commit/d406a388) [2d0c3eb7](https://github.com/maxcarpone/PADIT/commit/2d0c3eb7) [790f3933](https://github.com/maxcarpone/PADIT/commit/790f3933) ; W109-157, W109-333.

### Grilles éditables

Restauration du menu Coller et de Ctrl+V pour les grilles à callback, dont les dépendances et conflits de l’éditeur de groupes. Ctrl+Suppr appelle les actions spécifiques de retrait. La suppression générique de lignes reste écartée.

Références : [2eb476de](https://github.com/maxcarpone/PADIT/commit/2eb476de) ; SOGrid `2ac5f19` ; W109-88B14, poste de qualification PASS.

### Export CSV SOGrid

Entêtes et valeurs entre guillemets, doublement des guillemets internes, valeurs absentes/nulles/vides prises en charge. La tabulation et UTF-8 sont conservés.

Références : [018ac74b](https://github.com/maxcarpone/PADIT/commit/018ac74b) ; SOGrid `aa58bda` ; W109-88C, poste de qualification et ONLYOFFICE.

### Saisie littérale SOGrid

Le constructeur de chaîne conserve guillemets, barres obliques inverses et Unicode sans réinterprétation JSON lors de la saisie. Enregistrement et réouverture qualifiés sur un poste de qualification.

Références : [83b29296](https://github.com/maxcarpone/PADIT/commit/83b29296) ; SOGrid `c65abdf` ; W109-88D.

### Mode avancé

Découplage entre la demande de bascule et la mise à jour des contrôles. Synchronisation de la case sans réentrée, état global persistant et revue du comportement de l’éditeur. Déclaration Pascal corrigée et compilation du projet réel après l’échec 7804.

Références : [92aef579](https://github.com/maxcarpone/PADIT/commit/92aef579) [69ecb87d](https://github.com/maxcarpone/PADIT/commit/69ecb87d) ; W109-307D, W109-313A.

### Génération depuis Outils

Commande « Outils → Générer un paquet de transition… » pour préparer un paquet signé à importer dans le dépôt historique via la console WAPT Community 1.8.2, icône et progression, passage des arguments nommés Pascal/Python, gestion de l’interruption, sortie locale et message Python exploitable dans la boîte de dialogue.

Références : [2d0c3eb7](https://github.com/maxcarpone/PADIT/commit/2d0c3eb7) [ebedc9af](https://github.com/maxcarpone/PADIT/commit/ebedc9af) [946e0d01](https://github.com/maxcarpone/PADIT/commit/946e0d01) [8cd2299c](https://github.com/maxcarpone/PADIT/commit/8cd2299c) [92aef579](https://github.com/maxcarpone/PADIT/commit/92aef579) ; checkpoint W109-163C/169A/175C.

### Traductions et ergonomie

Libellés d’authentification, préférences, titres et dialogues, liens de téléchargement, À propos, icônes et logo Self Service adaptés. Côté serveur, catalogue polonais non traduit retiré et français mis à jour. Les catalogues Windows sont traités séparément.

Références : [5aeeb8b5](https://github.com/maxcarpone/PADIT/commit/5aeeb8b5) [40899442](https://github.com/maxcarpone/PADIT/commit/40899442) [654ac501](https://github.com/maxcarpone/PADIT/commit/654ac501) [401ff5f3](https://github.com/maxcarpone/PADIT/commit/401ff5f3) [c9082f81](https://github.com/maxcarpone/PADIT/commit/c9082f81) ; W109-163C.

### Self Service et waptexit

Adaptation du changement de langue aux nouvelles bibliothèques Lazarus, ajustement des dimensions, des logos et de l’À propos et mise à jour de la traduction française de waptexit.

Références : [4dc0207d](https://github.com/maxcarpone/PADIT/commit/4dc0207d) [401ff5f3](https://github.com/maxcarpone/PADIT/commit/401ff5f3) [dd8a99fb](https://github.com/maxcarpone/PADIT/commit/dd8a99fb) [74bfc5ef](https://github.com/maxcarpone/PADIT/commit/74bfc5ef).

### Windows et portabilité

Détection de l’édition, de la version commerciale et du build de Windows 10/11 dans keyfinder. API Windows Unicode pour la version d’exécutable et libellés Unicode pour l’état des interfaces réseau. Remplacement de l’API obsolète SQLiteLibraryName.

Références : [d8a40179](https://github.com/maxcarpone/PADIT/commit/d8a40179) [5dae2abc](https://github.com/maxcarpone/PADIT/commit/5dae2abc) [7dc08e80](https://github.com/maxcarpone/PADIT/commit/7dc08e80) [11554bb2](https://github.com/maxcarpone/PADIT/commit/11554bb2).


## Agent Windows, communications et installation

### Socket.IO Windows

Retour à l’attente, au heartbeat, à la fermeture et à la reconnexion natifs du client socketIO-client-2. Jeton renouvelé à l’ouverture, acceptation du namespace vérifiée, accusés refusés après changement de session, sorties filtrées, pool de workers unique et vérification des commandes signées conservés.

Références : [4b703bc3](https://github.com/maxcarpone/PADIT/commit/4b703bc3) [790f3933](https://github.com/maxcarpone/PADIT/commit/790f3933) ; W109-334A/B ; tests/test_socketio_reconnect.py.

### Journalisation et service

Les étapes Socket.IO retenues sont journalisées sans charge utile, URL sensible ou jeton. L’observation W109-334C sur loglevel=info relève d’un contrôle distinct. Les chemins de tâches, d’inventaire HTTP et de présence WebSocket sont différenciés.

Références : [790f3933](https://github.com/maxcarpone/PADIT/commit/790f3933) ; W109-334C ; waptservice/service.py et waptservice/waptservice_socketio.py.

### Installateur Community

Migration Inno Setup vers 7.1.1 x64 côté compilateur pour des livrables Windows x86, réduction de l’outillage embarqué, correction des messages et conservation d’AppId/historique d’installation. L’installateur classique remplace les processus et fichiers au moyen des mécanismes Inno.

Références : [15042999](https://github.com/maxcarpone/PADIT/commit/15042999) [d2cbbff3](https://github.com/maxcarpone/PADIT/commit/d2cbbff3) [96e14617](https://github.com/maxcarpone/PADIT/commit/96e14617) [70ad7903](https://github.com/maxcarpone/PADIT/commit/70ad7903) ; waptsetup/wapt.iss.

### Raccourcis Startup

Création des raccourcis PADIT par Inno et suppression ciblée des deux anciens raccourcis WAPT tray et session-setup lors d’une installation par-dessus WAPT. La règle s’applique aussi au parcours classique.

Références : [1b39904e](https://github.com/maxcarpone/PADIT/commit/1b39904e) [9ca15cec](https://github.com/maxcarpone/PADIT/commit/9ca15cec) ; W109-303B ; waptsetup/wapt.iss.

### VC9 x86

Le programme d’installation 7812 détecte si le runtime Microsoft Visual C++ 2008 x86 (VC9) est nécessaire. Le redistribuable n’est pas embarqué. Si le prérequis manque, prévoir un accès réseau à Microsoft pour télécharger directement KB2538243. Le programme vérifie le SHA256 avant l’installation silencieuse du composant. Retrait ciblé à la mise à niveau des trois anciennes DLL CRT privées et de leur manifeste. Distinction Inno entre redémarrage préalable et installation réussie qui requiert un redémarrage.

Références : [92aef579](https://github.com/maxcarpone/PADIT/commit/92aef579) ; W109-309B, W109-310B ; W109-310B-QUALIFICATION.md. Évolution [c87522a1](https://github.com/maxcarpone/PADIT/commit/c87522a1).

### OpenSSL natif Windows

CPython 2.7.18 x86 conservé. OpenSSL privé 3.5.9, reconstruction des modules SSL/hashlib et de cryptography, contrôle des bibliothèques appariées, retours X.509 natifs et sélection correcte des DLL lors de la génération d’agent dynamique.

Références : [9e7b5787](https://github.com/maxcarpone/PADIT/commit/9e7b5787) [69b81f61](https://github.com/maxcarpone/PADIT/commit/69b81f61) [5ee16327](https://github.com/maxcarpone/PADIT/commit/5ee16327) [837b772c](https://github.com/maxcarpone/PADIT/commit/837b772c) ; H66–H71.

### Python applicatif

Export depuis le commit produit des scripts et ressources qui recouvrent le runtime réutilisé. Retrait du bytecode applicatif hérité. Empêche notamment la disparition de confirm-padit-upgrade et la livraison d’anciens common.py/wapt-get.py.

Références : [0eb3d1e0](https://github.com/maxcarpone/PADIT/commit/0eb3d1e0) [9ca15cec](https://github.com/maxcarpone/PADIT/commit/9ca15cec) ; W109-303A ; tools/03-build-windows-product.ps1.

### Confirmation locale

FileVersion lue sur wapt-get.exe via les helpers natifs Windows, traitement d’une réponse JSON locale vide et sortie/code retour de confirmation consignés dans le journal.

Références : [9ca15cec](https://github.com/maxcarpone/PADIT/commit/9ca15cec) ; W109-303A ; wapt-get.py et wapttransition/transitionstate.pas.

### Web local agent

Rebranding des pages de statut et de self-service, traduction des messages, conservation des chemins techniques WAPT et compatibilité avec les outils historiques.

Références : [7904515b](https://github.com/maxcarpone/PADIT/commit/7904515b) [7fe66e4a](https://github.com/maxcarpone/PADIT/commit/7fe66e4a) [502419d0](https://github.com/maxcarpone/PADIT/commit/502419d0) ; waptservice/templates.


## Transition entre serveurs et publication d’agent

### Générateur de transition

Construit et signe un paquet WAPT depuis les entrées du dépôt cible. Préparation sur disque local, validation, interruption coopérative et export du fichier final ; compatibilité avec le paquet traité par WAPT Community 1.8.2.7393.

Références : [f8bbc128](https://github.com/maxcarpone/PADIT/commit/f8bbc128) [803e272d](https://github.com/maxcarpone/PADIT/commit/803e272d) [2d0c3eb7](https://github.com/maxcarpone/PADIT/commit/2d0c3eb7) [aecbf070](https://github.com/maxcarpone/PADIT/commit/aecbf070) [8cd2299c](https://github.com/maxcarpone/PADIT/commit/8cd2299c) ; checkpoint W109-163C, 175C, 177, 181, 217.

### Authentification et HTTPS

Authentification native du paquet WAPT, contrôle des entrées/empreintes et du programme de transition, vérification de signature de l’installateur sur le parcours configuré. Contrôles HTTPS et chemins Unicode, réutilisation de certificats de dépôt et réglages natifs approuvés. Commandes privilégiées du moteur réservées au contexte approprié.

Références : [82e81335](https://github.com/maxcarpone/PADIT/commit/82e81335) [ebb8edb6](https://github.com/maxcarpone/PADIT/commit/ebb8edb6) [f23e824e](https://github.com/maxcarpone/PADIT/commit/f23e824e) [946e0d01](https://github.com/maxcarpone/PADIT/commit/946e0d01) [70a9abc8](https://github.com/maxcarpone/PADIT/commit/70a9abc8) [70ad7903](https://github.com/maxcarpone/PADIT/commit/70ad7903) ; W109-179B/189/190/196/198F/237A.

### Moteur simplifié RC1

Installation silencieuse Inno classique au prochain démarrage naturel, via une seule tâche ONSTART sous SYSTEM, verrou d’exécution et trois tentatives maximales. Startup, waptexit et GPO ne pilotent plus la transition. Le GUID de démarrage a été retiré du critère de décision. Le prototype USER32 1074, la sauvegarde intégrale et le rollback automatique sont sortis du parcours.

Références : [70ad7903](https://github.com/maxcarpone/PADIT/commit/70ad7903) [19d25f05](https://github.com/maxcarpone/PADIT/commit/19d25f05) ; W109-291A/B et 297A.

### Conservation locale

Conservation de l’identité et du mode d’identification, clés/certificats, configuration effective, SQLite et données nécessaires. Paramètres du serveur cible appliqués avant remise en service. Les reprises privilégient la poursuite de l’enregistrement lorsque Inno a déjà réussi.

Références : [70ad7903](https://github.com/maxcarpone/PADIT/commit/70ad7903) [9ca15cec](https://github.com/maxcarpone/PADIT/commit/9ca15cec) ; W109-291B/303A ; transitionstate.pas.

### Concurrence et report

Détecte une tâche fullwaptupgrade pertinente ou un processus historique encore actif. Report sans consommer une tentative dans ce cas. Le redémarrage préalable Inno confirmé fait l’objet d’un report distinct et d’un compteur de garde ; les échecs réels et l’épuisement des reprises sont journalisés et conservent les données utiles.

Références : [78eb7bd8](https://github.com/maxcarpone/PADIT/commit/78eb7bd8) [560bce2d](https://github.com/maxcarpone/PADIT/commit/560bce2d) [70ad7903](https://github.com/maxcarpone/PADIT/commit/70ad7903) [92aef579](https://github.com/maxcarpone/PADIT/commit/92aef579) ; W109-283B/286D/310B.

### Enregistrement et affichage

Validation de l’arrivée effective sur le serveur cible, confirmation liée à l’identité, provenance conservée dans le document de l’hôte et inventaire ordinaire compatible. Distinction hôtes historiques non migrés, migrés et natifs dans le classement et la grille.

Références : [2d8a0647](https://github.com/maxcarpone/PADIT/commit/2d8a0647) [c45e607c](https://github.com/maxcarpone/PADIT/commit/c45e607c) [d406a388](https://github.com/maxcarpone/PADIT/commit/d406a388) [70ad7903](https://github.com/maxcarpone/PADIT/commit/70ad7903) [9ca15cec](https://github.com/maxcarpone/PADIT/commit/9ca15cec) ; waptserver/transition.py ; checkpoint W109-149/157B.

### Inventaire Inno et agent publiable

La recette effective est analysée pour produire et lier l’inventaire à l’agent. Directives Startup PADIT/WAPT reconnues. En cas de refus, la génération publiable s’arrête avec le motif Python ; une paire EXE/JSON incohérente, absente ou sans marqueur est refusée.

Références : [9ca15cec](https://github.com/maxcarpone/PADIT/commit/9ca15cec) [92aef579](https://github.com/maxcarpone/PADIT/commit/92aef579) ; W109-307C/E ; tests/test_transition_inno.py.

### Publication groupée

Endpoint historique /upload_waptsetup pour la paire EXE/JSON, vérification préalable, dépôt par générations SHA256, lien courant commuté atomiquement sous verrou, téléchargement de la génération épinglée et maintien des URL historiques. Rétention bornée par fenêtre de 24 h et maximum de huit générations, avec refus explicite si saturée.

Références : [92aef579](https://github.com/maxcarpone/PADIT/commit/92aef579) [8a26f229](https://github.com/maxcarpone/PADIT/commit/8a26f229) ; waptserver/agent_publication.py et wapt.nginxconfig.template ; W109-310B.

### Signature historique

Le correctif 7807 retire le contrôle serveur Authenticode supplémentaire et ses paramètres, après le jalon de diagnostic de chaîne CA. Publication atomique, cohérence EXE/JSON, signature WAPT choisie en console et contrôles du moteur conservés.

Références : [9eee38f9](https://github.com/maxcarpone/PADIT/commit/9eee38f9) [8a26f229](https://github.com/maxcarpone/PADIT/commit/8a26f229) ; W109-317A puis W109-323A.


## Serveur Debian, restauration et fonctionnement

### Paquet serveur autonome

Constructeurs Python 2 pour Buster, Bullseye et Bookworm ; séparation outillage et runtime, installation fraîche et montée de version. Binaires et paquets conservant l’interopérabilité WAPT. Version produit et version de base 1.8.3.0 introduites avec contrôle de la migration de schéma.

Références : [907d4e78](https://github.com/maxcarpone/PADIT/commit/907d4e78) [5da9f66b](https://github.com/maxcarpone/PADIT/commit/5da9f66b) [2377932b](https://github.com/maxcarpone/PADIT/commit/2377932b) [39c5e06c](https://github.com/maxcarpone/PADIT/commit/39c5e06c) [503d2cf3](https://github.com/maxcarpone/PADIT/commit/503d2cf3) [19787fcd](https://github.com/maxcarpone/PADIT/commit/19787fcd) [9e3678ba](https://github.com/maxcarpone/PADIT/commit/9e3678ba) ; Historique §21–26.

### Migration Buster contrôlée (jalons historiques)

Précontrôle, sauvegarde vérifiée, métadonnées et paquets appariés, préservation de waptserver.ini et contrôles après mise à niveau. Pilotes historiques sur clone Buster, y compris client 7393.

Références : [88170eee](https://github.com/maxcarpone/PADIT/commit/88170eee) [48894c48](https://github.com/maxcarpone/PADIT/commit/48894c48) [cc96ac9f](https://github.com/maxcarpone/PADIT/commit/cc96ac9f) [85a5bee5](https://github.com/maxcarpone/PADIT/commit/85a5bee5) [e2b65b26](https://github.com/maxcarpone/PADIT/commit/e2b65b26) ; WAPT_BUSTER_RELEASE.md.

### DR PostgreSQL et identité

Sauvegarde/restauration à étapes, vérification du manifeste et du dump PostgreSQL, restauration logique, sauvegarde de sécurité de la cible, contrôle de TLS et des services. Conservation sélective de l’identité historique avec certificat, clé TLS et Nginx de la cible préservés selon la procédure.

Références : [226b2cc1](https://github.com/maxcarpone/PADIT/commit/226b2cc1) [faf4335b](https://github.com/maxcarpone/PADIT/commit/faf4335b) [c7f98b36](https://github.com/maxcarpone/PADIT/commit/c7f98b36) [cbc158fc](https://github.com/maxcarpone/PADIT/commit/cbc158fc) [74bbf2ae](https://github.com/maxcarpone/PADIT/commit/74bbf2ae) [bb05f691](https://github.com/maxcarpone/PADIT/commit/bb05f691) [50246dd1](https://github.com/maxcarpone/PADIT/commit/50246dd1) [2a0a424f](https://github.com/maxcarpone/PADIT/commit/2a0a424f) ; WAPT_DR_DEBIAN10.md.

### DR dépôt et transport

Sauvegardes Debian 10/11/12, récupération SSH/SCP --fetch, répertoire --work-dir, chemins privés et contrôles espace/empreintes. Préparation du dépôt avant PostgreSQL, échange atomique sur ext4, ancienne copie conservée. Exclusion de l’agent généré historique, préservation des artefacts PADIT de la cible.

Références : [38f6e315](https://github.com/maxcarpone/PADIT/commit/38f6e315) [7728bda8](https://github.com/maxcarpone/PADIT/commit/7728bda8) [fd8362e4](https://github.com/maxcarpone/PADIT/commit/fd8362e4) [060f360d](https://github.com/maxcarpone/PADIT/commit/060f360d) [96f590ed](https://github.com/maxcarpone/PADIT/commit/96f590ed) ; W109-116/121R/122.

### DR v7808 scripts

Crée le répertoire de sauvegarde avec droits restrictifs avant df, gère les erreurs explicites et rend obligatoire la couverture de wapt-host pour les nouvelles sauvegardes. Inclut fichiers, signatures, index éventuel, droits et validation. `backup-no-repository` laisse de côté le dépôt principal et conserve les paquets machines. Les modes `--check` et `--restore` refusent les archives sans dépôt machines.

Références : [fd1c3b2b](https://github.com/maxcarpone/PADIT/commit/fd1c3b2b) ; W109-338/338B ; tools/waptserver-backup.sh et tools/waptserver-restore.sh.

### Dépôts Community

Périmètre retenu wapt et wapt-host. Sur la base historique étudiée, les groupes sont représentés par les paquets déjà restaurés, et le dépôt wapt-group était vide. waptwua, waptdev et wapt-diff-repos hors périmètre.

Références : W109-338B ; WAPT_DR_DEBIAN10.md à [fd1c3b2b](https://github.com/maxcarpone/PADIT/commit/fd1c3b2b).

### Robustesse PostgreSQL

Libération correcte de connexions, diagnostic Unicode des exceptions, nettoyage des caractères NUL dans les inventaires et correction de RIGHT OUTER JOIN pour Peewee. Préservation de la propriété de /var/www.

Références : [c92ce270](https://github.com/maxcarpone/PADIT/commit/c92ce270) [7538c6a9](https://github.com/maxcarpone/PADIT/commit/7538c6a9) [bce41f7f](https://github.com/maxcarpone/PADIT/commit/bce41f7f) ; tests/test_waptserver_db_cleanup.py et tests/test_waptserver_inventory_nuls.py.

### Portail serveur

Page d’accueil, badge et lien de téléchargement, bouton de langue avec redirection relative compatible HTTPS, métadonnées de la racine publique, conservation de la confiance en DR. Lecture PE optimisée pour éviter le coût de la page d’accueil.

Références : [17868311](https://github.com/maxcarpone/PADIT/commit/17868311) [fe42ac48](https://github.com/maxcarpone/PADIT/commit/fe42ac48) [ff5d62d8](https://github.com/maxcarpone/PADIT/commit/ff5d62d8) [d80d1c12](https://github.com/maxcarpone/PADIT/commit/d80d1c12) [05c60ccc](https://github.com/maxcarpone/PADIT/commit/05c60ccc) [3440d485](https://github.com/maxcarpone/PADIT/commit/3440d485) [0e30c59e](https://github.com/maxcarpone/PADIT/commit/0e30c59e) [a4b869ad](https://github.com/maxcarpone/PADIT/commit/a4b869ad) [666af59e](https://github.com/maxcarpone/PADIT/commit/666af59e) [953660ab](https://github.com/maxcarpone/PADIT/commit/953660ab) [50800ba5](https://github.com/maxcarpone/PADIT/commit/50800ba5).

### Piles et dépendances serveur

Mises à jour compatibles Python 2 M01–M10 (Flask-Babel, Click, WTForms, pefile, Huey, LDAP, MarkupSafe, Peewee, entre autres), tests consolidés, hardening et OpenSSL 3.5.9 privé portable installé dans le runtime Bookworm.

Références : [14da06e8](https://github.com/maxcarpone/PADIT/commit/14da06e8) [de33ed9f](https://github.com/maxcarpone/PADIT/commit/de33ed9f) [adf886e6](https://github.com/maxcarpone/PADIT/commit/adf886e6) [56ce18b2](https://github.com/maxcarpone/PADIT/commit/56ce18b2) [5d7708fb](https://github.com/maxcarpone/PADIT/commit/5d7708fb) [f259d703](https://github.com/maxcarpone/PADIT/commit/f259d703) [97016d17](https://github.com/maxcarpone/PADIT/commit/97016d17) [23ed37e5](https://github.com/maxcarpone/PADIT/commit/23ed37e5) [eca7dc02](https://github.com/maxcarpone/PADIT/commit/eca7dc02) [5d1a7250](https://github.com/maxcarpone/PADIT/commit/5d1a7250) [227805c6](https://github.com/maxcarpone/PADIT/commit/227805c6) [c2278fa5](https://github.com/maxcarpone/PADIT/commit/c2278fa5).

### Agent Unix pilote (hors RC1)

Constructeur autonome, validation isolée Python 2 et rétroportages, paquet Debian pilote, bibliothèques natives portables et paquet H73 avec OpenSSL privé 3.5.9. Périmètre de validation distinct du produit serveur et de l’agent Windows.

Références : [27d530cc](https://github.com/maxcarpone/PADIT/commit/27d530cc) [7b652210](https://github.com/maxcarpone/PADIT/commit/7b652210) [2080c518](https://github.com/maxcarpone/PADIT/commit/2080c518) [f9d3c4f1](https://github.com/maxcarpone/PADIT/commit/f9d3c4f1) [42b3bdc5](https://github.com/maxcarpone/PADIT/commit/42b3bdc5) [337863c6](https://github.com/maxcarpone/PADIT/commit/337863c6) ; checkpoint H73/H74.


## Rebranding, construction et signature

### Identité produit

WAPT modernisé sous la marque PADIT, ressources visuelles, barre d’état et tray, assistant Inno, métadonnées PE et ressources Lazarus, titres et noms publics Debian. Chemins techniques WAPT conservés lorsqu’ils assurent la compatibilité.

Références : [7ba59c35](https://github.com/maxcarpone/PADIT/commit/7ba59c35) [fc09cd62](https://github.com/maxcarpone/PADIT/commit/fc09cd62) [f60f90d7](https://github.com/maxcarpone/PADIT/commit/f60f90d7) [8f7d2ece](https://github.com/maxcarpone/PADIT/commit/8f7d2ece) [4b6461c3](https://github.com/maxcarpone/PADIT/commit/4b6461c3) [7e8921dc](https://github.com/maxcarpone/PADIT/commit/7e8921dc) [654a3a30](https://github.com/maxcarpone/PADIT/commit/654a3a30) [6876dddf](https://github.com/maxcarpone/PADIT/commit/6876dddf) [7904515b](https://github.com/maxcarpone/PADIT/commit/7904515b) [3d63a2b0](https://github.com/maxcarpone/PADIT/commit/3d63a2b0) [c9355052](https://github.com/maxcarpone/PADIT/commit/c9355052) [9e3678ba](https://github.com/maxcarpone/PADIT/commit/9e3678ba).

### Mise en forme et compatibilité des ressources

Icônes adaptées à Lazarus historique puis renouvelées, détails du setup, logo, marge de pied de page, traduction et mise à jour des liens GitHub. Mise à jour du préambule de licence et du README.

Références : [05965bb2](https://github.com/maxcarpone/PADIT/commit/05965bb2) [4abe0725](https://github.com/maxcarpone/PADIT/commit/4abe0725) [f21c6223](https://github.com/maxcarpone/PADIT/commit/f21c6223) [93fe7fc0](https://github.com/maxcarpone/PADIT/commit/93fe7fc0) [e49878a3](https://github.com/maxcarpone/PADIT/commit/e49878a3) [33123c07](https://github.com/maxcarpone/PADIT/commit/33123c07).

### Indépendance Community

Suppression des dépôts de modèles et dépendances de service implicites de l’amont, forks Community et révisions épinglées. Ajout des paquets Lazarus dans un profil isolé, et chargement des seuls sous-modules Community nécessaires dans le constructeur produit.

Références : [9cc639f8](https://github.com/maxcarpone/PADIT/commit/9cc639f8) [2ee19e47](https://github.com/maxcarpone/PADIT/commit/2ee19e47) [a5e88dfd](https://github.com/maxcarpone/PADIT/commit/a5e88dfd) [1a3d18af](https://github.com/maxcarpone/PADIT/commit/1a3d18af) [f7c2e592](https://github.com/maxcarpone/PADIT/commit/f7c2e592) [e3a7f881](https://github.com/maxcarpone/PADIT/commit/e3a7f881) ; Historique §45.

### Outillage Windows

Lazarus 4.8/FPC 3.2.2 Win32, Git 2.56.1, MSVC 2022 x86, SDK et SignTool contrôlés, Perl/NASM portables. Configuration des outils, diagnostics temps réel, répertoire de projet, reprises de builds et detached HEAD gérés.

Références : [3e2cdef0](https://github.com/maxcarpone/PADIT/commit/3e2cdef0) [85335c2d](https://github.com/maxcarpone/PADIT/commit/85335c2d) [04f054a2](https://github.com/maxcarpone/PADIT/commit/04f054a2) [9ad9cba8](https://github.com/maxcarpone/PADIT/commit/9ad9cba8) [665f1213](https://github.com/maxcarpone/PADIT/commit/665f1213) [b5764e15](https://github.com/maxcarpone/PADIT/commit/b5764e15) [3fd17044](https://github.com/maxcarpone/PADIT/commit/3fd17044) [30cc4997](https://github.com/maxcarpone/PADIT/commit/30cc4997) [0dd1b060](https://github.com/maxcarpone/PADIT/commit/0dd1b060).

### Chaîne reproductible

Trois constructeurs indépendants 01/02/03 et séparation entre kit, outils, runtime et produit. Sources de construction verrouillées et compilation native dans un espace temporaire isolé. Python de build distinct, GitPython retiré du runtime distribué et pip/paquetage contrôlés.

Références : [25ded718](https://github.com/maxcarpone/PADIT/commit/25ded718) [0e4ae528](https://github.com/maxcarpone/PADIT/commit/0e4ae528) [70139496](https://github.com/maxcarpone/PADIT/commit/70139496) [144d3af2](https://github.com/maxcarpone/PADIT/commit/144d3af2) [6040550e](https://github.com/maxcarpone/PADIT/commit/6040550e) [1f98af81](https://github.com/maxcarpone/PADIT/commit/1f98af81) [e33b0da7](https://github.com/maxcarpone/PADIT/commit/e33b0da7) [309edbdf](https://github.com/maxcarpone/PADIT/commit/309edbdf) [f66ebecf](https://github.com/maxcarpone/PADIT/commit/f66ebecf).

### Versions et diagnostics

Numéro de build naturel issu du compteur Git, génération version-full/revision.txt, lecture de version Unicode, traces des compilations, contrôles des livrables et reprise étroite de certaines exceptions d’accès transitoires de Lazarus.

Références : [2377932b](https://github.com/maxcarpone/PADIT/commit/2377932b) [128d55f8](https://github.com/maxcarpone/PADIT/commit/128d55f8) [5dae2abc](https://github.com/maxcarpone/PADIT/commit/5dae2abc) [665f1213](https://github.com/maxcarpone/PADIT/commit/665f1213) ; W109-85 ; composant build Windows.

### Authenticode et signature de paquets

Signature optionnelle des binaires et de l’installateur final, SignTool contrôlé, échec bloquant si signature attendue invalide, horodatage de l’agent. La signature de paquet WAPT et la confiance Authenticode Windows ont des rôles et des moyens distincts.

Références : [23c99510](https://github.com/maxcarpone/PADIT/commit/23c99510) [89248116](https://github.com/maxcarpone/PADIT/commit/89248116) [474d6611](https://github.com/maxcarpone/PADIT/commit/474d6611) [604c5b88](https://github.com/maxcarpone/PADIT/commit/604c5b88) [9f3737b4](https://github.com/maxcarpone/PADIT/commit/9f3737b4) [a38b4fe4](https://github.com/maxcarpone/PADIT/commit/a38b4fe4) [de9f0028](https://github.com/maxcarpone/PADIT/commit/de9f0028) [4cae1128](https://github.com/maxcarpone/PADIT/commit/4cae1128) [5d15c4d6](https://github.com/maxcarpone/PADIT/commit/5d15c4d6).

### PKI et confiance de l’éditeur

Génération et renouvellement séparés de la clé de signature Windows, export PFX de signature sans clé privée de la racine, racine publique au portail, confirmation de confiance lors d’une installation interactive, racine préservée par DR.

Références : [d4279c96](https://github.com/maxcarpone/PADIT/commit/d4279c96) [e00472bd](https://github.com/maxcarpone/PADIT/commit/e00472bd) [93bed1a9](https://github.com/maxcarpone/PADIT/commit/93bed1a9) [2b897fe6](https://github.com/maxcarpone/PADIT/commit/2b897fe6) [b2560fd2](https://github.com/maxcarpone/PADIT/commit/b2560fd2) [159d2319](https://github.com/maxcarpone/PADIT/commit/159d2319) [297a7242](https://github.com/maxcarpone/PADIT/commit/297a7242) ; WAPT_WINDOWS_SIGNING_PKI.md.

### Wake-on-LAN et compatibilité rétro

Référence waptupgrade réinitialisée après reconstruction, signatures/affectations historiques conservées selon le parcours, Wake-on-LAN testé côté application sur Bookworm. Les versions antérieures et les tests physiques restent distingués.

Références : [6591839b](https://github.com/maxcarpone/PADIT/commit/6591839b) [3682891b](https://github.com/maxcarpone/PADIT/commit/3682891b) ; Historique §16, 21, 24.


## Versions des dépendances déclarées

Comparaison historique des manifestes de 7393 et 7808. Les versionnements Python déclarés restent distincts des builds corrigés décrits dans le TSV. `—` indique une absence de déclaration dans le manifeste, y compris si un composant était auparavant installé implicitement. Les changements de classification et de version dans le manifeste font partie de la traçabilité.

### requirements-agent.txt

| Dépendance | WAPT 7393 | PADIT 7808 |
|---|---|---|
| appdirs | 1.4.3 | 1.4.4 |
| asn1crypto | 0.24.0 | 1.5.1 |
| astroid | 1.5.3 | — |
| beautifulsoup4 | 4.8.0 | 4.9.3 |
| certifi | 2021.5.30 | 2021.10.8 |
| cffi | 1.11.5 | 1.15.1 |
| click | 6.7 | 7.1.2 |
| colorama | 0.3.9 | 0.4.6 |
| configparser | 3.5.0 | 4.0.2 |
| cryptography | 2.5.0 | 3.3.2 |
| eventlet | 0.25.1 | 0.33.3 |
| flask | 1.1.1 | 1.1.4 |
| flask-login | 0.4.1 | 0.5.0 |
| future | 0.17.1 | 1.0.0 |
| gitdb | 0.6.4 | — |
| gitdb2 | 2.0.6 | — |
| gitpython | 2.1.14 | — |
| idna | 2.8; python_version <= '3.4' / 3.2; python_version > '3.5' | 2.10 |
| ipaddress | 1.0.22 | 1.0.23 |
| jinja2 | 2.10.1 | 2.11.3 |
| ldap3 | 2.7 | 2.9.1 |
| packaging | 16.8 | 20.9 |
| psutil | 3.4.2 | 6.1.1 |
| pyasn1 | — | 0.5.1 |
| pyasn1-modules | — | 0.3.0 |
| pylint | 1.7.4 | — |
| pyparsing | 2.2.0 | 2.4.7 |
| python-engineio | 3.10.0 | 3.11.2 |
| python-socketio | 4.3.1 | 4.4.0 |
| pytz | 2017.2 | 2025.2 |
| requests | 2.26.0 | 2.27.1 |
| rpyc | 4.0.2 | 4.1.5 |
| six | 1.11.0 | 1.16.0 |
| urllib3 | 1.26.7 | 1.26.20 |
| waitress | 1.4.3 | 1.4.4 |
| websocket-client | 0.56.0 | 0.59.0 |
| werkzeug | 0.16 | 1.0.1 |
| wrapt | 1.11.2  | 1.11.2 |
| wtforms | 2.1 | 2.3.3 |

### requirements-agent-windows.txt

| Dépendance | WAPT 7393 | PADIT 7808 |
|---|---|---|
| dnspython | — | 1.16.0 |
| kerberos-sspi | 0.2  | 0.2 |
| monotonic | — | 1.6 |
| plumbum | — | 1.7.2 |
| pyad | 0.5.20 | 0.6.0 |
| pywin32 | — | 228 |
| ujson | 1.35 | 2.0.3 |
| winkerberos | 0.7.0  | 0.9.1 |
| winshell | 0.6  | 0.6 |
| wmi | 1.4.9 | 1.5.1 |

### requirements-server.txt

| Dépendance | WAPT 7393 | PADIT 7808 |
|---|---|---|
| cffi | 1.11.5 | 1.15.1 |
| click | 6.7 | 7.1.2 |
| cryptography | 2.5.0 | 3.3.2 |
| eventlet | 0.25.1 | 0.33.3 |
| flask | 1.1.1 | 1.1.4 |
| flask-babel | 0.11.2 | 1.0.0 |
| flask-login | 0.4.1 | 0.5.0 |
| future | 0.16.0 | 1.0.0 |
| huey | 1.10.2 | 1.10.5 |
| iniparse | 0.4 | 0.5 |
| jinja2 | 2.10.1 | 2.11.3 |
| ldap3 | 2.7 | 2.9.1 |
| lxml | 4.1.1 | 5.0.2 |
| markupsafe | 1.0 | 1.1.1 |
| netifaces | 0.10.6 | 0.11.0 |
| passlib | 1.7.1 | 1.7.4 |
| peewee | 3.11.2 | 3.14.10 |
| pefile | 2016.3.28 | 2019.4.18 |
| psutil | 3.4.2 | 6.1.1 |
| pyparsing | 2.2.0 | 2.4.7 |
| python-engineio | 3.10.0 | 3.11.2 |
| python-socketio | 4.3.1 | 4.4.0 |
| pytz | 2017.2 | 2026.5 |
| requests | 2.26.0 | 2.27.1 |
| six | 1.11.0 | 1.17.0 |
| urllib3 | 1.26.7 | 1.26.20 |
| wakeonlan | 0.2.2 | 1.1.6 |
| werkzeug | 0.16 | 1.0.1 |
| wtforms | 2.1 | 2.3.3 |

## Sécurité

Les mises à niveau ci-dessus ne représentent qu’une partie des travaux : plusieurs bibliothèques conservent leur numéro de version compatible Python 2.7 tout en intégrant des rétroportages. L’export Dependabot fourni le 14 décembre 2026 contient 195 alertes, dont 60 `fixed` et 135 `dismissed`, sans alerte ouverte. La clôture administrative ne signifie pas que chaque vulnérabilité a été corrigée. Le détail des remédiations, de leur périmètre et des risques résiduels relève du rapport [SECURITY_FIXES.fr.md](SECURITY_FIXES.fr.md).

## Qualifications et limites de la RC1

Avec le serveur encore en 7808, la migration de WAPT Community 1.8.2.7393 vers l’agent PADIT 7812 a réussi en un seul redémarrage, sans ouverture de session. L’identité machine a été conservée et la console a reçu le statut **Migré**. Après résolution administrative d’une collision d’identité, l’enregistrement a repris automatiquement au démarrage suivant. La mise à niveau ultérieure du serveur Debian 12 Bookworm amd64 de 7808 vers 7812 a réussi (PASS), tout comme les contrôles de l’API et des services après mise à niveau (PASS). Les parcours historiques n’ont pas tous été rejoués sur 7812.

Déploiement distant de `waptupgrade 1.8.3.7812-40` sur un poste de qualification — PASS, retour au vert confirmé dans la console.

- Transition nominale depuis WAPT 1.8.2.7393 : qualifiée sur le build 7806 ; la totalité de ce scénario n’a pas été rejouée sur 7808.
- Build 7808 : mise à niveau classique, actions distantes et reconnexion après interruption du lien réseau validées sur les machines de test concernées ; pas de qualification prolongée à l’échelle du parc.
- Restauration réelle Debian 10 vers Debian 12 avec les scripts corrigés : base PostgreSQL, dépôt principal, dépôt machines et affichage des dépendances validés. La seconde restauration a été réalisée sur une cible déjà restaurée ; la bascule DNS du parc n’a pas été effectuée.
- Le projet cible Windows 10 et 11 avec des binaires x86. Les essais ne couvrent pas toutes les éditions et versions. Les versions antérieures de Windows sont hors qualification RC1.
- Transition : pas de redémarrage forcé, de sauvegarde intégrale ni de rollback automatique. Les scénarios non nominaux ne sont pas tous qualifiés.
- Agent Unix pilote, Windows x64 natif, Python 3, Debian 13 : hors périmètre RC1.
- Travaux restants sur le suivi dynamique des tâches, l’ajustement automatique de la colonne Transition par double-clic, les journaux INFO de Socket.IO et l’ergonomie des certificats HTTPS.
- BuildKit v1.1.0 : candidat privé ; reconstruction intégrale à partir de l’archive vierge non testée.
- Conserver les notices et respecter les obligations applicables de mise à disposition des sources correspondantes, y compris les adaptations de dmidecode. La qualification technique ne vaut pas validation juridique générale.

Voir également les [notes de version](RELEASE_NOTES.fr.md) et les guides [d’installation](INSTALL.fr.md), [de migration serveur](WAPT_DR_DEBIAN10.fr.md) et [de transition des agents](TRANSITION.fr.md).

## Traçabilité Git

L’historique détaillé des 416 commits est accessible dans la [comparaison Git figée](https://github.com/maxcarpone/PADIT/compare/75a5de09...fd1c3b2b). Les références de chaque rubrique permettent de retrouver les changements correspondants sans reproduire ici les 416 intitulés de commits.

La [comparaison complémentaire](https://github.com/maxcarpone/PADIT/compare/fd1c3b2b...407c3682) couvre la suite jusqu’à la RC1.
