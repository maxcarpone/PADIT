# PADIT Community 1.8.3 RC1 — Notes de publication

[English](RELEASE_NOTES.md) · [Accueil](README.fr.md) · [Changelog](CHANGELOG.fr.md)

**Première version candidate de PADIT, issue de WAPT Community 1.8.2.7393.**

Cette RC1 marque une première étape dans la reprise du développement de l’édition communautaire de WAPT. Elle vise à recueillir les retours des administrateurs sur une solution modernisée, tout en préservant la compatibilité avec leurs installations historiques. Elle ne constitue pas encore une version stable ni une qualification exhaustive de toutes les configurations.

## 1. Principales nouveautés

### Un serveur modernisé

- Debian 12 Bookworm amd64 et PostgreSQL 15.
- Runtime Python 2.7.18 autonome et modernisation de la pile cryptographique vers OpenSSL 3.5.9 LTS.
- Correction de la gestion des connexions PostgreSQL lors des exceptions, notamment des erreurs Unicode et des caractères NUL dans les inventaires.
- Amélioration du portail web et du changement de langue en HTTPS.
- Publication groupée de l’installateur personnalisé des agents et de son inventaire, avec contrôles de cohérence.

### Une console Windows modernisée

- Lazarus 4.8, Free Pascal 3.2.2 et Inno Setup 7.1.1 pour la chaîne Windows x86.
- Améliorations de la détection des versions de Windows, des menus contextuels, des grilles éditables, du copier-coller et des exports CSV.
- Conservation de la sélection lors des actualisations, colonne MAC visible par défaut et améliorations du mode avancé.
- Nouvelle identité visuelle PADIT, avec conservation des identifiants techniques historiques nécessaires à la compatibilité.
- Le gestionnaire TLS natif Pascal utilise OpenSSL 3.5.9 depuis `777de952`. Il remplace le transport TLS historique d’Indy qui dépendait d’OpenSSL 1.0.2. Indy assure toujours la couche HTTP. Le défaut de vérification HTTPS observé en 7808 est corrigé.
- Le correctif `407c3682` normalise le chemin du certificat HTTPS embarqué sous `{app}\ssl\server` lors du contrôle de l’inventaire de l’agent. L’empreinte attendue du code Inno reste inchangée.
- Depuis `c87522a1`, la gestion conditionnelle de VC9 préserve PythonWin. Authenticode est facultatif selon le parcours et dmidecode provient du projet GLPI.

### Une migration progressive depuis WAPT Community

- Outils de sauvegarde et de restauration pour transférer une installation WAPT Community sous Debian 10 vers PADIT sous Debian 12, avec les données PostgreSQL, les dépôts de paquets et les affectations machines.
- Nouvelle commande **Outils → Générer un paquet de transition…** dans la console PADIT. Le paquet produit doit être importé dans le dépôt historique via la console WAPT Community, puis déployé sur les postes concernés.
- Nouvelle colonne **Transition** et filtre à boutons **Non migré**, **Migré**, **Natif**, indépendants de l’état de connexion.
- Exécution de la transition au prochain démarrage naturel du poste, sans redémarrage forcé, avec conservation des éléments d’identité et des données locales prévus par le moteur.
- Confirmation de l’enregistrement sur le serveur cible et suivi de la progression depuis la console.

Le [changelog complet](CHANGELOG.fr.md) détaille les autres évolutions, y compris les corrections d’ergonomie et les versions des dépendances.

## 2. Périmètre de la RC1

| Composant | Périmètre |
|---|---|
| Serveur | Debian 12 amd64 |
| Migration serveur | WAPT Community Debian 10 vers PADIT Debian 12 |
| Console et agent Windows | Binaires x86, utilisables sur les systèmes x64 testés |
| Windows x64 natif | Hors périmètre |
| Agent Unix (Linux/macOS) | Hors périmètre ; travaux pilotes non distribués |
| Python 3 | Évolution future |

