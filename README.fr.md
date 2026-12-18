<p align="center">
  <img src="arts/padit-logo-wide.png" alt="PADIT - Pack And Deploy IT" width="600">
</p>

[English](README.md) | **Français**

# PADIT — Pack And Deploy IT

**Faire revivre WAPT Community.**

PADIT est une solution libre de déploiement de logiciels et de gestion du cycle de vie des postes Windows, issue de WAPT Community 1.8.2, initialement développé par Tranquil IT.

## Pourquoi PADIT ?

En 2021, Tranquil IT a annoncé une évolution de son modèle économique et l'arrêt de sa contribution au développement de WAPT Community au-delà de la version 1.8.2. Le support de cette édition communautaire a pris fin en avril 2022.

Malgré cet arrêt, WAPT Community reste utilisé par des administrateurs qui apprécient ses fonctionnalités, sa souplesse et son modèle libre.

Utilisateur de WAPT Community depuis plusieurs années, j'ai souhaité redonner vie à ce projet. Les progrès considérables réalisés dans le domaine de l'intelligence artificielle, notamment avec les grands modèles de langage (LLM), ont rendu envisageable un travail de modernisation qui aurait été difficilement réalisable seul auparavant.

C'est ainsi qu'est né PADIT.

L'objectif n'est pas de réinventer WAPT, mais de poursuivre le développement de son édition communautaire, de moderniser progressivement ses composants, de corriger les problèmes identifiés et de permettre aux utilisateurs historiques de faire évoluer leurs installations.

Les priorités du projet sont :

- Préserver le caractère libre et communautaire du logiciel.
- Maintenir la compatibilité avec les installations et les paquets WAPT Community existants.
- Moderniser progressivement les composants techniques.
- Corriger les vulnérabilités et les problèmes de fonctionnement.
- Faciliter la migration des installations historiques.
- Documenter et améliorer la reproductibilité des constructions.

## Le positionnement de PADIT

PADIT n'a pas vocation à concurrencer le logiciel WAPT actuellement développé et commercialisé par Tranquil IT.

Depuis la version 1.8.2, WAPT a considérablement évolué et dispose aujourd'hui d'un éventail de fonctionnalités bien plus riche que celui proposé par PADIT.

L'ambition de PADIT est différente : offrir une perspective de continuité aux organisations et aux administrateurs qui utilisent encore WAPT Community 1.8.2 et qui souhaitent conserver une solution libre de déploiement et de gestion de leur parc informatique.

Il s'agit avant tout de pérenniser l'existant, d'améliorer sa sécurité, de maintenir sa compatibilité avec les systèmes modernes et de permettre à cette édition communautaire de continuer à évoluer.

## De WAPT Community à PADIT

À la demande de Tranquil IT, le projet a adopté une nouvelle identité afin de distinguer clairement cette initiative communautaire indépendante du logiciel WAPT actuellement commercialisé.

Cette nouvelle identité se traduit dans un premier temps par une refonte visuelle : nom du produit, logos, icônes, interfaces graphiques et installateurs.

Pour des raisons de compatibilité avec les installations historiques, de nombreux identifiants techniques, noms de services, chemins de fichiers et paramètres de configuration conservent volontairement leur appellation d'origine.

Une transition plus complète vers les identifiants PADIT pourra être envisagée à terme, sous réserve de sa faisabilité technique et sans compromettre la compatibilité avec les installations existantes. La continuité de fonctionnement reste prioritaire sur le changement d'identité technique.

## Fonctionnalités héritées de WAPT Community

- Installation, mise à jour et désinstallation silencieuses de logiciels et de configurations.
- Administration centralisée des postes, inventaires matériels et logiciels.
- Gestion des paquets, groupes et affectations de logiciels.
- Configuration des logiciels au niveau système et utilisateur.
- Catalogue Self Service pour les applications autorisées.
- Déploiement centralisé des mises à jour logicielles et réduction du recours aux privilèges administrateur locaux.

## Principales évolutions de PADIT 1.8.3 RC1

