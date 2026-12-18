# Migration de WAPT Community Debian 10 vers PADIT Debian 12

[English](WAPT_DR_DEBIAN10.md) · [Accueil](README.fr.md) · [Installation](INSTALL.fr.md) · [Transition des agents](TRANSITION.fr.md)

## 1. Objet et périmètre

Ce guide décrit la migration d'un serveur WAPT Community 1.8.2 vers PADIT 1.8.3 RC1 par sauvegarde et restauration sur un nouveau serveur Debian 12 amd64. Le scénario de référence est WAPT 1.8.2.7393 sous Debian 10 (PostgreSQL 9.6) vers PADIT 1.8.3.7808 sous Debian 12 (PostgreSQL 15).

Version cible actuelle **1.8.3.7812** (`release/1.8.3`, `407c3682`). Le scénario de restauration décrit ci-dessous reste celui du jalon 7808.

Il ne s'agit ni d'une mise à niveau sur place de Debian, ni d'un clonage du système historique. Le nouveau serveur est installé séparément. Cette démarche permet de conserver le serveur historique pendant la préparation et la validation du nouveau serveur, puis d'organiser la transition des postes Windows.

> **Attention :** la restauration remplace les données WAPT du serveur cible. Ne l'exécutez pas sur une infrastructure qui contient des données à conserver sans avoir préparé une sauvegarde indépendante et un plan de récupération.

La procédure est destinée à l'édition Community. Les fonctions Enterprise, notamment le dépôt WUA, ne sont pas couvertes. La transition des agents Unix n'est pas incluse dans cette RC1.

## 2. Préparer la migration

### 2.1 Serveur historique

Prévoir un accès administrateur au serveur Debian 10, un accès à PostgreSQL et aux dépôts WAPT, ainsi qu'une fenêtre de maintenance adaptée à la taille du parc. Éviter les modifications de paquets, d'affectations et de configuration pendant la sauvegarde. Une sauvegarde de la VM ou du système, indépendante de l'archive applicative, est recommandée.

Conserver séparément le certificat de signature des paquets et sa clé privée détenue par l'administrateur. La clé privée de signature des paquets n'est pas fournie par la sauvegarde du serveur.

### 2.2 Serveur cible