**1.8.3.7812** (`release/1.8.3`, `407c3682`). Révision complète `407c3682521df46a84169e230e9424eb93fb767c`. Après le jalon 7808 (`790f3933`), `fd1c3b2b` a corrigé l’initialisation des répertoires de sauvegarde et la conservation des paquets machines.

Le programme d’installation 7812 détecte si le runtime Microsoft Visual C++ 2008 x86 (VC9) est nécessaire. Le redistribuable n’est pas embarqué. Si le prérequis manque, prévoir un accès réseau à Microsoft pour télécharger directement KB2538243. Le programme vérifie le SHA256 avant l’installation silencieuse du composant.

## 3. Sécurité

L’export Dependabot du 14 décembre 2026 contient 195 alertes historiques, dont 60 `fixed` et 135 `dismissed`, sans alerte ouverte. L’inventaire consolidé documente 128 CVE distinctes et 15 avis GHSA sans CVE, tous périmètres confondus, y compris l’outillage et les travaux Unix pilotes.

Les remédiations comprennent des mises à niveau compatibles Python 2, des rétroportages, des retraits de dépendances, une actualisation des autorités de confiance et des analyses de non-applicabilité. Les statuts GitHub ne constituent pas une preuve autonome de correction dans les binaires distribués.

Python 2.7.18 reste en fin de vie. La fermeture des alertes ne garantit pas l’absence de vulnérabilités. Le [rapport de sécurité](SECURITY_FIXES.fr.md) documente les corrections, leur périmètre et les risques résiduels, avec des liens vers les avis publics GHSA.

## 4. Qualifications disponibles

| Parcours | Résultat et limites |
|---|---|
| Installation serveur Debian 12 | Validée dans l’environnement de qualification du projet |
| Migration serveur Debian 10 → Debian 12 | Restauration réelle de données historiques sur un serveur de validation : PostgreSQL 9.6 → 15, inventaires, groupes, dépôt principal et dépôt machines ; contrôle final des affectations dans la console |
| Installation Windows et génération d’agent | Validées sur les environnements de test concernés |
| Transition nominale depuis WAPT 1.8.2.7393 | Validée sans intervention manuelle sur le jalon 7806 ; parcours intégral non rejoué sur 7808 |
| Mise à niveau classique et commandes distantes | Validées sur les machines de test concernées avec 7808 |
| Reconnexion réseau Socket.IO | Reconnexion automatique après interruption du lien réseau validée sur une machine de test avec 7808 ; pas de qualification prolongée à l’échelle du parc |
| Construction et signature du setup Windows 7812 | PASS |
| Installation silencieuse classique de 7812 | PASS |
| Génération d’un agent avec vérification HTTPS active | PASS |
| Publication de l’agent | PASS |
| Création du paquet de transition | PASS |
| WAPT Community 1.8.2.7393 → agent PADIT 7812, serveur 7808 | PASS — un redémarrage, sans ouverture de session |
| Identité machine conservée et statut **Migré** remonté | PASS |
| Enregistrement après résolution administrative d’une collision d’identité | PASS — reprise automatique au démarrage suivant |
| Mise à niveau ultérieure du serveur Debian 12 de 7808 vers 7812 | PASS |
| API et services après mise à niveau du serveur | PASS |
| Déploiement distant de `waptupgrade 1.8.3.7812-40` sur un poste de qualification | PASS — retour au vert confirmé dans la console |

Les parcours historiques n’ont pas tous été rejoués sur 7812.

La restauration corrigée a été effectuée sur un environnement de validation déjà restauré lors d’un premier essai. Elle ne constitue pas une seconde qualification indépendante sur un serveur vierge. La bascule du parc de production et de son DNS n’a pas été réalisée dans le cadre de cet essai.

## 5. Limitations et anomalies connues