### Serveur et migration

- Serveur Debian 12 Bookworm amd64 et compatibilité PostgreSQL 15.
- Outils de sauvegarde et de restauration permettant de migrer un serveur WAPT Community sous Debian 10 vers une nouvelle installation PADIT, avec conservation des inventaires, groupes, paquets et affectations.
- Préservation de l'identité logique historique et de l'identité TLS du serveur cible.
- Nouveau mécanisme de transition progressive des agents vers PADIT, sans redémarrage forcé, avec suivi des états de migration dans la console.
- Publication atomique de l'installateur d'agent et de son inventaire associé.
- Corrections de la libération des connexions PostgreSQL, du traitement des exceptions Unicode et des caractères NUL dans les inventaires.
- Optimisation du portail web et correction du changement de langue en HTTPS.

### Windows et ergonomie

- Modernisation vers Lazarus 4.8, FPC 3.2.2 et Inno Setup 7.1.1.
- Détection améliorée des éditions, versions commerciales et builds de Windows 10 et 11.
- Correction des menus contextuels, du copier-coller et des raccourcis de retrait dans les grilles éditables.
- Correction de l'export CSV et de la conservation des chaînes littérales et Unicode.
- Conservation de la sélection des hôtes lors des actualisations, affichage MAC par défaut et intégration de la colonne Transition.
- Nouvelle commande **Outils → Générer un paquet de transition…** : création et signature, depuis la console PADIT, d’un paquet à importer dans le dépôt WAPT Community historique via son ancienne console, puis à déployer sur les postes à migrer.
- Nouveau filtre à boutons dans la grille des hôtes : **Non migré**, **Migré** et **Natif**, permettant de suivre la progression de la migration indépendamment de l’état de connexion des agents.
- Correction du mode avancé et amélioration des traductions.
- Corrections du cycle d'authentification et de reconnexion Socket.IO.
- Signature Authenticode facultative selon le parcours Windows, distincte de la signature des paquets WAPT.
- Le gestionnaire TLS natif Pascal utilise OpenSSL 3.5.9 depuis `777de952`. Il remplace le transport TLS historique d’Indy qui dépendait d’OpenSSL 1.0.2. Indy assure toujours la couche HTTP. Le défaut de vérification HTTPS observé en 7808 est corrigé.
- Le correctif `407c3682` normalise le chemin du certificat HTTPS embarqué sous `{app}\ssl\server` lors du contrôle de l’inventaire de l’agent. L’empreinte attendue du code Inno reste inchangée.

### Sécurité et construction

- Python 2.7.18, dernière version officielle de Python 2.
- Modernisation de la pile cryptographique vers OpenSSL 3.5.9 LTS et mise à jour des bibliothèques compatibles Python 2.
- Nombreux rétroportages de correctifs de sécurité et actualisation des certificats racines de confiance.
- Suppression de dépendances inutilisées ou vulnérables du runtime distribué.
- Séparation des outils de construction, du runtime et des livrables Windows.

Le [changelog détaillé](CHANGELOG.fr.md) distingue les fonctionnalités héritées et les améliorations apportées par PADIT.

## Sécurité

Au 14 décembre 2026, l'historique GitHub Dependabot du projet recense 195 alertes : 60 au statut `fixed` et 135 au statut `dismissed`. Aucune alerte n'est ouverte à cette date dans l'export obtenu. Parmi ces alertes, 4 sont critiques et 94 de sévérité élevée.

L'inventaire consolidé des travaux de sécurité couvre 128 CVE distinctes et 15 avis GHSA sans identifiant CVE dans l'export Dependabot. Ce périmètre inclut les travaux sur les outils de construction et l'agent Unix pilote : il ne constitue pas un décompte des seules CVE corrigées dans les binaires RC1.

Les clôtures manuelles comprennent notamment des rétroportages de correctifs non détectables par la seule comparaison des numéros de version, ainsi que des décisions de non-applicabilité. La fermeture des alertes ne garantit pas l'absence de vulnérabilités.

