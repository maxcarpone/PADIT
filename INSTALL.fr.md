# PADIT — Guide d'installation neuve

[English version](INSTALL.md) · [Accueil](README.fr.md) · [Notes de publication](RELEASE_NOTES.fr.md)

Ce guide décrit la mise en service d'une nouvelle infrastructure PADIT Community 1.8.3 RC1, depuis un serveur Debian 12 jusqu'au premier déploiement sur un poste Windows.

Version de référence **1.8.3.7812** (`release/1.8.3`, `407c3682`). Le projet cible Windows 10 et 11 avec des binaires x86. Les essais ne couvrent pas toutes les éditions et versions. Les versions antérieures de Windows sont hors qualification RC1.

Pour reprendre une infrastructure WAPT Community existante, consulter le [guide de migration serveur](WAPT_DR_DEBIAN10.fr.md) et le [guide de transition des agents](TRANSITION.fr.md). Ne pas installer PADIT par-dessus un serveur historique en suivant cette procédure.

## 1. Prérequis

- Serveur dédié, physique ou virtuel, Debian 12 Bookworm amd64.
- Adresse IP stable, nom DNS complet (FQDN), résolution DNS opérationnelle depuis le serveur et les postes.
- Accès administrateur au serveur et accès aux dépôts Debian.
- Poste Windows d'administration avec droits administrateur local pour installer la console et les outils de génération.
- Agent Windows x86 (également utilisable sur les systèmes Windows x64 qualifiés). Pas d'agent Unix ni de produit Windows x64 natif dans cette RC1.

Dimensionnement indicatif, à adapter au parc et au volume du dépôt : 2 vCPU, 4 Gio de RAM et 50 Gio de disque pour un petit environnement ; 4 vCPU, 8 Gio et 100 Gio ou davantage pour plusieurs centaines de postes. Ce ne sont pas des minima mesurés ni des garanties de capacité. Prévoir séparément l'espace pour les sauvegardes et la croissance des inventaires et paquets.

## 2. Préparer Debian

Exemple utilisé dans ce guide : `padit.example.org`, adresse `192.0.2.10`. Remplacer ces valeurs par celles de votre infrastructure. Configurer l'adresse fixe et le DNS selon votre environnement avant de poursuivre.

Depuis une session administrateur (les commandes utilisent sudo ; sur une session root, omettre sudo) :

```bash
sudo hostnamectl set-hostname padit.example.org
hostname -f
getent hosts padit.example.org
ip -br address
```

Créer l'enregistrement DNS correspondant. Vérifier également `/etc/hosts` : ne pas conserver d'entrée contradictoire pour le nouveau nom. Conserver les entrées localhost. Le nom complet doit être résolu vers l'adresse appropriée depuis les clients ; un résultat local en 127.0.1.1 n'est pas une preuve que le DNS des clients fonctionne.

```bash
sudo apt update
sudo apt upgrade
sudo apt install ca-certificates curl wget
timedatectl status
```

Vérifier la synchronisation de l'heure. Si aucun mécanisme NTP n'est déjà configuré, mettre en service celui retenu pour votre infrastructure (par exemple systemd-timesyncd). Une heure incorrecte peut provoquer des erreurs de certificats et de communications.

### Réseau

Autoriser les postes et la console à joindre le serveur en HTTPS (TCP 443). Le port TCP 80 peut être nécessaire selon la configuration HTTP/redirection retenue. Réserver SSH (TCP 22) aux réseaux d'administration si utilisé. Ne pas exposer PostgreSQL sur le réseau des postes. Les règles de pare-feu, de proxy et de DNS restent à adapter au site.

## 3. Télécharger les paquets PADIT