- Le projet cible Windows 10 et 11 avec des binaires x86. Les essais ne couvrent pas toutes les éditions et versions. Les versions antérieures de Windows sont hors qualification RC1.
- Pas de matrice exhaustive des versions Windows, antivirus, configurations AD/Kerberos, certificats HTTPS et politiques de sécurité.
- Transition : trois tentatives d’installation et trois d’enregistrement au maximum. Pas de sauvegarde intégrale du poste ni de rollback automatique. Les interruptions brutales, configurations atypiques et transitions successives restent à qualifier plus largement.
- Un agent historique déjà endommagé par une réinstallation interrompue n’est pas réparé automatiquement par le moteur de transition.
- Les archives de migration dépourvues du dépôt `wapt-host` sont refusées. Une archive réalisée sans dépôt principal peut être vérifiée mais ne permet pas une restauration automatique complète.
- Le redimensionnement manuel de la colonne Transition fonctionne ; son ajustement automatique par double-clic reste à corriger.
- Le suivi dynamique de l’onglet Tâches pouvait afficher un état inactif prématurément sous WAPT 7393 ; sa reproduction et sa correction dans PADIT restent à traiter.
- La journalisation INFO de Socket.IO n’a pas été observée dans l’un des essais malgré le réglage prévu. Ce diagnostic reste distinct de la correction de reconnexion.
- La récupération du certificat peut nécessiter une élévation. Sélectionner manuellement son chemin si nécessaire et le vérifier à chaque nouvelle session. Les améliorations de récupération, de sélection et de conservation des chemins sont reportées en RC2.
- Pas de qualification prolongée sous charge représentative d’un parc complet. La reproductibilité depuis une archive BuildKit vierge n’a pas été qualifiée.

## 6. Installation et migration

Pour une installation neuve, suivre le [guide d’installation](INSTALL.fr.md). Pour une installation historique, suivre d’abord le [guide de migration serveur](WAPT_DR_DEBIAN10.fr.md), puis le [guide de transition des agents](TRANSITION.fr.md).

Conserver le serveur historique et ses sauvegardes pendant la validation. Tester la génération d’agent et les affectations sur un groupe pilote avant de généraliser la migration. Ne pas considérer la transition des postes comme une opération automatiquement réversible.

Les fichiers effectivement publiés seront référencés dans la rubrique [Releases](https://github.com/maxcarpone/PADIT/releases). Le BuildKit de construction est distinct des installateurs et n’est pas prévu pour une distribution publique avec cette RC1.

### Paquets Debian et binaires Windows embarqués

| Fichier | SHA256 |
|---|---|
| `padit-waptserver-1.8.3.7812-407c3682-debian-12-amd64.deb` | `866fc94e8dd2bf14f92b2a78018047efd5929e1bc003523b42d2990eae80b8cf` |
| `padit-waptsetup-1.8.3.7812-407c3682-windows.deb` | `2023f9cb75bd99ab478252bc1f0035120067a3b7daf33dd29add21031c7177bd` |
| `waptsetup-tis.exe` | `1973e02324e2fefea13e2b7eeaf5624898bc8799e288d776978626c0d06cbacf` |
| `waptdeploy.exe` | `1a2e35ee454a1cefc9181def763cfd5e3475e891bc5c76a9974b0ed24bf41e46` |

Conserver les notices et respecter les obligations applicables de mise à disposition des sources correspondantes, y compris les adaptations de dmidecode. La qualification technique ne vaut pas validation juridique générale.

## 7. Retours et prochaines étapes

Cette version candidate est destinée à recueillir des retours concrets sur l’installation, la compatibilité des paquets existants, les transitions, la console et le fonctionnement quotidien du serveur et des agents.

Les anomalies peuvent être signalées dans les [Issues GitHub](https://github.com/maxcarpone/PADIT/issues), en indiquant la version exacte, le système d’exploitation, le scénario et les journaux pertinents, après retrait des données sensibles. Pour une vulnérabilité, privilégier un signalement confidentiel plutôt qu’un ticket public contenant des détails exploitables.

Les prochaines étapes comprennent notamment la modernisation Python 3, la construction Windows x64 native, les améliorations de suivi des tâches et de diagnostic, ainsi que la simplification des chaînes de construction. Ces travaux ne font pas partie des engagements de livraison de la RC1.

Merci aux utilisateurs qui participeront à cette première phase de retours, et à Tranquil IT pour le développement initial de WAPT Community.