Cette première version conserve Python 2 pour des raisons de compatibilité avec l'existant. Python 2 n'étant plus maintenu officiellement, le passage à Python 3 reste un objectif futur du projet.

Le [rapport de sécurité](SECURITY_FIXES.fr.md) détaille les vulnérabilités étudiées, leurs remédiations, les périmètres concernés et les risques résiduels.

## Compatibilité et état du projet

PADIT 1.8.3 RC1 est une version candidate destinée à recueillir les retours des utilisateurs avant une publication stable.

**1.8.3.7812** (`release/1.8.3`, `407c3682`). Le projet cible Windows 10 et 11 avec des binaires x86. Les essais ne couvrent pas toutes les éditions et versions. Les versions antérieures de Windows sont hors qualification RC1.

| Plateforme ou parcours | Périmètre RC1 |
|---|---|
| Serveur Debian 12 amd64 | Qualifié |
| Migration serveur WAPT Community Debian 10 vers Debian 12 | Qualifiée en environnement de validation sur des données historiques réelles |
| Agent et console Windows x86 | Qualifiés sur les environnements testés, dont Windows x64 |
| Transition des agents | Jalon 7806 et corrections réseau et console en 7808. Migration 7393 vers 7812 validée avec le serveur 7808 en un redémarrage, sans ouverture de session |
| Versions antérieures à Windows 10, dont Windows 7 SP1, et Server 2008 R2 SP1 | Hors qualification RC1 |
| Agent Windows x64 natif, Linux et macOS | Hors périmètre |
| Python 3 | Évolution future |

La mise à niveau ultérieure du serveur Debian 12 Bookworm amd64 de 7808 vers 7812 a réussi (PASS), tout comme les contrôles de l’API et des services après mise à niveau (PASS). Les parcours historiques n’ont pas tous été rejoués sur 7812.

Consultez les [notes de publication](RELEASE_NOTES.fr.md) pour les limitations connues et les détails de qualification. Une validation sur un parc pilote est recommandée avant tout déploiement généralisé.

## Installation, migration et documentation

Les fichiers distribués sont disponibles dans la rubrique [Releases](https://github.com/maxcarpone/PADIT/releases) lorsqu'une version est publiée.

| Guide | Description |
|---|---|
| [Installation neuve](INSTALL.fr.md) | Préparation du serveur, installation de la console, génération et déploiement des agents |
| [Migration serveur](WAPT_DR_DEBIAN10.fr.md) | Sauvegarde WAPT Community Debian 10 et restauration vers PADIT Debian 12 |
| [Transition des agents](TRANSITION.fr.md) | Migration progressive des postes historiques |
| [Changelog](CHANGELOG.fr.md) | Corrections et améliorations |
| [Sécurité](SECURITY_FIXES.fr.md) | Inventaire des CVE et remédiations |
| [Notes de publication](RELEASE_NOTES.fr.md) | Périmètre, qualifications et limitations |

Le BuildKit est un outil de construction distinct des fichiers d'installation. Il n'est pas prévu de le distribuer publiquement avec cette RC1.

## Licence, historique et remerciements

PADIT est un projet indépendant, non affilié à Tranquil IT et distinct du produit WAPT actuellement commercialisé. Il est distribué sous licence GNU GPL version 3 ou ultérieure. Voir [COPYING.txt](COPYING.txt). Les composants tiers restent soumis à leurs licences respectives.

Un remerciement particulier est adressé aux équipes de Tranquil IT pour le travail réalisé sur WAPT Community, sans lequel ce projet n'aurait pas été possible, ainsi que pour la qualité de sa documentation historique.

Ressources d'origine :

- [Dépôt WAPT](https://github.com/tranquilit/WAPT)
- [Site WAPT](https://www.wapt.fr/)
- [Documentation historique WAPT 1.8](https://www.wapt.fr/fr/archives/doc-1.8/)

Les guides PADIT s'appuient notamment sur les connaissances documentées par Tranquil IT. Les attributions et conditions de licence des éventuelles adaptations sont précisées dans les documents concernés.