Installer Debian 12 amd64 et PADIT conformément au [guide d'installation](INSTALL.fr.md). Effectuer la configuration initiale avant la restauration.

Le serveur cible doit disposer des paquets `tis-waptserver` et `tis-waptsetup`, d'un PostgreSQL actif, d'une base `wapt` appartenant au rôle `wapt`, d'un unique cluster PostgreSQL en ligne contenant cette base et appartenant à `postgres`, et des configurations PADIT et Nginx initialisées.

Le nom de machine, l'adresse IP et le certificat HTTPS du nouveau serveur peuvent être différents de ceux du serveur historique. Préparer un FQDN distinct, par exemple `padit.example.org`, et ne pas rediriger le DNS de production à ce stade. Restreindre l'accès au nouveau serveur aux administrateurs et aux postes pilotes autorisés.

### 2.3 Scripts et espace disque

Utiliser les scripts du [répertoire tools de la révision 407c3682](https://github.com/maxcarpone/PADIT/tree/407c3682/tools).

- `waptserver-backup.sh` : à exécuter sur le serveur historique ;
- `waptserver-restore.sh` : à exécuter sur le serveur cible.

Le [correctif fd1c3b2b](https://github.com/maxcarpone/PADIT/commit/fd1c3b2b) initialise les répertoires de sauvegarde et préserve le dépôt des paquets machines. Ne pas réutiliser les anciens scripts qui omettaient ce dépôt.

Sur chacun des deux serveurs, créer un répertoire de travail dans le dossier personnel de l'utilisateur connecté, sans élévation préalable :

```bash
mkdir -p "$HOME/padit-migration"
cd "$HOME/padit-migration"
```

Déposer le script correspondant dans ce répertoire. Avant exécution, comparer son empreinte à une référence de confiance pour cette révision. Si un manifeste `SHA256SUMS` couvre les scripts, en vérifier les entrées pertinentes. Seules les opérations privilégiées nécessitent `sudo`.

Prévoir sur la source suffisamment de place pour la copie de préparation des dépôts, l'archive finale, la base et les métadonnées. Sur la cible, prévoir la place pour l'archive reçue, son extraction, les dépôts actifs et leur remplacement, ainsi que la sauvegarde de sécurité. Ne pas supposer que deux chemins sous `/var/www` appartiennent au même système de fichiers.

```bash
df -h /var/www /var/www/wapt /var/www/wapt-host
```

Les scripts effectuent leurs propres contrôles de capacité. Ne pas contourner un refus d'espace disque.

## 3. Sauvegarder le serveur historique

Les commandes suivantes sont à exécuter sur **Debian 10**, avec les privilèges root (ou via `sudo`).

### 3.1 Précontrôle

```bash
cd "$HOME/padit-migration"
sudo bash ./waptserver-backup.sh precheck
```

Attendre le résultat `PRECHECK PASSED`. Si le précontrôle échoue, résoudre le problème indiqué avant de poursuivre. Le mode de sauvegarde effectue également ses propres précontrôles.

### 3.2 Sauvegarde complète

```bash
sudo bash ./waptserver-backup.sh backup
```

Le script produit une archive TAR et son fichier d'empreinte SHA256, dans `/var/www/padit-backups` :

```text
wapt-dr-<hostname>-<timestamp>.tar
wapt-dr-<hostname>-<timestamp>.tar.sha256
```

Attendre `BACKUP PASSED` et noter le chemin exact de l'archive. Vérifier que les deux dépôts sont inclus.

La sauvegarde complète contient notamment :

| Élément | Rôle |
|---|---|
| Base PostgreSQL | Hôtes, inventaires, groupes, utilisateurs et états des paquets |
| Configuration historique | Identité logique du serveur et paramètres nécessaires à la continuité |
| Certificats et clés serveur historiques | Identité des clients et éléments TLS sauvegardés |
| `/var/www/wapt` | Paquets logiciels, signatures et index |
| `/var/www/wapt-host` | Paquets machines et affectations individuelles |
| Manifestes et empreintes | Vérification de l'intégrité de l'archive et des dépôts |

Le dépôt `wapt-host` est indispensable, même si son contenu est vide. Une archive ancienne qui ne contient pas ce dépôt est refusée par les scripts RC1 : recréer la sauvegarde plutôt que tenter de reconstituer artificiellement son contenu.

L'archive contient des informations sensibles, dont des clés privées et des paramètres d'authentification. La conserver dans un emplacement protégé, limiter son accès aux administrateurs habilités et utiliser un transfert sécurisé. Ne jamais la publier sur GitHub.

### 3.3 Mode sans dépôt principal

```bash
sudo bash ./waptserver-backup.sh backup-no-repository
```

Ce mode exclut uniquement le dépôt principal `wapt`. Le dépôt `wapt-host` et les manifestes restent inclus. Une telle archive peut être contrôlée avec `--check`, mais elle ne permet pas une restauration automatisée complète avec `--restore`. Pour la migration décrite ici, utiliser le mode `backup`.

## 4. Transférer l'archive vers Debian 12

La suite se déroule sur **le serveur cible**. L'archive et son fichier `.tar.sha256` doivent rester ensemble.

### 4.1 Récupération intégrée par SSH

Le mode `--fetch` permet de récupérer l'archive depuis le serveur historique. Il nécessite un accès SSH autorisé aux fichiers protégés. Avant de l'utiliser, établir la confiance dans la clé d'hôte SSH en vérifiant son empreinte par un canal indépendant. Exemple avec un accès root déjà autorisé sur le serveur historique :

```bash
sudo ssh root@wapt-old.example.org true
```

Ne pas activer l'accès root distant uniquement pour contourner une politique de sécurité. Si nécessaire, utiliser la méthode de transfert administrateur autorisée par votre organisation.

```bash
cd "$HOME/padit-migration"
sudo bash ./waptserver-restore.sh --fetch
```

Renseigner le serveur historique, le compte SSH et le chemin absolu de l'archive lorsque le script les demande. Il est également possible de fournir ces arguments directement (remplacer les exemples par les valeurs réelles) :

```bash
sudo bash ./waptserver-restore.sh --fetch \
  wapt-old.example.org root \
  /var/www/padit-backups/wapt-dr-source-YYYYMMDD-HHMMSS.tar
```

Une authentification SSH peut être demandée plusieurs fois pour les deux fichiers. Noter le chemin local indiqué après le transfert. Le répertoire de travail peut être choisi en fonction de l'espace disponible ; ne pas placer l'archive dans un répertoire servi publiquement par Nginx.

### 4.2 Transfert manuel

Il est aussi possible de transférer les deux fichiers par un autre canal sécurisé et de les déposer dans un répertoire protégé sur la cible. Par exemple, `/var/www/padit-transfer` avec des permissions réservées à root. Ne pas renommer l'archive sans adapter son fichier d'empreinte.

## 5. Contrôler l'archive sans modifier la cible

Sur Debian 12, renseigner le chemin réellement retourné par le transfert :

```bash
cd "$HOME/padit-migration"
archive='/chemin/reel/wapt-dr-source-YYYYMMDD-HHMMSS.tar'
sudo bash ./waptserver-restore.sh --check "$archive"
```

Si nécessaire, sélectionner un répertoire de travail disposant de suffisamment d'espace :

```bash
sudo bash ./waptserver-restore.sh --check --work-dir /var/www "$archive"
```

Le contrôle valide notamment l'empreinte externe, les manifestes internes, les dépôts et la lisibilité du dump PostgreSQL. Il ne modifie pas les données WAPT de la cible. Attendre `CHECK PASSED`. En cas de refus, ne pas lancer la restauration.

## 6. Restaurer les données sur PADIT

> **Opération destructive pour la cible.** Confirmer que vous êtes sur Debian 12, et non sur le serveur historique. Conserver une sauvegarde indépendante et ne pas ouvrir l'accès au parc de production.

```bash
sudo bash ./waptserver-restore.sh --restore "$archive"
```

Si un répertoire de travail spécifique a été utilisé pour le contrôle, conserver ce choix :

```bash
sudo bash ./waptserver-restore.sh --restore --work-dir /var/www "$archive"
```

Ces deux commandes sont des variantes : n'exécuter que celle qui correspond à votre configuration.

Le script répète les validations de l'archive avant la phase destructive. Il contrôle la cible, constitue une sauvegarde de sécurité de ses données existantes, arrête les services applicatifs WAPT pendant les opérations et laisse PostgreSQL actif. Il restaure la base historique, applique les adaptations nécessaires à la cible et remplace les dépôts en conservant les anciens répertoires dans une zone de récupération protégée.

Ne pas interrompre le script, ni arrêter PostgreSQL manuellement. La durée dépend notamment du volume des dépôts et des opérations SHA256.

### 6.1 Ce qui est conservé ou remplacé

| Élément | Résultat attendu |
|---|---|
| Base et données WAPT historiques | Restaurées et adaptées au schéma cible |
| `server_uuid` et identité logique | Identité historique conservée |
| CA des clients et clé associée | Restaurées selon la configuration historique |
| Paquets logiciels et machines | Restaurés, signatures et contenu préservés |
| Propriétaires des dépôts | Adaptés aux comptes `wapt:www-data` de la cible |
| Configuration Nginx et runtime Debian | Configuration de la cible conservée |
| Certificat HTTPS du serveur cible | Conservé ; ne pas le remplacer par l'ancien certificat par réflexe |
| Installateur et composants de distribution PADIT | Conserver les composants de la distribution cible ; régénérer l'agent personnalisé |

La sauvegarde de sécurité de la cible est conservée dans `/var/www/padit-backups`. Les anciens dépôts sont conservés dans la zone `.wapt-dr-repository` sous `/var/www` dans le scénario de référence. Noter les chemins indiqués dans le journal ; ne pas supprimer ces éléments tant que la migration n'est pas acceptée.

### 6.2 Résultat attendu

Attendre le message de réussite de la restauration et lire le récapitulatif de contrôle. Une réussite technique ne constitue pas une autorisation de reconnecter tous les agents. Si le script signale une erreur, conserver les journaux et les sauvegardes, ne pas forcer le redémarrage ou relancer aveuglément une restauration destructive.

## 7. Valider le serveur restauré

Sur Debian 12 :

```bash
systemctl is-active postgresql nginx waptserver wapttasks
```

Les services présents doivent être actifs à l'issue de la restauration réussie. Vérifier le portail Web sur le FQDN cible et les deux ressources suivantes :

- `https://padit.example.org/ping` : réponse JSON avec `success: true` et la version attendue ;
- `https://padit.example.org/wapt/Packages` : téléchargement de l'index des paquets.

Un HTTP 403 sur `/wapt/` seul peut être normal si le listage du répertoire est interdit. Ces contrôles ne prouvent pas à eux seuls que la confiance TLS est correctement établie.

Configurer la console selon le [guide d’installation](INSTALL.fr.md). Activer la vérification HTTPS et contrôler le chemin du certificat ou du bundle approuvé pour le serveur cible.

Comparer avec le serveur historique :

- Nombre d'hôtes, groupes et associations ;
- Inventaires matériels et logiciels ;
- Dépôt privé, versions et signatures des paquets ;
- Dépendances et affectations directes des hôtes ;
- Affectations héritées des groupes ;
- Identité du serveur et préfixe des paquets ;
- Disponibilité du certificat de signature des paquets et de sa clé privée côté administrateur.

Les hôtes importés peuvent être visibles sans être connectés : cela ne signifie pas que leurs agents ont migré.

## 8. Préparer la transition des agents

Ne pas distribuer l'ancien agent récupéré dans les données historiques comme agent PADIT. Depuis la console cible, sélectionner les certificats de signature autorisés, générer l'agent personnalisé pour le FQDN cible et publier la paire produite par le générateur. Vérifier la version publiée et sa disponibilité avant tout déploiement.

La RC1 propose un mécanisme de transition dédié depuis le serveur historique. Depuis la console PADIT, utiliser la commande **Outils → Générer un paquet de transition…**, puis importer le paquet dans le dépôt historique via la console WAPT Community et l'affecter à un poste pilote.

Le déroulement, les conditions de signature, le redémarrage naturel du poste et le suivi via les états Non migré, Migré et Natif sont décrits dans [TRANSITION.fr.md](TRANSITION.fr.md).

Éviter de déployer simultanément une mise à niveau historique incompatible sur un poste préparé pour la transition. Ne pas rediriger globalement le DNS historique vers la cible en guise de migration des agents.

## 9. Organiser la mise en production

Après validation de la cible, planifier une fenêtre de bascule cohérente avec les changements intervenus depuis la sauvegarde. Une restauration est une photographie des données à la date de la sauvegarde ; les modifications ultérieures du serveur historique ne sont pas synchronisées automatiquement.

Avant la généralisation :

- Valider les données restaurées et conserver les sauvegardes indépendantes ;
- Vérifier les accès réseau, DNS et la politique de confiance HTTPS ;
- Qualifier une transition sur un poste pilote ;
- Vérifier son enregistrement, ses inventaires, ses affectations et l'exécution d'une action distante ;
- Confirmer sa classification Migré dans PADIT ;
- Étendre progressivement le déploiement aux groupes de postes retenus ;
- Conserver le serveur historique jusqu'à acceptation de la migration.

La sauvegarde serveur et les anciens dépôts ne constituent pas un mécanisme automatique de retour arrière des postes migrés. Le moteur de transition RC1 ne réalise pas de rollback automatique. Préparer le plan de récupération avant la généralisation, notamment la remise en service du serveur historique et la gestion des postes déjà basculés.

## 10. Certificats : ne pas confondre les rôles

| Certificat | Usage |
|---|---|
| TLS/HTTPS serveur | Authentification du serveur et établissement du canal HTTPS |
| CA des clients WAPT | Identité des agents dans l'infrastructure WAPT/PADIT |
| Signature des paquets | Vérification de l'origine et de l'intégrité des paquets ; clé privée administrateur à sauvegarder séparément |
| Authenticode | Signature Windows des exécutables, distincte de la signature WAPT et du TLS |

Le certificat TLS du serveur cible doit correspondre à son propre FQDN. Le fait de conserver l'identité logique WAPT ne signifie pas que les deux serveurs doivent partager leur certificat HTTPS. Le certificat public de l'éditeur PADIT ne remplace ni la CA de confiance HTTPS ni le certificat de signature des paquets.

## 11. Qualification et limites

Le 14 décembre 2026, une sauvegarde complète d'un serveur WAPT Community 1.8.2.7393 sous Debian 10 a été contrôlée puis restaurée sur un serveur PADIT 1.8.3.7808 sous Debian 12. Le scénario comprenait une base PostgreSQL 9.6 vers 15, 676 hôtes, 3 056 associations hôtes/groupes, 869 fichiers dans le dépôt principal et 677 fichiers dans le dépôt machines. L'archive complète représentait environ 14,1 Go.

Le contrôle d'intégrité, la restauration, le redémarrage des services et la vérification des dépendances directes et de groupe dans la console ont réussi. La restauration corrigée a été effectuée sur une cible de test déjà peuplée par un premier essai. Elle ne constitue pas une seconde qualification sur une cible vierge, ni une bascule DNS du parc de production.

Les essais de migration des agents 7812 ont utilisé le serveur 7808. La mise à niveau ultérieure du serveur Debian 12 Bookworm amd64 de 7808 vers 7812 a réussi (PASS), tout comme les contrôles de l’API et des services après mise à niveau (PASS). Les parcours historiques n’ont pas tous été rejoués sur 7812.

Les interruptions brutales, les autres systèmes de fichiers, les autres éditions WAPT et les autres versions de Debian ne sont pas couverts par cette qualification. La généralisation au parc reste sous la responsabilité de l'administrateur.

## 12. Références

- [Guide d'installation](INSTALL.fr.md)
- [Guide de transition des agents](TRANSITION.fr.md)
- [Notes de publication](RELEASE_NOTES.fr.md)
- [Rapport de sécurité](SECURITY_FIXES.fr.md)
- [Correctif historique des scripts de migration, fd1c3b2b](https://github.com/maxcarpone/PADIT/tree/fd1c3b2b/tools)

Ce guide s'inscrit dans la continuité des travaux et de la documentation historique WAPT Community de Tranquil IT. Les chemins et noms techniques historiques sont conservés pour la compatibilité.