Une fois la [publication PADIT](https://github.com/maxcarpone/PADIT/releases) disponible, placer les deux paquets Debian 7812 dans le même répertoire. Les deux dernières lignes identifient les exécutables embarqués dans le paquet Windows.

| Fichier | SHA256 |
|---|---|
| `padit-waptserver-1.8.3.7812-407c3682-debian-12-amd64.deb` | `866fc94e8dd2bf14f92b2a78018047efd5929e1bc003523b42d2990eae80b8cf` |
| `padit-waptsetup-1.8.3.7812-407c3682-windows.deb` | `2023f9cb75bd99ab478252bc1f0035120067a3b7daf33dd29add21031c7177bd` |
| `waptsetup-tis.exe` | `1973e02324e2fefea13e2b7eeaf5624898bc8799e288d776978626c0d06cbacf` |
| `waptdeploy.exe` | `1a2e35ee454a1cefc9181def763cfd5e3475e891bc5c76a9974b0ed24bf41e46` |

Le premier fournit le serveur, le second les éléments Windows utilisés pour installer la console et générer les agents. Les noms internes des paquets restent `tis-waptserver` et `tis-waptsetup` pour assurer la compatibilité historique.

Utiliser les fichiers d'une même publication. Vérifier leurs empreintes SHA-256 par rapport à celles publiées avec la version. Si un fichier `SHA256SUMS` accompagne les livrables et que tous les fichiers qu'il référence sont présents :

```bash
sha256sum -c SHA256SUMS
```

Ne pas poursuivre en cas de divergence. Ne pas ajouter les anciens dépôts APT de WAPT Community pour installer PADIT.

## 4. Installer et configurer le serveur

Depuis le répertoire contenant les deux fichiers :

```bash
sudo apt install ./padit-waptserver-1.8.3.7812-407c3682-debian-12-amd64.deb ./padit-waptsetup-1.8.3.7812-407c3682-windows.deb
```

Effectuer ensuite la configuration initiale du serveur. Le script historique de post-configuration est :

```bash
sudo /opt/wapt/waptserver/scripts/postconf.sh
```

Lire les questions interactives avant d'y répondre. Définir un mot de passe administrateur robuste, conserver les identifiants en lieu sûr et sélectionner la politique d'enregistrement adaptée à votre parc. Ne pas appliquer une configuration d'enregistrement non authentifié par défaut sans en comprendre les conséquences. Cette politique est utile dans certains parcs mixtes AD/hors domaine, mais autorise des inscriptions sans authentification préalable ; limiter l'accès réseau en conséquence.

Configurer un certificat HTTPS correspondant au FQDN du serveur et approuvé par les clients. Une infrastructure interne peut employer sa propre autorité de certification. Vérifier le certificat et sa chaîne avant de les approuver ; ne pas désactiver durablement la vérification TLS pour résoudre un problème de confiance. La console RC1 présente toutefois une limitation spécifique, décrite à la section 5.

### Contrôle de mise en service

```bash
systemctl is-active postgresql nginx waptserver wapttasks
dpkg-query -W tis-waptserver tis-waptsetup
curl -I https://padit.example.org/
# Si le certificat généré est autosigné, après vérification de son identité :
curl --cacert /opt/wapt/waptserver/ssl/cert.pem https://padit.example.org/ping
```

Les quatre services doivent être actifs. Le portail HTTPS doit répondre sans erreur de certificat depuis un client disposant de la chaîne de confiance appropriée. Pour un diagnostic en cas d'échec :

```bash
sudo journalctl -u waptserver -u wapttasks -u nginx -u postgresql -n 100 --no-pager
```

Ne pas réinstaller automatiquement les paquets si un service ne démarre pas : examiner d'abord le message d'erreur.

## 5. Installer la console Windows

Depuis le poste d'administration, ouvrir `https://padit.example.org/` dans le navigateur. Télécharger l'installateur proposé par le portail. L'installateur de base n'est pas encore l'agent personnalisé de votre infrastructure.

Avant exécution, vérifier la provenance et la signature Authenticode. Si la publication utilise une autorité de signature privée, vérifier son certificat racine et son empreinte par un canal de confiance avant toute installation dans le magasin Windows. Ne jamais approuver une racine uniquement pour faire disparaître un avertissement. La signature Authenticode et la confiance HTTPS sont distinctes.

Exécuter l'installateur avec les droits nécessaires, installer les outils d'administration et ouvrir la console PADIT.

**Installation silencieuse du setup Community classique**

Le programme d’installation 7812 détecte si le runtime Microsoft Visual C++ 2008 x86 (VC9) est nécessaire. Le redistribuable n’est pas embarqué. Si le prérequis manque, prévoir un accès réseau à Microsoft pour télécharger directement KB2538243. Le programme vérifie le SHA256 avant l’installation silencieuse du composant.

Avant tout déploiement silencieux, l’administrateur doit vérifier et approuver la CA racine Authenticode. Le setup classique l’installe sans afficher la confirmation interactive. Cette CA est distincte des certificats de signature des paquets WAPT et du certificat HTTPS du serveur.

Exemple testé sur 7812 depuis une invite de commandes élevée

```cmd
waptsetup-tis.exe /VERYSILENT /SUPPRESSMSGBOXES /NORESTART /TASKS="installService,autorunTray,DisableHiberboot,InstallCertificates"
```

`InstallCertificates` copie les certificats disponibles dans le contenu de l’installateur. Le setup générique ne contient pas nécessairement les certificats de confiance de l’organisation. Le raccourci de l’icône de notification est créé, mais son lancement immédiat est ignoré en mode silencieux. Il peut rester à configurer le serveur et le dépôt.

### 5.1. Configuration locale de la console

Depuis la fenêtre d'authentification, ouvrir la configuration locale à l'aide du bouton situé à côté de l'adresse du serveur. Dans l'onglet **Basique** :

1. Renseigner le FQDN du serveur dans **Adresse du serveur WAPT**, par exemple `padit.example.org`.
2. Laisser **Spécifier manuellement** décoché si les URL proposées automatiquement conviennent : `https://padit.example.org/wapt` pour le dépôt et `https://padit.example.org` pour le serveur.
3. Activer la vérification du certificat HTTPS du serveur. Sélectionner le certificat ou le bundle approuvé si nécessaire.
4. Cliquer sur **Vérifier**, puis valider avec **OK** si les contrôles aboutissent. S'authentifier avec le compte administrateur défini lors de la configuration du serveur.

> Activer la vérification HTTPS. Si `verify_cert` est vide ou vaut `0`, le canal reste chiffré mais un tiers peut usurper le serveur et intercepter les échanges. Avec `verify_cert=1`, la vérification utilise les autorités configurées. Un chemin personnalisé désigne le certificat ou le bundle à utiliser. En cas d’échec, aucun repli automatique ne désactive la vérification.

### 5.2. Diagnostic du serveur et du dépôt

Depuis un navigateur disposant de la confiance HTTPS appropriée, vérifier les deux URL suivantes :

| URL | Résultat attendu |
|---|---|
| `https://padit.example.org/ping` | Réponse JSON contenant `success: true` |
| `https://padit.example.org/wapt/Packages` | Téléchargement de l'index des paquets |

Le premier indicateur rouge des préférences peut ouvrir `/wapt/` dans le navigateur. Un HTTP 403 sur ce répertoire est normal lorsque Nginx interdit son listage ; il ne signifie pas que le fichier `Packages` est inaccessible. Le second indicateur ouvre `/ping`. Un téléchargement ou une réponse JSON obtenus après avoir ignoré un avertissement TLS ne valident pas la confiance HTTPS.

### 5.3. Certificat HTTPS et diagnostic

La récupération du certificat peut nécessiter une élévation. Sélectionner manuellement son chemin si nécessaire et le vérifier à chaque nouvelle session. Les améliorations de récupération, de sélection et de conservation des chemins sont reportées en RC2.

En cas d’échec, contrôler le nom DNS, la validité du certificat, la chaîne de confiance et le chemin sélectionné. Ne pas modifier le fichier `cacert.pem` de certifi. Le défaut de 7808 est corrigé. Les [résultats historiques](SECURITY_FIXES.fr.md) distinguent les essais de la console et de Python.

## 6. Préparer la signature des paquets

PADIT conserve le mécanisme historique de signature des paquets WAPT. Depuis les outils de gestion des certificats de la console, créer ou sélectionner un certificat de signature de paquets approprié à votre organisation, accompagné de sa clé privée. Pour une installation neuve, il n'est pas nécessaire de reprendre les clés d'une ancienne installation.

Conserver la clé privée sur les postes d'administration autorisés, protégée et sauvegardée. Seuls les certificats publics nécessaires à la vérification des paquets doivent être distribués aux agents. Ne jamais intégrer une clé privée de signature de paquets au dépôt public, à un agent ou à un script de déploiement.

Ne pas confondre :

| Certificat | Rôle |
|---|---|
| HTTPS | Authentification du serveur et protection du transport |
| Signature WAPT | Autorisation et intégrité des paquets |
| Authenticode | Signature des exécutables Windows |

## 7. Générer l'agent personnalisé

Utiliser la fonction de génération de l'agent dans la console PADIT. Renseigner l'adresse du serveur et du dépôt, sélectionner les certificats publics de confiance nécessaires, puis adapter les paramètres à la politique du site. Conserver les paramètres historiques de compatibilité lorsque cela est nécessaire. Contrôler séparément la politique de vérification HTTPS de l’agent et les certificats de confiance associés. Le correctif `407c3682` normalise le chemin du certificat HTTPS embarqué sous `{app}\ssl\server` lors du contrôle de l’inventaire de l’agent. L’empreinte attendue du code Inno reste inchangée.

La génération de l'agent produit un exécutable et son inventaire associé. La publication sur le serveur s'effectue par paire cohérente EXE/JSON ; ne pas remplacer manuellement un seul fichier dans le dépôt. En cas d'échec de génération, de signature ou de publication, lire le diagnostic et ne pas diffuser l'agent incomplet.

Une fois la publication réussie, télécharger l'agent personnalisé depuis le portail. Ne pas confondre ce dernier avec l'installateur générique de la console.

## 8. Installer un premier poste pilote

Choisir un poste Windows de test, sans ancienne installation WAPT à migrer. Exécuter l'agent personnalisé avec les droits administrateur. Pour un déploiement automatisé, les paramètres silencieux historiques Inno Setup peuvent être utilisés après validation sur le pilote ; ne pas forcer de redémarrage pendant cette première qualification.

Depuis PowerShell administrateur, sur un système Windows x64 avec installation x86 au chemin par défaut :

```powershell
Get-Service waptservice
& 'C:\Program Files (x86)\wapt\wapt-get.exe' update
```

Sur Windows x86 ou avec un chemin personnalisé, adapter le chemin. Les identifiants techniques WAPT sont conservés dans cette RC1.

Dans la console, actualiser la grille des hôtes et vérifier que le poste apparaît, que son inventaire est reçu et que son état de joignabilité est correct. Un nouveau poste installé directement avec PADIT doit relever de la catégorie **Natif** ; ne pas le confondre avec un poste **Migré** depuis WAPT Community.

## 9. Premier déploiement logiciel

Importer ou créer un paquet de test compatible avec PADIT, vérifier sa provenance et sa signature, puis le publier dans le dépôt. Affecter ce paquet au poste pilote à l'aide de la console et déclencher son installation. Choisir un paquet sans conséquence sur les données du poste.

Vérifier le résultat de la tâche, la présence du logiciel et le retour d'état de l'agent dans la console. Ne pas confondre un paquet disponible dans le dépôt avec un paquet effectivement installé. Le suivi dynamique de l'onglet Tâches présente une anomalie historique encore à reproduire sous PADIT ; se reporter aux notes de publication.

## 10. Checklist avant généralisation

- [ ] DNS et accès HTTPS validés depuis les postes ; confiance du certificat vérifiée séparément.
- [ ] Vérification HTTPS active dans la console, certificat et chemin contrôlés après réouverture.
- [ ] Politique HTTPS des agents contrôlée indépendamment de celle de la console.
- [ ] Services serveur actifs et versions cohérentes.
- [ ] Console installée et connexion administrateur fonctionnelle.
- [ ] Certificats et clés de signature correctement gérés.
- [ ] Agent personnalisé généré et publié sans erreur.
- [ ] Poste pilote enregistré, inventorié et joignable.
- [ ] Premier paquet installé et état confirmé.
- [ ] Politique de sauvegarde et procédure de restauration définies.

Étendre ensuite le déploiement progressivement. Pour des postes déjà équipés de WAPT Community, utiliser la procédure de transition dédiée plutôt qu'une installation neuve indiscriminée.

## 11. Documentation complémentaire

- [Notes de publication](RELEASE_NOTES.fr.md)
- [Changelog](CHANGELOG.fr.md)
- [Rapport de sécurité](SECURITY_FIXES.fr.md)
- [Migration du serveur historique](WAPT_DR_DEBIAN10.fr.md)
- [Transition des agents historiques](TRANSITION.fr.md)
- [Documentation historique WAPT 1.8](https://www.wapt.fr/fr/archives/doc-1.8/) — référence fonctionnelle de Tranquil IT ; les anciennes instructions d'installation ne remplacent pas ce guide PADIT.
