# PADIT — Rapport de sécurité de la RC1

[English](SECURITY_FIXES.md) · [Accueil](README.fr.md) · [Changelog](CHANGELOG.fr.md)

Ce rapport documente les travaux de remédiation réalisés depuis WAPT Community 1.8.2.7393 pour PADIT Community 1.8.3 RC1 (binaires 1.8.3.7812, commit `407c3682`). Il ne constitue ni une certification de sécurité ni un audit exhaustif de toutes les dépendances.

## 1. Périmètre et méthode

La RC1 couvre le serveur Debian 12 amd64, la console et l’agent Windows x86. Les travaux sur l’agent Unix pilote sont conservés pour la traçabilité, mais ne constituent pas une qualification de la RC1. L’outillage de construction est distingué des runtimes distribués.

Sources : inventaire de remédiation W109-341D (97 CVE et deux lignes de regroupement), export GitHub Dependabot du 14 décembre 2026 (195 alertes), [changelog](CHANGELOG.fr.md). Les identifiants sont dédupliqués par CVE, ou par GHSA lorsqu’aucune CVE n’est associée. Les commentaires historiques sont des preuves documentaires, pas de nouveaux essais des binaires. Un statut `fixed` peut notamment résulter du retrait d’une dépendance ; `dismissed` peut correspondre à un rétroportage, une non-applicabilité ou une acceptation de risque. Les alertes Dependabot propres au dépôt ne sont pas accessibles par défaut aux lecteurs anonymes. Le présent rapport reproduit leurs statuts et commentaires historiques afin de rester consultable sans accès privilégié. Les numéros d’alertes (#…) sont conservés comme références internes ; les liens associés pointent vers les avis publics de la GitHub Advisory Database (GHSA), et non vers les alertes privées du dépôt.

## 2. Bilan chiffré

| Indicateur | Nombre |
|---|---:|
| Alertes historiques Dependabot | 195 |
| Alertes ouvertes | 0 |
| Alertes `fixed` | 60 |
| Alertes `dismissed` | 135 |
| Motif `fix_started` | 106 |
| Motif `not_used` | 24 |
| Motif `tolerable_risk` | 5 |
| Critiques / élevées / moyennes / faibles | 4 / 94 / 82 / 15 |
| CVE distinctes dans Dependabot | 114 |
| CVE de l’inventaire technique | 97 |
| CVE communes | 83 |
| CVE supplémentaires Dependabot | 31 |
| CVE uniquement dans l’inventaire technique | 14 |
| **CVE distinctes consolidées** | **128** |
| Avis GHSA sans CVE | 15 |

Dans l’inventaire technique seul : 77 CVE sont classées corrigées dans les sources (dont 3 exclusivement Unix pilote), 13 correctifs amont repris, 4 non-applicabilités documentées, 1 retrait du produit, 1 couverture partielle et 1 risque résiduel en outillage. Ces catégories ne constituent pas un décompte de CVE testées sur les binaires RC1. Les 31 CVE supplémentaires sont détaillées séparément ci-dessous.

## 3. Limites et risques résiduels

- Python 2.7.18 est en fin de vie ; les rétroportages ne remplacent pas une migration vers une version maintenue.
- GitPython 2.1.15 reste utilisé dans l’environnement de construction : le retrait du runtime agent ne corrige pas cette version d’outillage. Les avis supplémentaires GitPython ne sont pas individuellement qualifiés dans cet environnement.
- CVE-2022-31117 (ujson) : correction documentée sur Windows et Unix, mais injection déterministe d’échec d’allocation non exercée sous Windows et intégration serveur non démontrée.
- OpenSSL 3.5.9 : les correctifs amont repris ne prouvent pas que chaque CVE était exploitable historiquement, ni que toutes les bibliothèques liées séparément utilisent cette même version. Les commentaires Dependabot datés peuvent décrire un état intermédiaire du serveur (OpenSSL système 3.0.22).
- Les conclusions de non-applicabilité sont bornées aux chemins et configurations examinés ; une modification de configuration peut nécessiter une nouvelle analyse.
- Zéro alerte ouverte ne signifie pas zéro vulnérabilité. Aucun nouveau test CVE ni audit des binaires n’a été réalisé pour établir ce document.

### Console Windows et HTTPS — observations en 7808 et correction en RC1

Les essais complémentaires du 16 décembre 2026 sur PADIT 1.8.3.7808 ont mis en évidence une limitation de la console avec un certificat HTTPS autosigné. Ce constat est distinct de l’inventaire historique des CVE et ne modifie pas ses décomptes ni les statuts Dependabot.

| Contrôle | Résultat observé |
|---|---|
| Certificat serveur : dates de validité et nom DNS (SAN) | PASS |
| Récupération du certificat sans élévation | FAIL — accès refusé dans le répertoire protégé de l’installation |
| Récupération avec élévation et format PEM du certificat | PASS |
| Requête Python/Requests sur `/ping`, certificat explicitement fourni, vérification active | PASS — HTTP 200 |
| Vérification du dépôt et du serveur dans la console avec le certificat sélectionné | FAIL |
| Authentification après enregistrement et redémarrage de la console | FAIL — `certificate verify failed` |

**Situation en 7812.** Le gestionnaire TLS natif Pascal utilise OpenSSL 3.5.9 depuis `777de952`. Il remplace le transport TLS historique d’Indy qui dépendait d’OpenSSL 1.0.2. Indy assure toujours la couche HTTP. Le défaut de vérification HTTPS observé en 7808 est corrigé. Le correctif `407c3682` normalise le chemin du certificat HTTPS embarqué sous `{app}\ssl\server` lors du contrôle de l’inventaire de l’agent. L’empreinte attendue du code Inno reste inchangée.

Activer la vérification HTTPS. Si `verify_cert` est vide ou vaut `0`, le canal reste chiffré mais un tiers peut usurper le serveur et intercepter les échanges. Avec `verify_cert=1`, la vérification utilise les autorités configurées. Un chemin personnalisé désigne le certificat ou le bundle à utiliser. En cas d’échec, aucun repli automatique ne désactive la vérification.

Les anciennes DLL OpenSSL 1.0.2u peuvent subsister sur disque après mise à niveau. Les contrôles de `waptconsole` et `waptpython` ont montré le chargement d’OpenSSL 3.5.9 sans chargement observé des anciennes DLL. Ces contrôles ne couvrent pas tous les processus ni tous les chargements transitoires.

La récupération du certificat peut nécessiter une élévation. Sélectionner manuellement son chemin si nécessaire et le vérifier à chaque nouvelle session. Les améliorations de récupération, de sélection et de conservation des chemins sont reportées en RC2.


## 4. Inventaire technique détaillé

Les statuts et limites ci-dessous reprennent l’inventaire W109-341D. Les références et alertes sont ajoutées pour faciliter la consultation. Les deux lignes de regroupement historiques sont conservées hors décompte.


### certifi

**CVE-2022-23491 — Corrigée dans les sources**

- Versions : 2021.5.30 → 2021.10.8 + magasin Mozilla 2026.10.19
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Retrait des racines TrustCor par mise à jour du magasin Mozilla.
- Qualification et limites : W11, contrôles d’empreintes des racines et chargement OpenSSL PASS. Trois avis W11 clos collectivement.
- Références : 2e8671bd, 90a81bd0, 65cc83f8 ; https://github.com/advisories/GHSA-43fp-rhv2-5gv8
- Dependabot : #20 ([GHSA](https://github.com/advisories/GHSA-43fp-rhv2-5gv8)) (dismissed/fix_started)

**CVE-2023-37920 — Corrigée dans les sources**

- Versions : 2021.5.30 → 2021.10.8 + magasin Mozilla 2026.10.19
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Retrait de la racine e-Tugra.
- Qualification et limites : W11, retrait confirmé. Trois avis W11 clos collectivement.
- Références : 2e8671bd, 90a81bd0, 65cc83f8 ; https://github.com/advisories/GHSA-xqr8-7jwr-rhp7
- Dependabot : #32 ([GHSA](https://github.com/advisories/GHSA-xqr8-7jwr-rhp7)) (dismissed/fix_started)

**CVE-2024-39689 — Corrigée dans les sources**

- Versions : 2021.5.30 → 2021.10.8 + magasin Mozilla 2026.10.19
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Retrait de GLOBALTRUST 2020.
- Qualification et limites : W11, retrait confirmé. Trois avis W11 clos collectivement.
- Références : 2e8671bd, 90a81bd0, 65cc83f8 ; https://github.com/advisories/GHSA-248v-346w-9cwc
- Dependabot : #52 ([GHSA](https://github.com/advisories/GHSA-248v-346w-9cwc)) (dismissed/fix_started)

**CVE-2026-144304 — Corrigée dans les sources**

- Versions : 2021.5.30 → 2021.10.8 + magasin Mozilla 2026.10.19
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Remplace les magasins de certifi et de pip vendored par le bundle contrôlé, avec retrait d’emSign ECC Root CA G3.
- Qualification et limites : W17 : #185 close et tests des deux magasins PASS. L’avis amont du 3 décembre confirme que les trois autres racines réintroduites en 2026.10.19 ne sont pas concernées.
- Références : 65cc83f8 ; https://github.com/advisories/GHSA-6q48-6c7w-9gw2
- Dependabot : #185 ([GHSA](https://github.com/advisories/GHSA-6q48-6c7w-9gw2)) (dismissed/fix_started)


### cryptography

**CVE-2023-23931 — Corrigée dans les sources**

- Versions : 2.5.0 → 3.3.2
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Consolide la vérification des tampons en écriture dans update_into.
- Qualification et limites : H70/H71/H73/H74 : PASS d’intégration documentés, #23 et #63 closes.
- Références : 509442da ; https://github.com/maxcarpone/PADIT/commit/509442da
- Dependabot : #23 ([GHSA](https://github.com/advisories/GHSA-w7pp-m8wf-vj6r)) (dismissed/fix_started), #123 ([GHSA](https://github.com/advisories/GHSA-w7pp-m8wf-vj6r)) (dismissed/not_used)

**CVE-2023-49083 — Corrigée dans les sources**

- Versions : 2.5.0 → 3.3.2
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroporte les gardes de traitement PKCS#7.
- Qualification et limites : H74 : chemins PKCS#7 DER/PEM contrôlés, #173 clos ; contrôle serveur antérieur.
- Références : 3208227f, 509442da ; https://github.com/maxcarpone/PADIT/commit/3208227f
- Dependabot : #172 ([GHSA](https://github.com/advisories/GHSA-jfhm-5ghh-2f97)) (dismissed/fix_started), #173 ([GHSA](https://github.com/advisories/GHSA-jfhm-5ghh-2f97)) (dismissed/fix_started)

**CVE-2023-50782 — Corrigée dans les sources**

- Versions : 2.5.0 → 3.3.2
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Utilise l’implicit rejection RSA PKCS#1 v1.5 de la pile OpenSSL 3.5.9.
- Qualification et limites : H67/H74 : comportement fonctionnel RSA PASS, #39 clos ; audit temporel exhaustif absent.
- Références : 9e7b5787, 295f9545 ; https://github.com/maxcarpone/PADIT/commit/9e7b5787
- Dependabot : #39 ([GHSA](https://github.com/advisories/GHSA-3ww4-gg4f-jr7f)) (dismissed/fix_started), #135 ([GHSA](https://github.com/advisories/GHSA-3ww4-gg4f-jr7f)) (dismissed/not_used)

**CVE-2026-26007 — Corrigée dans les sources**

- Versions : 2.5.0 → 3.3.2
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Protège les parcours SECT/ECDH affectés.
- Qualification et limites : H70/H71/H73/H74 : PASS d’intégration documentés, #23 et #63 closes.
- Références : 509442da ; https://github.com/maxcarpone/PADIT/commit/509442da
- Dependabot : #63 ([GHSA](https://github.com/advisories/GHSA-r6ph-v2qm-q3c2)) (dismissed/fix_started), #154 ([GHSA](https://github.com/advisories/GHSA-r6ph-v2qm-q3c2)) (dismissed/not_used)

**CVE-2026-34073 — Non applicable documentée**

- Versions : 2.5.0 → 3.3.2
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Les chemins de vérification modernes nommés par l’avis ne sont pas présents dans les runtimes agents étudiés.
- Qualification et limites : #68 not_used. H67/H74 n’établissent pas un audit général TLS du serveur.
- Références : d920e58b, f861ff53 ; https://github.com/advisories/GHSA-m959-cc7f-wv43
- Dependabot : #68 ([GHSA](https://github.com/advisories/GHSA-m959-cc7f-wv43)) (dismissed/not_used), #159 ([GHSA](https://github.com/advisories/GHSA-m959-cc7f-wv43)) (dismissed/not_used)


### cryptography / OpenSSL

**DB-GROUPE-OPENSSL — Groupe hors total CVE**

- Versions : Wheels amont historiques → cryptography 3.3.2 recompilée avec OpenSSL 3.5.9
- Périmètre : Serveur ; Windows ; Unix pilote
- Remédiation : Remplacement des wheels pour les modules effectivement recompilés
- Qualification et limites : Alertes #24/#29/#30/#34/#40/#75 closes à H74, correspondance CVE individuelle non documentée dans les pièces examinées.
- Références : d920e58b, f861ff53 ; https://github.com/maxcarpone/PADIT/blob/fd1c3b2b/WAPT_CHECKPOINT.md#L1794
- Dependabot : —


### dnspython

**CVE-2026-114605 — Corrigée dans les sources**

- Versions : Non épinglée dans les manifestes → 1.16.0 + rétroportages
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Borne les pointeurs de compression DNS à 16 sauts.
- Qualification et limites : W18 et W109-83, validations Windows/Unix. #187 et lot #192 à #196.
- Références : fe3a594c, 1655673f ; https://github.com/maxcarpone/PADIT/commit/fe3a594c
- Dependabot : #187 ([GHSA](https://github.com/advisories/GHSA-45c3-73f7-pv4m)) (dismissed/fix_started)

**CVE-2026-128089 — Corrigée dans les sources**

- Versions : Non épinglée dans les manifestes → 1.16.0 + rétroportages
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Contrôle l’intervalle des ports de service dans les enregistrements WKS.
- Qualification et limites : W18 et W109-83, validations Windows/Unix. #187 et lot #192 à #196.
- Références : fe3a594c, 1655673f ; https://github.com/maxcarpone/PADIT/commit/fe3a594c
- Dependabot : #196 ([GHSA](https://github.com/advisories/GHSA-vvf4-9x63-8xvv)) (dismissed/fix_started)


### dnspython / eventlet

**CVE-2023-29483 — Corrigée dans les sources**

- Versions : dnspython non épinglé à 7393 ; Eventlet 0.25.1 → dnspython 1.16.0 / Eventlet 0.33.3, suivant runtime
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroporte les garde-fous DNS TuDoor, dont le traitement de réponses non conformes dans la couche Eventlet.
- Qualification et limites : Déferral W05-C supersédé par W08/W09 ; #175 / #43 closes ; qualifications Python 2.7 x86/Unix.
- Références : d0f4780b, 4bb0b899 ; https://github.com/maxcarpone/PADIT/commit/d0f4780b
- Dependabot : #43 ([GHSA](https://github.com/advisories/GHSA-3rq5-2g8h-59hc)) (dismissed/fix_started), #137 ([GHSA](https://github.com/advisories/GHSA-3rq5-2g8h-59hc)) (dismissed/fix_started), #175 ([GHSA](https://github.com/advisories/GHSA-3rq5-2g8h-59hc)) (dismissed/fix_started)


### eventlet

**CVE-2025-58068 — Corrigée dans les sources**

- Versions : 0.25.1 → 0.33.3
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroporte le traitement des trailers HTTP afin d’éviter leur interprétation comme une autre requête.
- Qualification et limites : W26 : régressions Unix/Windows, #56 et #147 closes ; couche de transport distincte de la reconnexion Windows.
- Références : 09a67574, 5fba724d ; https://github.com/maxcarpone/PADIT/commit/09a67574
- Dependabot : #56 ([GHSA](https://github.com/advisories/GHSA-hw6f-rjfj-j7j7)) (dismissed/fix_started), #147 ([GHSA](https://github.com/advisories/GHSA-hw6f-rjfj-j7j7)) (dismissed/fix_started)


### flask

**CVE-2023-30861 — Corrigée dans les sources**

- Versions : 1.1.1 → 1.1.4
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroporte les protections de cache des réponses dépendant des cookies de session.
- Qualification et limites : W13 : #27/#65 closes après contrôles des sessions et construction Windows ; contrôles Bookworm U82.
- Références : 834df22d, bef77a0d, d9530910 ; https://github.com/maxcarpone/PADIT/commit/834df22d
- Dependabot : #27 ([GHSA](https://github.com/advisories/GHSA-m2qf-hxjv-5gpq)) (dismissed/fix_started), #127 ([GHSA](https://github.com/advisories/GHSA-m2qf-hxjv-5gpq)) (dismissed/fix_started)

**CVE-2026-27205 — Corrigée dans les sources**

- Versions : 1.1.1 → 1.1.4
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroporte les protections de cache des réponses dépendant des cookies de session.
- Qualification et limites : W13 : #27/#65 closes après contrôles des sessions et construction Windows ; contrôles Bookworm U82.
- Références : 834df22d, bef77a0d, d9530910 ; https://github.com/maxcarpone/PADIT/commit/834df22d
- Dependabot : #65 ([GHSA](https://github.com/advisories/GHSA-68rp-wp8r-4726)) (dismissed/fix_started), #156 ([GHSA](https://github.com/advisories/GHSA-68rp-wp8r-4726)) (dismissed/fix_started)


### future

**CVE-2022-40899 — Corrigée dans les sources**

- Versions : 0.17.1 (Windows) / 0.16.0 (serveur) → 1.0.0
- Périmètre : Serveur Debian 12 ; Agent Windows x86
- Remédiation : Mise à niveau 0.18.3 sur Bookworm, puis 1.0.0. Agent aligné à 1.0.0.
- Qualification et limites : Historique §51.4 puis M01. Alerte serveur fermée après validation.
- Références : 01df5a8f, 14da06e8 ; https://github.com/maxcarpone/PADIT/commit/01df5a8f
- Dependabot : #22 ([GHSA](https://github.com/advisories/GHSA-v3c5-jqr6-7qm8)) (fixed), #122 ([GHSA](https://github.com/advisories/GHSA-v3c5-jqr6-7qm8)) (fixed)


### gitpython

**CVE-2022-24439 — Résiduelle en outillage**

- Versions : 2.1.14 → Absent du runtime distribué ; 2.1.15 dans le Python de construction
- Périmètre : Agent Windows x86 ; environnement de build Windows
- Remédiation : Retire GitPython du runtime agent et l’isole dans le Python de construction. Aucune mise à jour corrective du GitPython 2.1.15 d’outillage.
- Qualification et limites : Historique §49 : #21 clos administrativement après retrait du manifeste agent ; reste applicable à la version d’outillage selon l’avis GitHub.
- Références : 6040550e, 1f98af81 ; https://github.com/advisories/GHSA-hcpj-qp55-gfph
- Dependabot : #21 ([GHSA](https://github.com/advisories/GHSA-hcpj-qp55-gfph)) (fixed)


### GitPython

**DB-GROUPE-GITPYTHON — Groupe hors total CVE**

- Versions : 2.1.14 → Absent de l’agent ; 2.1.15 dans l’outillage
- Périmètre : Windows ; outillage
- Remédiation : Retrait du runtime
- Qualification et limites : 34 alertes fermées automatiquement lors du retrait dont trois critiques ; hors CVE-2022-24439, correspondance individuelle indisponible.
- Références : 1f98af81 ; https://github.com/maxcarpone/PADIT/blob/fd1c3b2b/WAPT_HISTORY.md#L7705
- Dependabot : —


### idna

**CVE-2024-3651 — Corrigée dans les sources**

- Versions : 2.8 pour Python 2 ; 3.2 pour Python > 3.5 dans le manifeste 7393 → 2.10
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroportage des contrôles de taille et de comportement des labels IDNA, avec traitement incrémental et point terminal.
- Qualification et limites : W15 : tests Unix/Windows et clôture #42/#74.
- Références : 5e3fdfdf, 93ad2c26, dcb62ba3 ; https://github.com/maxcarpone/PADIT/commit/5e3fdfdf
- Dependabot : #42 ([GHSA](https://github.com/advisories/GHSA-jjg7-2v4v-x38h)) (dismissed/fix_started)

**CVE-2026-45409 — Corrigée dans les sources**

- Versions : 2.8 pour Python 2 ; 3.2 pour Python > 3.5 dans le manifeste 7393 → 2.10
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroportage des contrôles de taille et de comportement des labels IDNA, avec traitement incrémental et point terminal.
- Qualification et limites : W15 : tests Unix/Windows et clôture #42/#74.
- Références : 5e3fdfdf, 93ad2c26, dcb62ba3 ; https://github.com/maxcarpone/PADIT/commit/5e3fdfdf
- Dependabot : #74 ([GHSA](https://github.com/advisories/GHSA-65pc-fj4g-8rjx)) (dismissed/fix_started)


### jinja2

**CVE-2024-22195 — Corrigée dans les sources**

- Versions : 2.10.1 → 2.11.3
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Vérifie les clés dangereuses de l’attribut xmlattr.
- Qualification et limites : W14 et U82 : qualifications existantes, lot #38/#44/#51/#53 clos.
- Références : 0141e4e4, e0221eb6, 571a91e5, 9fe4b1e8 ; https://github.com/maxcarpone/PADIT/commit/0141e4e4
- Dependabot : #38 ([GHSA](https://github.com/advisories/GHSA-h5c8-rqwp-cp95)) (dismissed/fix_started), #134 ([GHSA](https://github.com/advisories/GHSA-h5c8-rqwp-cp95)) (dismissed/fix_started)

**CVE-2024-34064 — Corrigée dans les sources**

- Versions : 2.10.1 → 2.11.3
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Complète le filtrage des séparateurs et caractères interdits dans xmlattr.
- Qualification et limites : W14 et U82 : qualifications existantes, lot #38/#44/#51/#53 clos.
- Références : 0141e4e4, e0221eb6, 571a91e5, 9fe4b1e8 ; https://github.com/maxcarpone/PADIT/commit/0141e4e4
- Dependabot : #44 ([GHSA](https://github.com/advisories/GHSA-h75v-3vvj-5mfj)) (dismissed/fix_started), #138 ([GHSA](https://github.com/advisories/GHSA-h75v-3vvj-5mfj)) (dismissed/fix_started)

**CVE-2024-56326 — Corrigée dans les sources**

- Versions : 2.10.1 → 2.11.3
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Durcit les appels indirects au formatage dans le sandbox.
- Qualification et limites : W14 et U82 : qualifications existantes, lot #38/#44/#51/#53 clos.
- Références : 0141e4e4, e0221eb6, 571a91e5, 9fe4b1e8 ; https://github.com/maxcarpone/PADIT/commit/0141e4e4
- Dependabot : #51 ([GHSA](https://github.com/advisories/GHSA-q2x7-8rv6-6q7h)) (dismissed/fix_started), #143 ([GHSA](https://github.com/advisories/GHSA-q2x7-8rv6-6q7h)) (dismissed/fix_started)

**CVE-2025-27516 — Corrigée dans les sources**

- Versions : 2.10.1 → 2.11.3
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Applique les contrôles du sandbox aux accès par le filtre attr.
- Qualification et limites : W14 et U82 : qualifications existantes, lot #38/#44/#51/#53 clos.
- Références : 0141e4e4, e0221eb6, 571a91e5, 9fe4b1e8 ; https://github.com/maxcarpone/PADIT/commit/0141e4e4
- Dependabot : #53 ([GHSA](https://github.com/advisories/GHSA-cpwx-vrp4-4pq7)) (dismissed/fix_started), #144 ([GHSA](https://github.com/advisories/GHSA-cpwx-vrp4-4pq7)) (dismissed/fix_started)


### lxml

**CVE-2018-19787 — Corrigée dans les sources**

- Versions : 4.1.1 → 5.0.2
- Périmètre : Serveur Debian 12
- Remédiation : Mise à niveau de 4.1.1 à 4.9.4 puis 5.0.2 ; ancien lot couvert par la montée de version.
- Qualification et limites : Historique §51.4 : cinq alertes closes après mise à niveau. Statut live non consultable.
- Références : 2e04ac61, fbaf3047 ; https://github.com/maxcarpone/PADIT/commit/2e04ac61
- Dependabot : #118 ([GHSA](https://github.com/advisories/GHSA-xp26-p53h-6h2p)) (fixed)

**CVE-2020-27783 — Corrigée dans les sources**

- Versions : 4.1.1 → 5.0.2
- Périmètre : Serveur Debian 12
- Remédiation : Mise à niveau de 4.1.1 à 4.9.4 puis 5.0.2 ; ancien lot couvert par la montée de version.
- Qualification et limites : Historique §51.4 : cinq alertes closes après mise à niveau. Statut live non consultable.
- Références : 2e04ac61, fbaf3047 ; https://github.com/maxcarpone/PADIT/commit/2e04ac61
- Dependabot : #112 ([GHSA](https://github.com/advisories/GHSA-pgww-xf46-h92r)) (fixed)

**CVE-2021-28957 — Corrigée dans les sources**

- Versions : 4.1.1 → 5.0.2
- Périmètre : Serveur Debian 12
- Remédiation : Mise à niveau de 4.1.1 à 4.9.4 puis 5.0.2 ; ancien lot couvert par la montée de version.
- Qualification et limites : Historique §51.4 : cinq alertes closes après mise à niveau. Statut live non consultable.
- Références : 2e04ac61, fbaf3047 ; https://github.com/maxcarpone/PADIT/commit/2e04ac61
- Dependabot : #114 ([GHSA](https://github.com/advisories/GHSA-jq4v-f5q6-mjqq)) (fixed)

**CVE-2021-43818 — Corrigée dans les sources**

- Versions : 4.1.1 → 5.0.2
- Périmètre : Serveur Debian 12
- Remédiation : Mise à niveau de 4.1.1 à 4.9.4 puis 5.0.2 ; ancien lot couvert par la montée de version.
- Qualification et limites : Historique §51.4 : cinq alertes closes après mise à niveau. Statut live non consultable.
- Références : 2e04ac61, fbaf3047 ; https://github.com/maxcarpone/PADIT/commit/2e04ac61
- Dependabot : #116 ([GHSA](https://github.com/advisories/GHSA-55x5-fj6c-h6m8)) (fixed)

**CVE-2022-2309 — Corrigée dans les sources**

- Versions : 4.1.1 → 5.0.2
- Périmètre : Serveur Debian 12
- Remédiation : Mise à niveau de 4.1.1 à 4.9.4 puis 5.0.2 ; ancien lot couvert par la montée de version.
- Qualification et limites : Historique §51.4 : cinq alertes closes après mise à niveau. Statut live non consultable.
- Références : 2e04ac61, fbaf3047 ; https://github.com/maxcarpone/PADIT/commit/2e04ac61
- Dependabot : #121 ([GHSA](https://github.com/advisories/GHSA-wrxv-2j5q-m38w)) (fixed)

**CVE-2026-41066 — Corrigée dans les sources**

- Versions : 4.1.1 → 5.0.2
- Périmètre : Serveur Debian 12
- Remédiation : Restreint par défaut la résolution aux entités internes pour ETCompatXMLParser et iterparse.
- Qualification et limites : #160 d’abord ouverte dans l’historique ; patch du constructeur Bookworm et contrôles XML ciblés. Bilan serveur ultérieur sans alerte ouverte.
- Références : fbaf3047 ; https://github.com/advisories/GHSA-vfmq-68hx-4jfw
- Dependabot : #160 ([GHSA](https://github.com/advisories/GHSA-vfmq-68hx-4jfw)) (dismissed/fix_started)


### OpenSSL

**CVE-2026-35189 — Correctif amont repris**

- Versions : 1.0.2u (outil Windows historique) ; versions liées historiques variables → 3.5.9 (pile OpenSSL contrôlée)
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Allocation excessive lors du traitement des points de distribution de CRL relatifs
- Qualification et limites : Repris avec la version amont qualifiée. Pas de mesure d’exposition historique ou de test PADIT spécifique à ce CVE. Les bibliothèques liées séparément restent hors de cette attestation.
- Références : 9e7b5787, 295f9545, 227805c6, c2278fa5 ; https://github.com/openssl/openssl/releases/tag/openssl-3.5.9
- Dependabot : —

**CVE-2026-35191 — Correctif amont repris**

- Versions : 1.0.2u (outil Windows historique) ; versions liées historiques variables → 3.5.9 (pile OpenSSL contrôlée)
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Comptabilisation du crédit anti-amplification QUIC avant validation
- Qualification et limites : Repris avec la version amont qualifiée. Pas de mesure d’exposition historique ou de test PADIT spécifique à ce CVE. Les bibliothèques liées séparément restent hors de cette attestation.
- Références : 9e7b5787, 295f9545, 227805c6, c2278fa5 ; https://github.com/openssl/openssl/releases/tag/openssl-3.5.9
- Dependabot : —

**CVE-2026-42772 — Correctif amont repris**

- Versions : 1.0.2u (outil Windows historique) ; versions liées historiques variables → 3.5.9 (pile OpenSSL contrôlée)
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Coût CPU du réassemblage des fragments QUIC
- Qualification et limites : Repris avec la version amont qualifiée. Pas de mesure d’exposition historique ou de test PADIT spécifique à ce CVE. Les bibliothèques liées séparément restent hors de cette attestation.
- Références : 9e7b5787, 295f9545, 227805c6, c2278fa5 ; https://github.com/openssl/openssl/releases/tag/openssl-3.5.9
- Dependabot : —

**CVE-2026-54872 — Correctif amont repris**

- Versions : 1.0.2u (outil Windows historique) ; versions liées historiques variables → 3.5.9 (pile OpenSSL contrôlée)
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Canal auxiliaire de multiplication scalaire sur certaines courbes EC
- Qualification et limites : Repris avec la version amont qualifiée. Pas de mesure d’exposition historique ou de test PADIT spécifique à ce CVE. Les bibliothèques liées séparément restent hors de cette attestation.
- Références : 9e7b5787, 295f9545, 227805c6, c2278fa5 ; https://github.com/openssl/openssl/releases/tag/openssl-3.5.9
- Dependabot : —

**CVE-2026-54873 — Correctif amont repris**

- Versions : 1.0.2u (outil Windows historique) ; versions liées historiques variables → 3.5.9 (pile OpenSSL contrôlée)
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Limites des métadonnées des fragments de flux QUIC
- Qualification et limites : Repris avec la version amont qualifiée. Pas de mesure d’exposition historique ou de test PADIT spécifique à ce CVE. Les bibliothèques liées séparément restent hors de cette attestation.
- Références : 9e7b5787, 295f9545, 227805c6, c2278fa5 ; https://github.com/openssl/openssl/releases/tag/openssl-3.5.9
- Dependabot : —

**CVE-2026-54875 — Correctif amont repris**

- Versions : 1.0.2u (outil Windows historique) ; versions liées historiques variables → 3.5.9 (pile OpenSSL contrôlée)
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Calcul scalaire SM2 non constant sur ARM64 et RISC-V
- Qualification et limites : Repris avec la version amont qualifiée. Pas de mesure d’exposition historique ou de test PADIT spécifique à ce CVE. Les bibliothèques liées séparément restent hors de cette attestation.
- Références : 9e7b5787, 295f9545, 227805c6, c2278fa5 ; https://github.com/openssl/openssl/releases/tag/openssl-3.5.9
- Dependabot : —

**CVE-2026-72897 — Correctif amont repris**

- Versions : 1.0.2u (outil Windows historique) ; versions liées historiques variables → 3.5.9 (pile OpenSSL contrôlée)
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Accès hors limites au changement de contexte durant la négociation TLS
- Qualification et limites : Repris avec la version amont qualifiée. Pas de mesure d’exposition historique ou de test PADIT spécifique à ce CVE. Les bibliothèques liées séparément restent hors de cette attestation.
- Références : 9e7b5787, 295f9545, 227805c6, c2278fa5 ; https://github.com/openssl/openssl/releases/tag/openssl-3.5.9
- Dependabot : —

**CVE-2026-75804 — Correctif amont repris**

- Versions : 1.0.2u (outil Windows historique) ; versions liées historiques variables → 3.5.9 (pile OpenSSL contrôlée)
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Application du contrôle de flux QUIC au niveau connexion
- Qualification et limites : Repris avec la version amont qualifiée. Pas de mesure d’exposition historique ou de test PADIT spécifique à ce CVE. Les bibliothèques liées séparément restent hors de cette attestation.
- Références : 9e7b5787, 295f9545, 227805c6, c2278fa5 ; https://github.com/openssl/openssl/releases/tag/openssl-3.5.9
- Dependabot : —

**CVE-2026-75805 — Correctif amont repris**

- Versions : 1.0.2u (outil Windows historique) ; versions liées historiques variables → 3.5.9 (pile OpenSSL contrôlée)
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Déréférencement nul lors du traitement d’une révocation CMP côté client
- Qualification et limites : Repris avec la version amont qualifiée. Pas de mesure d’exposition historique ou de test PADIT spécifique à ce CVE. Les bibliothèques liées séparément restent hors de cette attestation.
- Références : 9e7b5787, 295f9545, 227805c6, c2278fa5 ; https://github.com/openssl/openssl/releases/tag/openssl-3.5.9
- Dependabot : —

**CVE-2026-75806 — Correctif amont repris**

- Versions : 1.0.2u (outil Windows historique) ; versions liées historiques variables → 3.5.9 (pile OpenSSL contrôlée)
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Traitement des petits enregistrements AEAD DTLS 1.2 non authentifiés
- Qualification et limites : Repris avec la version amont qualifiée. Pas de mesure d’exposition historique ou de test PADIT spécifique à ce CVE. Les bibliothèques liées séparément restent hors de cette attestation.
- Références : 9e7b5787, 295f9545, 227805c6, c2278fa5 ; https://github.com/openssl/openssl/releases/tag/openssl-3.5.9
- Dependabot : —

**CVE-2026-77696 — Correctif amont repris**

- Versions : 1.0.2u (outil Windows historique) ; versions liées historiques variables → 3.5.9 (pile OpenSSL contrôlée)
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Canal auxiliaire lors de la génération des signatures SM2
- Qualification et limites : Repris avec la version amont qualifiée. Pas de mesure d’exposition historique ou de test PADIT spécifique à ce CVE. Les bibliothèques liées séparément restent hors de cette attestation.
- Références : 9e7b5787, 295f9545, 227805c6, c2278fa5 ; https://github.com/openssl/openssl/releases/tag/openssl-3.5.9
- Dependabot : —

**CVE-2026-84782 — Correctif amont repris**

- Versions : 1.0.2u (outil Windows historique) ; versions liées historiques variables → 3.5.9 (pile OpenSSL contrôlée)
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Réémission des messages DTLS depuis un décalage périmé
- Qualification et limites : Repris avec la version amont qualifiée. Pas de mesure d’exposition historique ou de test PADIT spécifique à ce CVE. Les bibliothèques liées séparément restent hors de cette attestation.
- Références : 9e7b5787, 295f9545, 227805c6, c2278fa5 ; https://github.com/openssl/openssl/releases/tag/openssl-3.5.9
- Dependabot : —

**CVE-2026-84784 — Correctif amont repris**

- Versions : 1.0.2u (outil Windows historique) ; versions liées historiques variables → 3.5.9 (pile OpenSSL contrôlée)
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Limitation de la file des demandes de retrait d’identifiants QUIC
- Qualification et limites : Repris avec la version amont qualifiée. Pas de mesure d’exposition historique ou de test PADIT spécifique à ce CVE. Les bibliothèques liées séparément restent hors de cette attestation.
- Références : 9e7b5787, 295f9545, 227805c6, c2278fa5 ; https://github.com/openssl/openssl/releases/tag/openssl-3.5.9
- Dependabot : —


### psutil

**CVE-2019-18874 — Corrigée dans les sources**

- Versions : 3.4.2 → 6.1.1
- Périmètre : Serveur Debian 12 ; Agent Windows x86
- Remédiation : Mise à niveau de psutil.
- Qualification et limites : Historique §51.4, alerte serveur fermée après mise à jour. Pas de test CVE Windows distinct documenté.
- Références : f55da2d1 ; https://github.com/maxcarpone/PADIT/commit/f55da2d1
- Dependabot : #15 ([GHSA](https://github.com/advisories/GHSA-qfc5-mcwq-26q8)) (fixed), #110 ([GHSA](https://github.com/advisories/GHSA-qfc5-mcwq-26q8)) (fixed)


### pyasn1

**CVE-2026-23490 — Corrigée dans les sources**

- Versions : Non épinglée dans les manifestes → 0.5.1
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Corrections de sécurité des décodeurs ASN.1 avec compatibilité Python 2.7 ; une rustine par CVE dans utils/patch-pyasn1-0.5.1.
- Qualification et limites : W05-A : validation de la série Windows ; alertes #176 à #179 closes ; construction séparée Unix.
- Références : b403275d, d0052413, 61c8593e ; https://github.com/maxcarpone/PADIT/commit/b403275d
- Dependabot : —

**CVE-2026-30922 — Corrigée dans les sources**

- Versions : Non épinglée dans les manifestes → 0.5.1
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Corrections de sécurité des décodeurs ASN.1 avec compatibilité Python 2.7 ; une rustine par CVE dans utils/patch-pyasn1-0.5.1.
- Qualification et limites : W05-A : validation de la série Windows ; alertes #176 à #179 closes ; construction séparée Unix.
- Références : b403275d, d0052413, 61c8593e ; https://github.com/maxcarpone/PADIT/commit/b403275d
- Dependabot : #176 ([GHSA](https://github.com/advisories/GHSA-jr27-m4p2-rc6r)) (fixed), #180 ([GHSA](https://github.com/advisories/GHSA-jr27-m4p2-rc6r)) (dismissed/fix_started)

**CVE-2026-59884 — Corrigée dans les sources**

- Versions : Non épinglée dans les manifestes → 0.5.1
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Corrections de sécurité des décodeurs ASN.1 avec compatibilité Python 2.7 ; une rustine par CVE dans utils/patch-pyasn1-0.5.1.
- Qualification et limites : W05-A : validation de la série Windows ; alertes #176 à #179 closes ; construction séparée Unix.
- Références : b403275d, d0052413, 61c8593e ; https://github.com/maxcarpone/PADIT/commit/b403275d
- Dependabot : #179 ([GHSA](https://github.com/advisories/GHSA-m4p7-r5rc-7g4j)) (fixed), #183 ([GHSA](https://github.com/advisories/GHSA-m4p7-r5rc-7g4j)) (dismissed/fix_started)

**CVE-2026-59885 — Corrigée dans les sources**

- Versions : Non épinglée dans les manifestes → 0.5.1
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Corrections de sécurité des décodeurs ASN.1 avec compatibilité Python 2.7 ; une rustine par CVE dans utils/patch-pyasn1-0.5.1.
- Qualification et limites : W05-A : validation de la série Windows ; alertes #176 à #179 closes ; construction séparée Unix.
- Références : b403275d, d0052413, 61c8593e ; https://github.com/maxcarpone/PADIT/commit/b403275d
- Dependabot : #177 ([GHSA](https://github.com/advisories/GHSA-8ppf-4f7h-5ppj)) (fixed), #181 ([GHSA](https://github.com/advisories/GHSA-8ppf-4f7h-5ppj)) (dismissed/fix_started)

**CVE-2026-59886 — Corrigée dans les sources**

- Versions : Non épinglée dans les manifestes → 0.5.1
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Corrections de sécurité des décodeurs ASN.1 avec compatibilité Python 2.7 ; une rustine par CVE dans utils/patch-pyasn1-0.5.1.
- Qualification et limites : W05-A : validation de la série Windows ; alertes #176 à #179 closes ; construction séparée Unix.
- Références : b403275d, d0052413, 61c8593e ; https://github.com/maxcarpone/PADIT/commit/b403275d
- Dependabot : #178 ([GHSA](https://github.com/advisories/GHSA-hm4w-wwcw-mr6r)) (fixed), #182 ([GHSA](https://github.com/advisories/GHSA-hm4w-wwcw-mr6r)) (dismissed/fix_started)

**CVE-2026-119194 — Corrigée dans les sources**

- Versions : Non épinglée dans les manifestes → 0.5.1
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Sécurise le décodage sans schéma face aux collisions de tags.
- Qualification et limites : W21 : 1 174 tests signalés, trois ignorés et zéro échec par plateforme ; #188/#189/#191/#190 closes. Qualification initiale sur wheel isolée.
- Références : 3a9c2e88 ; https://github.com/maxcarpone/PADIT/commit/3a9c2e88
- Dependabot : #188 ([GHSA](https://github.com/advisories/GHSA-fm9c-5rcf-2q5p)) (dismissed/fix_started)

**CVE-2026-119195 — Corrigée dans les sources**

- Versions : Non épinglée dans les manifestes → 0.5.1
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Durcit l’assemblage OCTET STRING et ANY.
- Qualification et limites : W21 : 1 174 tests signalés, trois ignorés et zéro échec par plateforme ; #188/#189/#191/#190 closes. Qualification initiale sur wheel isolée.
- Références : 3a9c2e88 ; https://github.com/maxcarpone/PADIT/commit/3a9c2e88
- Dependabot : #189 ([GHSA](https://github.com/advisories/GHSA-9m75-vc3g-4x39)) (dismissed/fix_started)

**CVE-2026-119196 — Corrigée dans les sources**

- Versions : Non épinglée dans les manifestes → 0.5.1
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Durcit l’assemblage des fragments BIT STRING.
- Qualification et limites : W21 : 1 174 tests signalés, trois ignorés et zéro échec par plateforme ; #188/#189/#191/#190 closes. Qualification initiale sur wheel isolée.
- Références : 3a9c2e88 ; https://github.com/maxcarpone/PADIT/commit/3a9c2e88
- Dependabot : #191 ([GHSA](https://github.com/advisories/GHSA-2qm8-x737-gmw5)) (dismissed/fix_started)

**CVE-2026-119197 — Corrigée dans les sources**

- Versions : Non épinglée dans les manifestes → 0.5.1
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Durcit le décodage de la mantisse binaire REAL.
- Qualification et limites : W21 : 1 174 tests signalés, trois ignorés et zéro échec par plateforme ; #188/#189/#191/#190 closes. Qualification initiale sur wheel isolée.
- Références : 3a9c2e88 ; https://github.com/maxcarpone/PADIT/commit/3a9c2e88
- Dependabot : #190 ([GHSA](https://github.com/advisories/GHSA-mm57-4v3p-rchx)) (dismissed/fix_started)


### pylint

**CVE-2026-114608 — Retirée du produit**

- Versions : 1.7.4 → Absent des runtimes de production
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Retire pylint et sa dépendance astroid des runtimes de production.
- Qualification et limites : W19 : absence et imports validés. #186 clos. Des wheels de travail historiques peuvent subsister.
- Références : b3099c8a ; https://github.com/maxcarpone/PADIT/commit/b3099c8a
- Dependabot : #186 ([GHSA](https://github.com/advisories/GHSA-22qq-2fwx-7p67)) (fixed)


### pyOpenSSL

**CVE-2026-27448 — Corrigée dans les sources**

- Versions : 19.0.0 → 19.0.0
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Corrige le callback SNI TLS, avec tests d’exceptions et de propagation.
- Qualification et limites : W28/U77 : régression TLS existante PASS ; #66 et #157 documentées.
- Références : bc03a837, 6875d54f, ed8e35a6 ; https://github.com/maxcarpone/PADIT/commit/bc03a837
- Dependabot : #66 ([GHSA](https://github.com/advisories/GHSA-vp96-hxj8-p424)) (dismissed/fix_started), #157 ([GHSA](https://github.com/advisories/GHSA-vp96-hxj8-p424)) (dismissed/fix_started)


### python-engineio

**CVE-2026-48802 — Non applicable documentée**

- Versions : 3.10.0 → 3.11.2
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Scénario de création excessive de tâches heartbeat écarté pour les chemins étudiés.
- Qualification et limites : #76/#77 not_used ; conclusion bornée aux transports et rôles examinés par W24.
- Références : W24, 53adb083 ;
- Dependabot : #77 ([GHSA](https://github.com/advisories/GHSA-cgwc-pv48-fhj5)) (dismissed/not_used), #166 ([GHSA](https://github.com/advisories/GHSA-cgwc-pv48-fhj5)) (dismissed/not_used)

**CVE-2026-48809 — Non applicable documentée**

- Versions : 3.10.0 → 3.11.2
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Chemins ASGI polling et aiohttp WebSocket sans usage dans la configuration étudiée.
- Qualification et limites : #76/#77 not_used ; conclusion bornée aux transports et rôles examinés par W24.
- Références : W24, 53adb083 ;
- Dependabot : #76 ([GHSA](https://github.com/advisories/GHSA-m9gh-vj53-gvh9)) (dismissed/not_used), #165 ([GHSA](https://github.com/advisories/GHSA-m9gh-vj53-gvh9)) (dismissed/not_used)


### python-ldap

**CVE-2021-46823 — Corrigée dans les sources**

- Versions : 3.2.0 (manifest Unix 7393) → 3.3.1 avec correctifs
- Périmètre : Agent Unix pilote
- Remédiation : Rétroportages LDAP sur la pile Unix séparée. Le premier couvre un risque ReDoS.
- Qualification et limites : W07/U77 : runtime et tests de sécurité validés ; installation fonctionnelle de l’agent Unix gelée. Ne pas attribuer à l’agent Windows.
- Références : 27d530cc, 7b652210 ; https://github.com/maxcarpone/PADIT/commit/27d530cc
- Dependabot : #3 ([GHSA](https://github.com/advisories/GHSA-qfr5-wjpw-q4c4)) (dismissed/fix_started)

**CVE-2025-61911 — Corrigée dans les sources**

- Versions : 3.2.0 (manifest Unix 7393) → 3.3.1 avec correctifs
- Périmètre : Agent Unix pilote
- Remédiation : Rétroportages LDAP sur la pile Unix séparée. Le premier couvre un risque ReDoS.
- Qualification et limites : W07/U77 : runtime et tests de sécurité validés ; installation fonctionnelle de l’agent Unix gelée. Ne pas attribuer à l’agent Windows.
- Références : 27d530cc, 7b652210 ; https://github.com/maxcarpone/PADIT/commit/27d530cc
- Dependabot : #6 ([GHSA](https://github.com/advisories/GHSA-r7r6-cc7p-4v5m)) (dismissed/fix_started)

**CVE-2025-61912 — Corrigée dans les sources**

- Versions : 3.2.0 (manifest Unix 7393) → 3.3.1 avec correctifs
- Périmètre : Agent Unix pilote
- Remédiation : Rétroportages LDAP sur la pile Unix séparée. Le premier couvre un risque ReDoS.
- Qualification et limites : W07/U77 : runtime et tests de sécurité validés ; installation fonctionnelle de l’agent Unix gelée. Ne pas attribuer à l’agent Windows.
- Références : 27d530cc, 7b652210 ; https://github.com/maxcarpone/PADIT/commit/27d530cc
- Dependabot : #7 ([GHSA](https://github.com/advisories/GHSA-p34h-wq7j-h5v6)) (dismissed/fix_started)


### python-socketio

**CVE-2025-61765 — Non applicable documentée**

- Versions : 4.3.1 → 4.4.0
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Configuration sans gestionnaire de files interserveurs soumis à la désérialisation pickle.
- Qualification et limites : #57 et #148 not_used : BaseManager serveur, agent Windows avec socketIO-client-2. Toute activation d’un backend de queue requiert une nouvelle analyse.
- Références : W27, 6f55521e ;
- Dependabot : #57 ([GHSA](https://github.com/advisories/GHSA-g8c6-8fjj-2r4m)) (dismissed/not_used), #148 ([GHSA](https://github.com/advisories/GHSA-g8c6-8fjj-2r4m)) (dismissed/not_used)

**CVE-2026-48804 — Corrigée dans les sources**

- Versions : 4.3.1 → 4.4.0
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Refuse les paquets binaires avant connexion au namespace et purge l’état binaire à la déconnexion.
- Qualification et limites : W23/U77 : régression dédiée, #78 clos. Distinct du cycle de reconnexion de socketIO-client-2 dans l’agent.
- Références : 38e4ffc8, 5ce7c0eb ; https://github.com/maxcarpone/PADIT/commit/38e4ffc8
- Dependabot : #78 ([GHSA](https://github.com/advisories/GHSA-5w7q-77mv-v69f)) (dismissed/fix_started), #167 ([GHSA](https://github.com/advisories/GHSA-5w7q-77mv-v69f)) (dismissed/tolerable_risk)


### pywin32

**CVE-2021-32559 — Corrigée dans les sources**

- Versions : 227 dans le bootstrap historique → 228 avec modules ACL recompilés
- Périmètre : Agent Windows x86
- Remédiation : Reconstruit les modules ACL pywintypes27.dll et win32security.pyd à partir des sources b228 corrigées.
- Qualification et limites : W05-B : sept variantes ACL PASS et #174 clos.
- Références : fc83e60a ; https://github.com/maxcarpone/PADIT/commit/fc83e60a
- Dependabot : #174 ([GHSA](https://github.com/advisories/GHSA-hwfp-hg2m-9vr2)) (dismissed/fix_started)


### requests

**CVE-2023-32681 — Corrigée dans les sources**

- Versions : 2.26.0 → 2.27.1
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Retrait de Proxy-Authorization lorsque la redirection ne doit pas transmettre ces identifiants.
- Qualification et limites : Historique §51.4 et W10 : quatre validations ; lot d’alertes #28/#46/#54/#67 traité.
- Références : 19d1e444, 75fe5fb0, 3ba70936, 8e63b72c, 0fc9e382 ; https://github.com/maxcarpone/PADIT/commit/19d1e444
- Dependabot : #28 ([GHSA](https://github.com/advisories/GHSA-j8r2-6x86-q33q)) (dismissed/fix_started), #128 ([GHSA](https://github.com/advisories/GHSA-j8r2-6x86-q33q)) (dismissed/fix_started)

**CVE-2024-35195 — Corrigée dans les sources**

- Versions : 2.26.0 → 2.27.1
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Isolation des connexions selon les paramètres de vérification TLS.
- Qualification et limites : Historique §51.4 et W10 : quatre validations ; lot d’alertes #28/#46/#54/#67 traité.
- Références : 19d1e444, 75fe5fb0, 3ba70936, 8e63b72c, 0fc9e382 ; https://github.com/maxcarpone/PADIT/commit/19d1e444
- Dependabot : #46 ([GHSA](https://github.com/advisories/GHSA-9wx4-h78v-vm56)) (dismissed/fix_started), #140 ([GHSA](https://github.com/advisories/GHSA-9wx4-h78v-vm56)) (dismissed/fix_started)

**CVE-2024-47081 — Corrigée dans les sources**

- Versions : 2.26.0 → 2.27.1
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Recherche netrc avec le nom d’hôte correctement normalisé.
- Qualification et limites : Historique §51.4 et W10 : quatre validations ; lot d’alertes #28/#46/#54/#67 traité.
- Références : 19d1e444, 75fe5fb0, 3ba70936, 8e63b72c, 0fc9e382 ; https://github.com/maxcarpone/PADIT/commit/19d1e444
- Dependabot : #54 ([GHSA](https://github.com/advisories/GHSA-9hjg-9r4m-mvj7)) (dismissed/fix_started), #145 ([GHSA](https://github.com/advisories/GHSA-9hjg-9r4m-mvj7)) (dismissed/fix_started)

**CVE-2026-25645 — Corrigée dans les sources**

- Versions : 2.26.0 → 2.27.1
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Création de fichiers temporaires uniques pour les opérations de certificats.
- Qualification et limites : Historique §51.4 et W10 : quatre validations ; lot d’alertes #28/#46/#54/#67 traité.
- Références : 19d1e444, 75fe5fb0, 3ba70936, 8e63b72c, 0fc9e382 ; https://github.com/maxcarpone/PADIT/commit/19d1e444
- Dependabot : #67 ([GHSA](https://github.com/advisories/GHSA-gc5v-m9x4-r6x2)) (dismissed/fix_started), #158 ([GHSA](https://github.com/advisories/GHSA-gc5v-m9x4-r6x2)) (dismissed/fix_started)


### rpyc

**CVE-2024-27758 — Corrigée dans les sources**

- Versions : 4.0.2 → 4.1.5
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroporte les contrôles d’accès aux attributs dans la couche RPC.
- Qualification et limites : W22 : tests de sécurité et constructions documentés ; #41 clos.
- Références : 626326bb, c3b2bd83, 8e15f5e3 ; https://github.com/maxcarpone/PADIT/commit/626326bb
- Dependabot : #41 ([GHSA](https://github.com/advisories/GHSA-h5cg-53g7-gqjw)) (dismissed/fix_started)


### soupsieve

**CVE-2026-49476 — Corrigée dans les sources**

- Versions : 1.9.6 → 1.9.6
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroporte les corrections des parseurs et de l’évaluation de sélecteurs CSS sur 1.9.6.
- Qualification et limites : W16 : régressions Unix et Windows ; alertes #79/#80/#101/#102.
- Références : 259ede9a, e6cd45fd, dde55f7a ; https://github.com/maxcarpone/PADIT/commit/259ede9a
- Dependabot : #79 ([GHSA](https://github.com/advisories/GHSA-2wc2-fm75-p42x)) (dismissed/fix_started)

**CVE-2026-49477 — Corrigée dans les sources**

- Versions : 1.9.6 → 1.9.6
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroporte les corrections des parseurs et de l’évaluation de sélecteurs CSS sur 1.9.6.
- Qualification et limites : W16 : régressions Unix et Windows ; alertes #79/#80/#101/#102.
- Références : 259ede9a, e6cd45fd, dde55f7a ; https://github.com/maxcarpone/PADIT/commit/259ede9a
- Dependabot : #80 ([GHSA](https://github.com/advisories/GHSA-836r-79rf-4m37)) (dismissed/fix_started)

**CVE-2026-85999 — Corrigée dans les sources**

- Versions : 1.9.6 → 1.9.6
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroporte les corrections des parseurs et de l’évaluation de sélecteurs CSS sur 1.9.6.
- Qualification et limites : W16 : régressions Unix et Windows ; alertes #79/#80/#101/#102.
- Références : 259ede9a, e6cd45fd, dde55f7a ; https://github.com/maxcarpone/PADIT/commit/259ede9a
- Dependabot : #101 ([GHSA](https://github.com/advisories/GHSA-j934-xhv5-fg8f)) (dismissed/fix_started)

**CVE-2026-86000 — Corrigée dans les sources**

- Versions : 1.9.6 → 1.9.6
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroporte les corrections des parseurs et de l’évaluation de sélecteurs CSS sur 1.9.6.
- Qualification et limites : W16 : régressions Unix et Windows ; alertes #79/#80/#101/#102.
- Références : 259ede9a, e6cd45fd, dde55f7a ; https://github.com/maxcarpone/PADIT/commit/259ede9a
- Dependabot : #102 ([GHSA](https://github.com/advisories/GHSA-gjv8-xp57-g29c)) (dismissed/fix_started)

**CVE-2026-126190 — Corrigée dans les sources**

- Versions : 1.9.6 → 1.9.6
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Ajoute quatre rétroportages du parseur/évaluateur de sélecteurs CSS. Les identifiants abrégés du patch agrégé sont développés.
- Qualification et limites : W109-83 : 7/7 nouvelles régressions sur chaque plateforme, plus 6/6 héritées ; lot #192 à #196 clos.
- Références : 66541274 ; https://github.com/maxcarpone/PADIT/commit/66541274
- Dependabot : #193 ([GHSA](https://github.com/advisories/GHSA-mmhr-3c5m-f64f)) (dismissed/fix_started)

**CVE-2026-126191 — Corrigée dans les sources**

- Versions : 1.9.6 → 1.9.6
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Ajoute quatre rétroportages du parseur/évaluateur de sélecteurs CSS. Les identifiants abrégés du patch agrégé sont développés.
- Qualification et limites : W109-83 : 7/7 nouvelles régressions sur chaque plateforme, plus 6/6 héritées ; lot #192 à #196 clos.
- Références : 66541274 ; https://github.com/maxcarpone/PADIT/commit/66541274
- Dependabot : #195 ([GHSA](https://github.com/advisories/GHSA-6655-6qjp-jx7x)) (dismissed/fix_started)

**CVE-2026-126192 — Corrigée dans les sources**

- Versions : 1.9.6 → 1.9.6
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Ajoute quatre rétroportages du parseur/évaluateur de sélecteurs CSS. Les identifiants abrégés du patch agrégé sont développés.
- Qualification et limites : W109-83 : 7/7 nouvelles régressions sur chaque plateforme, plus 6/6 héritées ; lot #192 à #196 clos.
- Références : 66541274 ; https://github.com/maxcarpone/PADIT/commit/66541274
- Dependabot : #192 ([GHSA](https://github.com/advisories/GHSA-4j63-6c4x-wfg4)) (dismissed/fix_started)

**CVE-2026-126193 — Corrigée dans les sources**

- Versions : 1.9.6 → 1.9.6
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Ajoute quatre rétroportages du parseur/évaluateur de sélecteurs CSS. Les identifiants abrégés du patch agrégé sont développés.
- Qualification et limites : W109-83 : 7/7 nouvelles régressions sur chaque plateforme, plus 6/6 héritées ; lot #192 à #196 clos.
- Références : 66541274 ; https://github.com/maxcarpone/PADIT/commit/66541274
- Dependabot : #194 ([GHSA](https://github.com/advisories/GHSA-7g44-g9rc-x53w)) (dismissed/fix_started)


### ujson

**CVE-2021-45958 — Corrigée dans les sources**

- Versions : 1.35 (Windows) / 2.0.3 (serveur) → 2.0.3
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroporte le contrôle des limites de tampon de l’encodeur, issue amont #334.
- Qualification et limites : Historique §51.3 et construction Windows sécurisée ; sources et patches suivis.
- Références : a6560468, 96b8b8e4, 87ec3690 ; https://github.com/maxcarpone/PADIT/commit/a6560468
- Dependabot : #2 ([GHSA](https://github.com/advisories/GHSA-fh56-85cw-5pq6)) (dismissed/fix_started), #10 ([GHSA](https://github.com/advisories/GHSA-fh56-85cw-5pq6)) (dismissed/fix_started), #117 ([GHSA](https://github.com/advisories/GHSA-fh56-85cw-5pq6)) (dismissed/fix_started)

**CVE-2022-31116 — Corrigée dans les sources**

- Versions : 1.35 (Windows) / 2.0.3 (serveur) → 2.0.3
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroporte le contrôle des limites du décodeur.
- Qualification et limites : Historique §51.3 et construction Windows sécurisée ; sources et patches suivis.
- Références : a6560468, 96b8b8e4, 87ec3690 ; https://github.com/maxcarpone/PADIT/commit/a6560468
- Dependabot : #5 ([GHSA](https://github.com/advisories/GHSA-wpqr-jcpx-745r)) (dismissed/fix_started), #12 ([GHSA](https://github.com/advisories/GHSA-wpqr-jcpx-745r)) (dismissed/fix_started), #120 ([GHSA](https://github.com/advisories/GHSA-wpqr-jcpx-745r)) (dismissed/tolerable_risk)

**CVE-2022-31117 — Couverture partielle documentée**

- Versions : 1.35 → 2.0.3
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Corrige la double libération du tampon de décodage. L’ancienne note #119 sur Requests concerne une association distincte.
- Qualification et limites : Correctif Windows et Unix intégré ; injection déterministe d’échec realloc non exercée sur Windows. Serveur Bookworm : intégration de ce rétroportage ujson non démontrée.
- Références : 2e95d16e, 87ec3690 ; https://github.com/advisories/GHSA-fm67-cv37-96ff
- Dependabot : #4 ([GHSA](https://github.com/advisories/GHSA-fm67-cv37-96ff)) (dismissed/fix_started), #11 ([GHSA](https://github.com/advisories/GHSA-fm67-cv37-96ff)) (dismissed/fix_started), #119 ([GHSA](https://github.com/advisories/GHSA-fm67-cv37-96ff)) (dismissed/not_used)

**CVE-2026-44660 — Corrigée dans les sources**

- Versions : 1.35 → 2.0.3
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Corrige la libération lors d’une erreur de sérialisation.
- Qualification et limites : Correctifs source et régressions des constructeurs d’agents. Niveau serveur séparé.
- Références : 1be6bcd3, 8c56afce, 87ec3690 ; https://github.com/maxcarpone/PADIT/commit/1be6bcd3
- Dependabot : #8 ([GHSA](https://github.com/advisories/GHSA-c38f-wx89-p2xg)) (dismissed/fix_started), #13 ([GHSA](https://github.com/advisories/GHSA-c38f-wx89-p2xg)) (dismissed/fix_started), #162 ([GHSA](https://github.com/advisories/GHSA-c38f-wx89-p2xg)) (dismissed/not_used)

**CVE-2026-54911 — Corrigée dans les sources**

- Versions : 1.35 → 2.0.3
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Valide plus strictement l’UTF-8 du décodeur.
- Qualification et limites : Correctifs source et régressions des constructeurs d’agents. Niveau serveur séparé.
- Références : 1be6bcd3, 8c56afce, 87ec3690 ; https://github.com/maxcarpone/PADIT/commit/1be6bcd3
- Dependabot : #9 ([GHSA](https://github.com/advisories/GHSA-3j69-69wj-xqx2)) (dismissed/fix_started), #14 ([GHSA](https://github.com/advisories/GHSA-3j69-69wj-xqx2)) (dismissed/fix_started), #164 ([GHSA](https://github.com/advisories/GHSA-3j69-69wj-xqx2)) (dismissed/not_used)


### urllib3

**CVE-2025-50181 — Corrigée dans les sources**

- Versions : 1.26.7 → 1.26.20
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Respecte la politique de retry fixée sur PoolManager.
- Qualification et limites : W25 : 5/5 et 4/4 PASS Unix et Windows ; #55/#73 closes.
- Références : 059f0103 ; https://github.com/maxcarpone/PADIT/commit/059f0103
- Dependabot : #55 ([GHSA](https://github.com/advisories/GHSA-pq67-6m6q-mj2v)) (dismissed/fix_started), #146 ([GHSA](https://github.com/advisories/GHSA-pq67-6m6q-mj2v)) (dismissed/not_used)

**CVE-2025-66418 — Corrigée dans les sources**

- Versions : 1.26.7 → 1.26.20
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Borne la chaîne d’encodages de contenu.
- Qualification et limites : Historique §51.3 et intégration Windows basée sur 1.26.20. Contrôles de compatibilité des rétroportages.
- Références : 0b013a14, c801fa45, 1b0173b2, 28dd1124 ; https://github.com/maxcarpone/PADIT/commit/0b013a14
- Dependabot : #59 ([GHSA](https://github.com/advisories/GHSA-gm62-xv2j-4w53)) (dismissed/fix_started), #150 ([GHSA](https://github.com/advisories/GHSA-gm62-xv2j-4w53)) (dismissed/tolerable_risk)

**CVE-2025-66471 — Corrigée dans les sources**

- Versions : 1.26.7 → 1.26.20
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Borne la décompression de réponse pour éviter l’épuisement mémoire.
- Qualification et limites : Historique §51.3 et intégration Windows basée sur 1.26.20. Contrôles de compatibilité des rétroportages.
- Références : 0b013a14, c801fa45, 1b0173b2, 28dd1124 ; https://github.com/maxcarpone/PADIT/commit/0b013a14
- Dependabot : #60 ([GHSA](https://github.com/advisories/GHSA-2xpw-w6gg-jr37)) (dismissed/fix_started), #151 ([GHSA](https://github.com/advisories/GHSA-2xpw-w6gg-jr37)) (dismissed/tolerable_risk)

**CVE-2026-21441 — Corrigée dans les sources**

- Versions : 1.26.7 → 1.26.20
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Évite de décompresser au drainage d’une réponse quand le contenu n’a pas déjà été décodé.
- Qualification et limites : Jeux de régression de compatibilité, redirection et réponses abandonnées présents ; intégration aux constructeurs.
- Références : 9105a327, 064e55a9 ; https://github.com/maxcarpone/PADIT/commit/9105a327
- Dependabot : #61 ([GHSA](https://github.com/advisories/GHSA-38jv-5279-wg99)) (dismissed/fix_started), #152 ([GHSA](https://github.com/advisories/GHSA-38jv-5279-wg99)) (dismissed/not_used)

**CVE-2026-44431 — Corrigée dans les sources**

- Versions : 1.26.7 → 1.26.20
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Retire les en-têtes sensibles lors d’une redirection inter-origine.
- Qualification et limites : W25 : 5/5 et 4/4 PASS Unix et Windows ; #55/#73 closes.
- Références : 059f0103 ; https://github.com/maxcarpone/PADIT/commit/059f0103
- Dependabot : #73 ([GHSA](https://github.com/advisories/GHSA-qccp-gfcp-xxvc)) (dismissed/fix_started), #161 ([GHSA](https://github.com/advisories/GHSA-qccp-gfcp-xxvc)) (dismissed/not_used)

**CVE-2026-97687 — Corrigée dans les sources**

- Versions : 1.26.7 → 1.26.20
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroporte la protection du proxy TLS sur le chemin concerné.
- Qualification et limites : W08 : quatre cas TLS proxy simulés PASS ; ne vaut pas qualification de tous les proxies.
- Références : 8df613ea, 99dd3a25 ; https://github.com/maxcarpone/PADIT/commit/8df613ea
- Dependabot : #105 ([GHSA](https://github.com/advisories/GHSA-8988-9cw3-xx77)) (dismissed/fix_started), #168 ([GHSA](https://github.com/advisories/GHSA-8988-9cw3-xx77)) (dismissed/not_used)

**CVE-2026-97689 — Corrigée dans les sources**

- Versions : 1.26.7 → 1.26.20
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Borne la longueur des lignes de taille de bloc et des trailers en transfert HTTP chunked.
- Qualification et limites : Historique §51.3 et intégration Windows basée sur 1.26.20. Contrôles de compatibilité des rétroportages.
- Références : 0b013a14, c801fa45, 1b0173b2, 28dd1124 ; https://github.com/maxcarpone/PADIT/commit/0b013a14
- Dependabot : #106 ([GHSA](https://github.com/advisories/GHSA-vxq7-64xx-v4gw)) (dismissed/fix_started), #169 ([GHSA](https://github.com/advisories/GHSA-vxq7-64xx-v4gw)) (dismissed/tolerable_risk)


### waitress

**CVE-2022-24761 — Corrigée dans les sources**

- Versions : 1.4.3 → 1.4.4
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Durcit l’analyse de requêtes HTTP.
- Qualification et limites : W20 : validations Unix/Windows, alertes #19/#50 closes.
- Références : 5dbe16cc, 8859562c ; https://github.com/maxcarpone/PADIT/commit/5dbe16cc
- Dependabot : #19 ([GHSA](https://github.com/advisories/GHSA-4f7p-27jc-3c36)) (dismissed/fix_started)

**CVE-2024-49769 — Corrigée dans les sources**

- Versions : 1.4.3 → 1.4.4
- Périmètre : Agent Windows x86 ; Agent Unix pilote
- Remédiation : Corrige la gestion des erreurs et de la fermeture des sockets.
- Qualification et limites : W20 : validations Unix/Windows, alertes #19/#50 closes.
- Références : 5dbe16cc, 8859562c ; https://github.com/maxcarpone/PADIT/commit/5dbe16cc
- Dependabot : #50 ([GHSA](https://github.com/advisories/GHSA-3f84-rpwh-47g6)) (dismissed/fix_started)


### werkzeug

**CVE-2023-23934 — Corrigée dans les sources**

- Versions : 0.16 → 1.0.1
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Normalise la gestion des cookies hostiles dans le parseur d’en-têtes.
- Qualification et limites : Historique §51.4 et W12 : regressions Bookworm et Windows, alertes #26/#25/#45 closes.
- Références : 6594d01b, d685542d, 6c9ecf63, 3c46f49a ; https://github.com/maxcarpone/PADIT/commit/6594d01b
- Dependabot : #26 ([GHSA](https://github.com/advisories/GHSA-px8h-6qxv-m22q)) (dismissed/fix_started), #126 ([GHSA](https://github.com/advisories/GHSA-px8h-6qxv-m22q)) (dismissed/fix_started)

**CVE-2023-25577 — Corrigée dans les sources**

- Versions : 0.16 → 1.0.1
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Borne le traitement des formulaires multipart.
- Qualification et limites : Historique §51.4 et W12 : regressions Bookworm et Windows, alertes #26/#25/#45 closes.
- Références : 6594d01b, d685542d, 6c9ecf63, 3c46f49a ; https://github.com/maxcarpone/PADIT/commit/6594d01b
- Dependabot : #25 ([GHSA](https://github.com/advisories/GHSA-xg9f-g7g7-2323)) (dismissed/fix_started), #125 ([GHSA](https://github.com/advisories/GHSA-xg9f-g7g7-2323)) (dismissed/fix_started)

**CVE-2024-34069 — Corrigée dans les sources**

- Versions : 0.16 → 1.0.1
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Resserre les contrôles d’hôte du débogueur.
- Qualification et limites : Historique §51.4 et W12 : regressions Bookworm et Windows, alertes #26/#25/#45 closes.
- Références : 6594d01b, d685542d, 6c9ecf63, 3c46f49a ; https://github.com/maxcarpone/PADIT/commit/6594d01b
- Dependabot : #45 ([GHSA](https://github.com/advisories/GHSA-2g68-c3qc-8985)) (dismissed/fix_started), #139 ([GHSA](https://github.com/advisories/GHSA-2g68-c3qc-8985)) (dismissed/fix_started)

**CVE-2024-49766 — Corrigée dans les sources**

- Versions : 0.16 → 1.0.1
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroportage consolidé safe_join, notamment chemins absolus, périphériques Windows, variantes de noms et flux NTFS.
- Qualification et limites : Historique §51.4 ; W12 : 15 rejets, trois cas normaux. #49/#58/#62/#64 documentées. Code partagé ; exposition spécifique aux chemins concernés.
- Références : 2c8a42b7, 3c46f49a ; https://github.com/advisories/GHSA-g6x2-hccm-hh4m (pour CVE-2026-102598)
- Dependabot : #49 ([GHSA](https://github.com/advisories/GHSA-f9vj-2wh5-fj8j)) (dismissed/fix_started), #142 ([GHSA](https://github.com/advisories/GHSA-f9vj-2wh5-fj8j)) (dismissed/fix_started)

**CVE-2025-66221 — Corrigée dans les sources**

- Versions : 0.16 → 1.0.1
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroportage consolidé safe_join, notamment chemins absolus, périphériques Windows, variantes de noms et flux NTFS.
- Qualification et limites : Historique §51.4 ; W12 : 15 rejets, trois cas normaux. #49/#58/#62/#64 documentées. Code partagé ; exposition spécifique aux chemins concernés.
- Références : 2c8a42b7, 3c46f49a ; https://github.com/advisories/GHSA-g6x2-hccm-hh4m (pour CVE-2026-102598)
- Dependabot : #58 ([GHSA](https://github.com/advisories/GHSA-hgf8-39gv-g3f2)) (dismissed/fix_started), #149 ([GHSA](https://github.com/advisories/GHSA-hgf8-39gv-g3f2)) (dismissed/fix_started)

**CVE-2026-21860 — Corrigée dans les sources**

- Versions : 0.16 → 1.0.1
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroportage consolidé safe_join, notamment chemins absolus, périphériques Windows, variantes de noms et flux NTFS.
- Qualification et limites : Historique §51.4 ; W12 : 15 rejets, trois cas normaux. #49/#58/#62/#64 documentées. Code partagé ; exposition spécifique aux chemins concernés.
- Références : 2c8a42b7, 3c46f49a ; https://github.com/advisories/GHSA-g6x2-hccm-hh4m (pour CVE-2026-102598)
- Dependabot : #62 ([GHSA](https://github.com/advisories/GHSA-87hc-h4r5-73f7)) (dismissed/fix_started), #153 ([GHSA](https://github.com/advisories/GHSA-87hc-h4r5-73f7)) (dismissed/fix_started)

**CVE-2026-27199 — Corrigée dans les sources**

- Versions : 0.16 → 1.0.1
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroportage consolidé safe_join, notamment chemins absolus, périphériques Windows, variantes de noms et flux NTFS.
- Qualification et limites : Historique §51.4 ; W12 : 15 rejets, trois cas normaux. #49/#58/#62/#64 documentées. Code partagé ; exposition spécifique aux chemins concernés.
- Références : 2c8a42b7, 3c46f49a ; https://github.com/advisories/GHSA-g6x2-hccm-hh4m (pour CVE-2026-102598)
- Dependabot : #64 ([GHSA](https://github.com/advisories/GHSA-29vq-49wr-vm6x)) (dismissed/fix_started), #155 ([GHSA](https://github.com/advisories/GHSA-29vq-49wr-vm6x)) (dismissed/fix_started)

**CVE-2026-102598 — Corrigée dans les sources**

- Versions : 0.16 → 1.0.1
- Périmètre : Serveur Debian 12 ; Agent Windows x86 ; Agent Unix pilote
- Remédiation : Rétroportage consolidé safe_join, notamment chemins absolus, périphériques Windows, variantes de noms et flux NTFS.
- Qualification et limites : Historique §51.4 ; W12 : 15 rejets, trois cas normaux. #49/#58/#62/#64 documentées. Code partagé ; exposition spécifique aux chemins concernés.
- Références : 2c8a42b7, 3c46f49a ; https://github.com/advisories/GHSA-g6x2-hccm-hh4m (pour CVE-2026-102598)
- Dependabot : #170 ([GHSA](https://github.com/advisories/GHSA-g6x2-hccm-hh4m)) (dismissed/fix_started), #171 ([GHSA](https://github.com/advisories/GHSA-g6x2-hccm-hh4m)) (dismissed/fix_started)


## 5. CVE supplémentaires et avis sans CVE issus de Dependabot

Les lignes suivantes complètent l’inventaire technique sans assimiler automatiquement un statut GitHub à une correction du code. Pour les avis GitPython, le retrait du runtime est documenté globalement ; l’applicabilité individuelle à l’outillage demeure non évaluée ici. Pour les autres alertes `fixed` sans commentaire, le statut est confirmé par l’export mais le mécanisme précis et le test individuel ne sont pas attestés par cette seule source.


### CVE-2020-25659 — cryptography

- Avis : https://github.com/advisories/GHSA-hggm-jpg3-v476
- Sévérité de l’avis : high
- Alertes : #16 ([GHSA](https://github.com/advisories/GHSA-hggm-jpg3-v476)) (fixed), #111 ([GHSA](https://github.com/advisories/GHSA-hggm-jpg3-v476)) (fixed)

- Statut GitHub confirmé ; preuve individuelle de remédiation non fournie dans cet export.


### CVE-2023-0286 — cryptography

- Avis : https://github.com/advisories/GHSA-x4qr-2fvf-3mr5
- Sévérité de l’avis : high
- Alertes : #24 ([GHSA](https://github.com/advisories/GHSA-x4qr-2fvf-3mr5)) (dismissed/fix_started), #124 ([GHSA](https://github.com/advisories/GHSA-x4qr-2fvf-3mr5)) (dismissed/not_used)

- Justificatif historique GitHub (anglais, alerte #124) : Server runtime no longer uses cryptography bundled-OpenSSL wheels. Commit 9fba2a048e58c08368ca4a4f100595eafe075416 builds cryptography 3.3.2 from source and links it to Debian system OpenSSL 3.0.22.

- Justificatif historique GitHub (anglais, alerte #24) : CVE-2023-0286 affects outdated OpenSSL bundled in upstream cryptography wheels. PADIT builds patched cryptography 3.3.2 against OpenSSL 3.5.9. Native OpenSSL linkage verified on installed Windows agent 1.8.3.7694 and Unix H73. Git 337863c6.


### CVE-2024-0727 — cryptography

- Avis : https://github.com/advisories/GHSA-9v9h-cgj8-h64p
- Sévérité de l’avis : medium
- Alertes : #40 ([GHSA](https://github.com/advisories/GHSA-9v9h-cgj8-h64p)) (dismissed/fix_started), #136 ([GHSA](https://github.com/advisories/GHSA-9v9h-cgj8-h64p)) (dismissed/not_used)

- Justificatif historique GitHub (anglais, alerte #136) : CVE-2024-0727 affects PKCS#12 parsing. No server-side SSLPKCS12/load_key_and_certificates call site was found; the only SSLPKCS12 instantiation is in wapt-get/uwaptcrypto.pas on the Windows console/client side.

- Justificatif historique GitHub (anglais, alerte #40) : CVE-2024-0727 affects PKCS12 parsing in older OpenSSL releases bundled with upstream cryptography wheels. PADIT builds patched cryptography 3.3.2 against OpenSSL 3.5.9. Windows H71 and Unix H73 native linkage validated. Evidence: H71-T, H73-F/G/T.


### GHSA-537c-gmf6-5ccf — cryptography

- Avis : https://github.com/advisories/GHSA-537c-gmf6-5ccf
- Sévérité de l’avis : high
- Alertes : #75 ([GHSA](https://github.com/advisories/GHSA-537c-gmf6-5ccf)) (dismissed/fix_started), #163 ([GHSA](https://github.com/advisories/GHSA-537c-gmf6-5ccf)) (dismissed/not_used)

- Justificatif historique GitHub (anglais, alerte #163) : Server runtime no longer uses cryptography bundled-OpenSSL wheels. Commit 9fba2a048e58c08368ca4a4f100595eafe075416 builds cryptography 3.3.2 from source and links it to Debian system OpenSSL 3.0.22.

- Justificatif historique GitHub (anglais, alerte #75) : GHSA-537c-gmf6-5ccf concerns OpenSSL bundled in upstream cryptography wheels. PADIT builds cryptography 3.3.2 from patched sources against OpenSSL 3.5.9 (fix included since 3.5.7). Windows H71 and Unix H73 validated. Git 337863c6.


### GHSA-5cpq-8wj7-hf2v — cryptography

- Avis : https://github.com/advisories/GHSA-5cpq-8wj7-hf2v
- Sévérité de l’avis : low
- Alertes : #29 ([GHSA](https://github.com/advisories/GHSA-5cpq-8wj7-hf2v)) (dismissed/fix_started), #129 ([GHSA](https://github.com/advisories/GHSA-5cpq-8wj7-hf2v)) (dismissed/not_used)

- Justificatif historique GitHub (anglais, alerte #129) : Server runtime no longer uses cryptography bundled-OpenSSL wheels. Commit 9fba2a048e58c08368ca4a4f100595eafe075416 builds cryptography 3.3.2 from source and links it to Debian system OpenSSL 3.0.22.

- Justificatif historique GitHub (anglais, alerte #29) : GHSA-5cpq-8wj7-hf2v concerns outdated OpenSSL bundled in upstream cryptography wheels. PADIT builds patched cryptography 3.3.2 against OpenSSL 3.5.9. Windows H71 and Unix H73 native linkage validated. Evidence: W32-H71-T/U, H73-F/G/T. Git 337863c6.


### GHSA-jm77-qphf-c4w8 — cryptography

- Avis : https://github.com/advisories/GHSA-jm77-qphf-c4w8
- Sévérité de l’avis : low
- Alertes : #30 ([GHSA](https://github.com/advisories/GHSA-jm77-qphf-c4w8)) (dismissed/fix_started), #130 ([GHSA](https://github.com/advisories/GHSA-jm77-qphf-c4w8)) (dismissed/not_used)

- Justificatif historique GitHub (anglais, alerte #130) : Server runtime no longer uses cryptography bundled-OpenSSL wheels. Commit 9fba2a048e58c08368ca4a4f100595eafe075416 builds cryptography 3.3.2 from source and links it to Debian system OpenSSL 3.0.22.

- Justificatif historique GitHub (anglais, alerte #30) : GHSA-jm77-qphf-c4w8 concerns vulnerable OpenSSL bundled in upstream cryptography wheels. PADIT builds patched cryptography 3.3.2 with OpenSSL 3.5.9. Native linkage validated on installed Windows agent 1.8.3.7694 and Unix H73. Evidence: H71-T/U, H73-F/G/T.


### GHSA-v8gr-m533-ghj9 — cryptography

- Avis : https://github.com/advisories/GHSA-v8gr-m533-ghj9
- Sévérité de l’avis : low
- Alertes : #34 ([GHSA](https://github.com/advisories/GHSA-v8gr-m533-ghj9)) (dismissed/fix_started), #131 ([GHSA](https://github.com/advisories/GHSA-v8gr-m533-ghj9)) (dismissed/not_used)

- Justificatif historique GitHub (anglais, alerte #131) : Server runtime no longer uses cryptography bundled-OpenSSL wheels. Commit 9fba2a048e58c08368ca4a4f100595eafe075416 builds cryptography 3.3.2 from source and links it to Debian system OpenSSL 3.0.22.

- Justificatif historique GitHub (anglais, alerte #34) : GHSA-v8gr-m533-ghj9 concerns vulnerable OpenSSL bundled in upstream cryptography wheels. PADIT builds patched cryptography 3.3.2 against OpenSSL 3.5.9. Native linkage validated on installed Windows agent 1.8.3.7694 and Unix H73. Evidence: H71-T/U, H73-F/G/T.


### CVE-2021-21419 — eventlet

- Avis : https://github.com/advisories/GHSA-9p9m-jm8w-94p2
- Sévérité de l’avis : medium
- Alertes : #18 ([GHSA](https://github.com/advisories/GHSA-9p9m-jm8w-94p2)) (fixed), #115 ([GHSA](https://github.com/advisories/GHSA-9p9m-jm8w-94p2)) (fixed)

- Statut GitHub confirmé ; preuve individuelle de remédiation non fournie dans cet export.


### CVE-2023-40267 — GitPython

- Avis : https://github.com/advisories/GHSA-pr76-5cm5-w9cj
- Sévérité de l’avis : critical
- Alertes : #31 ([GHSA](https://github.com/advisories/GHSA-pr76-5cm5-w9cj)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2023-40590 — gitpython

- Avis : https://github.com/advisories/GHSA-wfm5-v35h-vwf4
- Sévérité de l’avis : high
- Alertes : #33 ([GHSA](https://github.com/advisories/GHSA-wfm5-v35h-vwf4)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2023-41040 — GitPython

- Avis : https://github.com/advisories/GHSA-cwvm-v4w8-q58c
- Sévérité de l’avis : medium
- Alertes : #48 ([GHSA](https://github.com/advisories/GHSA-cwvm-v4w8-q58c)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2024-22190 — GitPython

- Avis : https://github.com/advisories/GHSA-2mqj-m65w-jghx
- Sévérité de l’avis : high
- Alertes : #37 ([GHSA](https://github.com/advisories/GHSA-2mqj-m65w-jghx)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-42284 — GitPython

- Avis : https://github.com/advisories/GHSA-x2qx-6953-8485
- Sévérité de l’avis : high
- Alertes : #69 ([GHSA](https://github.com/advisories/GHSA-x2qx-6953-8485)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-44243 — GitPython

- Avis : https://github.com/advisories/GHSA-7545-fcxq-7j24
- Sévérité de l’avis : high
- Alertes : #70 ([GHSA](https://github.com/advisories/GHSA-7545-fcxq-7j24)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-44244 — GitPython

- Avis : https://github.com/advisories/GHSA-v87r-6q3f-2j67
- Sévérité de l’avis : high
- Alertes : #71 ([GHSA](https://github.com/advisories/GHSA-v87r-6q3f-2j67)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-67322 — GitPython

- Avis : https://github.com/advisories/GHSA-rwj8-pgh3-r573
- Sévérité de l’avis : high
- Alertes : #104 ([GHSA](https://github.com/advisories/GHSA-rwj8-pgh3-r573)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-67323 — GitPython

- Avis : https://github.com/advisories/GHSA-956x-8gvw-wg5v
- Sévérité de l’avis : high
- Alertes : #82 ([GHSA](https://github.com/advisories/GHSA-956x-8gvw-wg5v)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-67325 — GitPython

- Avis : https://github.com/advisories/GHSA-2f96-g7mh-g2hx
- Sévérité de l’avis : high
- Alertes : #81 ([GHSA](https://github.com/advisories/GHSA-2f96-g7mh-g2hx)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-69097 — gitpython

- Avis : https://github.com/advisories/GHSA-3rp5-jjmw-4wv2
- Sévérité de l’avis : high
- Alertes : #83 ([GHSA](https://github.com/advisories/GHSA-3rp5-jjmw-4wv2)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-76217 — GitPython

- Avis : https://github.com/advisories/GHSA-hh9p-6wh2-4mfc
- Sévérité de l’avis : medium
- Alertes : #92 ([GHSA](https://github.com/advisories/GHSA-hh9p-6wh2-4mfc)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-76218 — GitPython

- Avis : https://github.com/advisories/GHSA-9rj7-rf2p-w77r
- Sévérité de l’avis : high
- Alertes : #91 ([GHSA](https://github.com/advisories/GHSA-9rj7-rf2p-w77r)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-76219 — GitPython

- Avis : https://github.com/advisories/GHSA-4gmw-gg2m-w46p
- Sévérité de l’avis : high
- Alertes : #90 ([GHSA](https://github.com/advisories/GHSA-4gmw-gg2m-w46p)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-76220 — GitPython

- Avis : https://github.com/advisories/GHSA-wvpp-8hx9-p66j
- Sévérité de l’avis : high
- Alertes : #95 ([GHSA](https://github.com/advisories/GHSA-wvpp-8hx9-p66j)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-76222 — GitPython

- Avis : https://github.com/advisories/GHSA-hmq2-w58f-27jc
- Sévérité de l’avis : high
- Alertes : #93 ([GHSA](https://github.com/advisories/GHSA-hmq2-w58f-27jc)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-78675 — GitPython

- Avis : https://github.com/advisories/GHSA-7833-fr7j-v32q
- Sévérité de l’avis : high
- Alertes : #96 ([GHSA](https://github.com/advisories/GHSA-7833-fr7j-v32q)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-78676 — GitPython

- Avis : https://github.com/advisories/GHSA-284h-m62q-gf8w
- Sévérité de l’avis : critical
- Alertes : #97 ([GHSA](https://github.com/advisories/GHSA-284h-m62q-gf8w)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-78677 — GitPython

- Avis : https://github.com/advisories/GHSA-8mcc-hrx5-hvxc
- Sévérité de l’avis : high
- Alertes : #99 ([GHSA](https://github.com/advisories/GHSA-8mcc-hrx5-hvxc)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-78678 — GitPython

- Avis : https://github.com/advisories/GHSA-5xxx-qhh7-9287
- Sévérité de l’avis : medium
- Alertes : #98 ([GHSA](https://github.com/advisories/GHSA-5xxx-qhh7-9287)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-78679 — GitPython

- Avis : https://github.com/advisories/GHSA-3wxw-xv34-2frg
- Sévérité de l’avis : medium
- Alertes : #100 ([GHSA](https://github.com/advisories/GHSA-3wxw-xv34-2frg)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-87817 — gitpython

- Avis : https://github.com/advisories/GHSA-239g-whfq-7xj9
- Sévérité de l’avis : high
- Alertes : #107 ([GHSA](https://github.com/advisories/GHSA-239g-whfq-7xj9)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2026-87819 — GitPython

- Avis : https://github.com/advisories/GHSA-g5vv-9gxw-82hx
- Sévérité de l’avis : high
- Alertes : #108 ([GHSA](https://github.com/advisories/GHSA-g5vv-9gxw-82hx)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### GHSA-3f7w-8rr8-f37f — GitPython

- Avis : https://github.com/advisories/GHSA-3f7w-8rr8-f37f
- Sévérité de l’avis : high
- Alertes : #87 ([GHSA](https://github.com/advisories/GHSA-3f7w-8rr8-f37f)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### GHSA-539m-9xh6-q6rr — GitPython

- Avis : https://github.com/advisories/GHSA-539m-9xh6-q6rr
- Sévérité de l’avis : medium
- Alertes : #88 ([GHSA](https://github.com/advisories/GHSA-539m-9xh6-q6rr)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### GHSA-59cr-6r3x-644w — GitPython

- Avis : https://github.com/advisories/GHSA-59cr-6r3x-644w
- Sévérité de l’avis : medium
- Alertes : #109 ([GHSA](https://github.com/advisories/GHSA-59cr-6r3x-644w)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### GHSA-6p8h-3wgx-97gf — GitPython

- Avis : https://github.com/advisories/GHSA-6p8h-3wgx-97gf
- Sévérité de l’avis : high
- Alertes : #85 ([GHSA](https://github.com/advisories/GHSA-6p8h-3wgx-97gf)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### GHSA-94p4-4cq8-9g67 — GitPython

- Avis : https://github.com/advisories/GHSA-94p4-4cq8-9g67
- Sévérité de l’avis : high
- Alertes : #103 ([GHSA](https://github.com/advisories/GHSA-94p4-4cq8-9g67)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### GHSA-fjr4-x663-mwxc — GitPython

- Avis : https://github.com/advisories/GHSA-fjr4-x663-mwxc
- Sévérité de l’avis : high
- Alertes : #84 ([GHSA](https://github.com/advisories/GHSA-fjr4-x663-mwxc)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### GHSA-jm78-9fvv-mhgr — GitPython

- Avis : https://github.com/advisories/GHSA-jm78-9fvv-mhgr
- Sévérité de l’avis : high
- Alertes : #94 ([GHSA](https://github.com/advisories/GHSA-jm78-9fvv-mhgr)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### GHSA-mv93-w799-cj2w — GitPython

- Avis : https://github.com/advisories/GHSA-mv93-w799-cj2w
- Sévérité de l’avis : high
- Alertes : #72 ([GHSA](https://github.com/advisories/GHSA-mv93-w799-cj2w)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### GHSA-p538-c434-8v24 — GitPython

- Avis : https://github.com/advisories/GHSA-p538-c434-8v24
- Sévérité de l’avis : medium
- Alertes : #89 ([GHSA](https://github.com/advisories/GHSA-p538-c434-8v24)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### GHSA-r9mr-m37c-5fr3 — GitPython

- Avis : https://github.com/advisories/GHSA-r9mr-m37c-5fr3
- Sévérité de l’avis : high
- Alertes : #86 ([GHSA](https://github.com/advisories/GHSA-r9mr-m37c-5fr3)) (fixed)

- Remédiation documentée au niveau du composant : retrait du runtime agent ; outillage non corrigé par ce retrait.


### CVE-2020-28493 — jinja2

- Avis : https://github.com/advisories/GHSA-g3rq-g295-4j3m
- Sévérité de l’avis : medium
- Alertes : #17 ([GHSA](https://github.com/advisories/GHSA-g3rq-g295-4j3m)) (fixed), #113 ([GHSA](https://github.com/advisories/GHSA-g3rq-g295-4j3m)) (fixed)

- Statut GitHub confirmé ; preuve individuelle de remédiation non fournie dans cet export.


### GHSA-r8wq-qrxc-hmcm — python-ldap

- Avis : https://github.com/advisories/GHSA-r8wq-qrxc-hmcm
- Sévérité de l’avis : medium
- Alertes : #1 ([GHSA](https://github.com/advisories/GHSA-r8wq-qrxc-hmcm)) (dismissed/fix_started)

- Justificatif historique GitHub (anglais, alerte #1) : PADIT Unix R5: python-ldap 3.3.1: CVE-2021-46823, CVE-2025-61911, CVE-2025-61912. Security regressions PASS; autonomous build PASS. Commit 7b652210. Windows scope separate.


### CVE-2023-43804 — urllib3

- Avis : https://github.com/advisories/GHSA-v845-jxx5-vc9f
- Sévérité de l’avis : high
- Alertes : #35 ([GHSA](https://github.com/advisories/GHSA-v845-jxx5-vc9f)) (fixed), #132 ([GHSA](https://github.com/advisories/GHSA-v845-jxx5-vc9f)) (fixed)

- Statut GitHub confirmé ; preuve individuelle de remédiation non fournie dans cet export.


### CVE-2023-45803 — urllib3

- Avis : https://github.com/advisories/GHSA-g4mx-q9vg-27p4
- Sévérité de l’avis : medium
- Alertes : #36 ([GHSA](https://github.com/advisories/GHSA-g4mx-q9vg-27p4)) (fixed), #133 ([GHSA](https://github.com/advisories/GHSA-g4mx-q9vg-27p4)) (fixed)

- Statut GitHub confirmé ; preuve individuelle de remédiation non fournie dans cet export.


### CVE-2024-37891 — urllib3

- Avis : https://github.com/advisories/GHSA-34jh-p97f-mpxf
- Sévérité de l’avis : medium
- Alertes : #47 ([GHSA](https://github.com/advisories/GHSA-34jh-p97f-mpxf)) (fixed), #141 ([GHSA](https://github.com/advisories/GHSA-34jh-p97f-mpxf)) (fixed)

- Statut GitHub confirmé ; preuve individuelle de remédiation non fournie dans cet export.


## 6. Traçabilité complète des alertes GitHub

Le tableau conserve les 195 alertes, y compris les occurrences multiples d’un même avis. Les commentaires originaux sont conservés en anglais pour ne pas altérer les preuves historiques. Les versions indiquées correspondent à celles enregistrées dans les alertes, pas nécessairement aux versions finales de RC1. Les identifiants de machines ont été retirés.

| Alerte | CVE / GHSA | Composant | Manifeste | Version signalée | Sévérité | Statut / motif | Commentaire historique |
|---|---|---|---|---|---|---|---|
| #1 ([GHSA](https://github.com/advisories/GHSA-r8wq-qrxc-hmcm)) | GHSA-r8wq-qrxc-hmcm | python-ldap | requirements-agent-unix.txt | = 3.3.1 | medium | dismissed/fix_started | PADIT Unix R5: python-ldap 3.3.1: CVE-2021-46823, CVE-2025-61911, CVE-2025-61912. Security regressions PASS; autonomous build PASS. Commit 7b652210. Windows scope separate. |
| #2 ([GHSA](https://github.com/advisories/GHSA-fh56-85cw-5pq6)) | CVE-2021-45958 | ujson | requirements-agent-unix.txt | = 2.0.3 | medium | dismissed/fix_started | PADIT Unix R5: ujson 2.0.3: five validated security backports. Security regressions PASS; autonomous build PASS. Commit 7b652210. Windows scope separate. |
| #3 ([GHSA](https://github.com/advisories/GHSA-qfr5-wjpw-q4c4)) | CVE-2021-46823 | python-ldap | requirements-agent-unix.txt | = 3.3.1 | medium | dismissed/fix_started | PADIT Unix R5: python-ldap 3.3.1: CVE-2021-46823, CVE-2025-61911, CVE-2025-61912. Security regressions PASS; autonomous build PASS. Commit 7b652210. Windows scope separate. |
| #4 ([GHSA](https://github.com/advisories/GHSA-fm67-cv37-96ff)) | CVE-2022-31117 | ujson | requirements-agent-unix.txt | = 2.0.3 | medium | dismissed/fix_started | PADIT Unix R5: ujson 2.0.3: five validated security backports. Security regressions PASS; autonomous build PASS. Commit 7b652210. Windows scope separate. |
| #5 ([GHSA](https://github.com/advisories/GHSA-wpqr-jcpx-745r)) | CVE-2022-31116 | ujson | requirements-agent-unix.txt | = 2.0.3 | high | dismissed/fix_started | PADIT Unix R5: ujson 2.0.3: five validated security backports. Security regressions PASS; autonomous build PASS. Commit 7b652210. Windows scope separate. |
| #6 ([GHSA](https://github.com/advisories/GHSA-r7r6-cc7p-4v5m)) | CVE-2025-61911 | python-ldap | requirements-agent-unix.txt | = 3.3.1 | medium | dismissed/fix_started | PADIT Unix R5: python-ldap 3.3.1: CVE-2021-46823, CVE-2025-61911, CVE-2025-61912. Security regressions PASS; autonomous build PASS. Commit 7b652210. Windows scope separate. |
| #7 ([GHSA](https://github.com/advisories/GHSA-p34h-wq7j-h5v6)) | CVE-2025-61912 | python-ldap | requirements-agent-unix.txt | = 3.3.1 | medium | dismissed/fix_started | PADIT Unix R5: python-ldap 3.3.1: CVE-2021-46823, CVE-2025-61911, CVE-2025-61912. Security regressions PASS; autonomous build PASS. Commit 7b652210. Windows scope separate. |
| #8 ([GHSA](https://github.com/advisories/GHSA-c38f-wx89-p2xg)) | CVE-2026-44660 | ujson | requirements-agent-unix.txt | = 2.0.3 | high | dismissed/fix_started | PADIT Unix R5: ujson 2.0.3: five validated security backports. Security regressions PASS; autonomous build PASS. Commit 7b652210. Windows scope separate. |
| #9 ([GHSA](https://github.com/advisories/GHSA-3j69-69wj-xqx2)) | CVE-2026-54911 | ujson | requirements-agent-unix.txt | = 2.0.3 | medium | dismissed/fix_started | PADIT Unix R5: ujson 2.0.3: five validated security backports. Security regressions PASS; autonomous build PASS. Commit 7b652210. Windows scope separate. |
| #10 ([GHSA](https://github.com/advisories/GHSA-fh56-85cw-5pq6)) | CVE-2021-45958 | ujson | requirements-agent-windows.txt | = 2.0.3 | medium | dismissed/fix_started | CVE-2021-45958: fix backported to PADIT ujson 2.0.3 Windows/VC9, release/1.8.3 commit 87ec36900. Patched build, regression tests and autonomous runtime validated. |
| #11 ([GHSA](https://github.com/advisories/GHSA-fm67-cv37-96ff)) | CVE-2022-31117 | ujson | requirements-agent-windows.txt | = 2.0.3 | medium | dismissed/fix_started | CVE-2022-31117: fix backported to PADIT ujson 2.0.3 Windows/VC9, release/1.8.3 commit 87ec36900. Patched build, regression tests and autonomous runtime validated. realloc failure injection not tested. |
| #12 ([GHSA](https://github.com/advisories/GHSA-wpqr-jcpx-745r)) | CVE-2022-31116 | ujson | requirements-agent-windows.txt | = 2.0.3 | high | dismissed/fix_started | CVE-2022-31116: fix backported to PADIT ujson 2.0.3 Windows/VC9, release/1.8.3 commit 87ec36900. Patched build, regression tests and autonomous runtime validated. |
| #13 ([GHSA](https://github.com/advisories/GHSA-c38f-wx89-p2xg)) | CVE-2026-44660 | ujson | requirements-agent-windows.txt | = 2.0.3 | high | dismissed/fix_started | CVE-2026-44660: fix backported to PADIT ujson 2.0.3 Windows/VC9, release/1.8.3 commit 87ec36900. Patched build, regression tests and autonomous runtime validated. |
| #14 ([GHSA](https://github.com/advisories/GHSA-3j69-69wj-xqx2)) | CVE-2026-54911 | ujson | requirements-agent-windows.txt | = 2.0.3 | medium | dismissed/fix_started | CVE-2026-54911: fix backported to PADIT ujson 2.0.3 Windows/VC9, release/1.8.3 commit 87ec36900. Patched build, regression tests and autonomous runtime validated. |
| #15 ([GHSA](https://github.com/advisories/GHSA-qfc5-mcwq-26q8)) | CVE-2019-18874 | psutil | requirements-agent.txt | = 3.4.2 | high | fixed | — |
| #16 ([GHSA](https://github.com/advisories/GHSA-hggm-jpg3-v476)) | CVE-2020-25659 | cryptography | requirements-agent.txt | = 2.5.0 | high | fixed | — |
| #17 ([GHSA](https://github.com/advisories/GHSA-g3rq-g295-4j3m)) | CVE-2020-28493 | jinja2 | requirements-agent.txt | = 2.10.1 | medium | fixed | — |
| #18 ([GHSA](https://github.com/advisories/GHSA-9p9m-jm8w-94p2)) | CVE-2021-21419 | eventlet | requirements-agent.txt | = 0.25.1 | medium | fixed | — |
| #19 ([GHSA](https://github.com/advisories/GHSA-4f7p-27jc-3c36)) | CVE-2022-24761 | waitress | requirements-agent.txt | = 1.4.4 | high | dismissed/fix_started | PADIT W20: CVE-2022-24761 backported to waitress 1.4.4 for Python 2.7.18. Validated on Windows x86/VC9 and Debian 12 Unix: 34/34 security regressions PASS per platform; clean autonomous builds PASS. Commits 5dbe16cc, 8859562c; checkpoint 412c31e4. |
| #20 ([GHSA](https://github.com/advisories/GHSA-43fp-rhv2-5gv8)) | CVE-2022-23491 | certifi | requirements-agent.txt | = 2021.10.8 | medium | dismissed/fix_started | Backported certifi 2026.7.22 CA bundle to Python 2.7. TrustCor, E-Tugra and GLOBALTRUST roots removed (SHA256 verified). Windows W11 build PASS; Unix isolated tests PASS. Commits 90a81bd0, 2e8671bdc. |
| #21 ([GHSA](https://github.com/advisories/GHSA-hcpj-qp55-gfph)) | CVE-2022-24439 | GitPython | requirements-agent.txt | = 2.1.14 | critical | fixed | — |
| #22 ([GHSA](https://github.com/advisories/GHSA-v3c5-jqr6-7qm8)) | CVE-2022-40899 | future | requirements-agent.txt | = 0.17.1 | high | fixed | — |
| #23 ([GHSA](https://github.com/advisories/GHSA-w7pp-m8wf-vj6r)) | CVE-2023-23931 | cryptography | requirements-agent.txt | = 3.3.2 | medium | dismissed/fix_started | CVE-2023-23931 backported to cryptography 3.3.2. Patch: utils/patch-cryptography-3.3.2/CVE-2023-23931.patch. Immutable buffer rejected, writable buffer accepted. Regression PASS on installed Windows agent 1.8.3.7694 and Unix H73. |
| #24 ([GHSA](https://github.com/advisories/GHSA-x4qr-2fvf-3mr5)) | CVE-2023-0286 | cryptography | requirements-agent.txt | = 3.3.2 | high | dismissed/fix_started | CVE-2023-0286 affects outdated OpenSSL bundled in upstream cryptography wheels. PADIT builds patched cryptography 3.3.2 against OpenSSL 3.5.9. Native OpenSSL linkage verified on installed Windows agent 1.8.3.7694 and Unix H73. Git 337863c6. |
| #25 ([GHSA](https://github.com/advisories/GHSA-xg9f-g7g7-2323)) | CVE-2023-25577 | Werkzeug | requirements-agent.txt | = 1.0.1 | high | dismissed/fix_started | PADIT 1.8.3: Werkzeug 1.0.1 security backport for CVE-2023-25577. Unix R5 patches verified; Windows x86 autonomous W12 build and 5 regression suites PASS. Commit 3c46f49a. |
| #26 ([GHSA](https://github.com/advisories/GHSA-px8h-6qxv-m22q)) | CVE-2023-23934 | Werkzeug | requirements-agent.txt | = 1.0.1 | low | dismissed/fix_started | PADIT 1.8.3: Werkzeug 1.0.1 security backport for CVE-2023-23934. Unix R5 patches verified; Windows x86 autonomous W12 build and 5 regression suites PASS. Commit 3c46f49a. |
| #27 ([GHSA](https://github.com/advisories/GHSA-m2qf-hxjv-5gpq)) | CVE-2023-30861 | flask | requirements-agent.txt | = 1.1.4 | high | dismissed/fix_started | PADIT 1.8.3: Flask 1.1.4 security backport for CVE-2023-30861. Unix R5 patch verified; Windows x86 autonomous W13 build, regression tests and module provenance PASS. Commit d9530910d. |
| #28 ([GHSA](https://github.com/advisories/GHSA-j8r2-6x86-q33q)) | CVE-2023-32681 | requests | requirements-agent.txt | = 2.27.1 | medium | dismissed/fix_started | Backported CVE-2023-32681 to requests 2.27.1 for Python 2.7 compatibility. Unix R5 patch presence confirmed; Windows x86 autonomous W10 build PASS, four security regression tests PASS, SHA256-controlled patches. Commit 0fc9e382c. |
| #29 ([GHSA](https://github.com/advisories/GHSA-5cpq-8wj7-hf2v)) | GHSA-5cpq-8wj7-hf2v | cryptography | requirements-agent.txt | = 3.3.2 | low | dismissed/fix_started | GHSA-5cpq-8wj7-hf2v concerns outdated OpenSSL bundled in upstream cryptography wheels. PADIT builds patched cryptography 3.3.2 against OpenSSL 3.5.9. Windows H71 and Unix H73 native linkage validated. Evidence: W32-H71-T/U, H73-F/G/T. Git 337863c6. |
| #30 ([GHSA](https://github.com/advisories/GHSA-jm77-qphf-c4w8)) | GHSA-jm77-qphf-c4w8 | cryptography | requirements-agent.txt | = 3.3.2 | low | dismissed/fix_started | GHSA-jm77-qphf-c4w8 concerns vulnerable OpenSSL bundled in upstream cryptography wheels. PADIT builds patched cryptography 3.3.2 with OpenSSL 3.5.9. Native linkage validated on installed Windows agent 1.8.3.7694 and Unix H73. Evidence: H71-T/U, H73-F/G/T. |
| #31 ([GHSA](https://github.com/advisories/GHSA-pr76-5cm5-w9cj)) | CVE-2023-40267 | GitPython | requirements-agent.txt | = 2.1.14 | critical | fixed | — |
| #32 ([GHSA](https://github.com/advisories/GHSA-xqr8-7jwr-rhp7)) | CVE-2023-37920 | certifi | requirements-agent.txt | = 2021.10.8 | high | dismissed/fix_started | Backported certifi 2026.7.22 CA bundle to Python 2.7. TrustCor, E-Tugra and GLOBALTRUST roots removed (SHA256 verified). Windows W11 build PASS; Unix isolated tests PASS. Commits 90a81bd0, 2e8671bdc. |
| #33 ([GHSA](https://github.com/advisories/GHSA-wfm5-v35h-vwf4)) | CVE-2023-40590 | gitpython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #34 ([GHSA](https://github.com/advisories/GHSA-v8gr-m533-ghj9)) | GHSA-v8gr-m533-ghj9 | cryptography | requirements-agent.txt | = 3.3.2 | low | dismissed/fix_started | GHSA-v8gr-m533-ghj9 concerns vulnerable OpenSSL bundled in upstream cryptography wheels. PADIT builds patched cryptography 3.3.2 against OpenSSL 3.5.9. Native linkage validated on installed Windows agent 1.8.3.7694 and Unix H73. Evidence: H71-T/U, H73-F/G/T. |
| #35 ([GHSA](https://github.com/advisories/GHSA-v845-jxx5-vc9f)) | CVE-2023-43804 | urllib3 | requirements-agent.txt | = 1.26.7 | high | fixed | — |
| #36 ([GHSA](https://github.com/advisories/GHSA-g4mx-q9vg-27p4)) | CVE-2023-45803 | urllib3 | requirements-agent.txt | = 1.26.7 | medium | fixed | — |
| #37 ([GHSA](https://github.com/advisories/GHSA-2mqj-m65w-jghx)) | CVE-2024-22190 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #38 ([GHSA](https://github.com/advisories/GHSA-h5c8-rqwp-cp95)) | CVE-2024-22195 | jinja2 | requirements-agent.txt | = 2.11.3 | medium | dismissed/fix_started | PADIT 1.8.3: Jinja2 2.11.3 security backport for CVE-2024-22195. Unix R5 patch verified; Windows x86 autonomous W14 build, regression tests and module provenance PASS. Commit 9fe4b1e8e. |
| #39 ([GHSA](https://github.com/advisories/GHSA-3ww4-gg4f-jr7f)) | CVE-2023-50782 | cryptography | requirements-agent.txt | = 3.3.2 | high | dismissed/fix_started | CVE-2023-50782 mitigated using OpenSSL 3.5.9 with cryptography 3.3.2 patched for OpenSSL 3 compatibility. RSA PKCS1v1.5 valid/invalid ciphertext regression PASS on installed Windows agent 1.8.3.7694 and Unix H73. Evidence: H71-U, H73-G. |
| #40 ([GHSA](https://github.com/advisories/GHSA-9v9h-cgj8-h64p)) | CVE-2024-0727 | cryptography | requirements-agent.txt | = 3.3.2 | medium | dismissed/fix_started | CVE-2024-0727 affects PKCS12 parsing in older OpenSSL releases bundled with upstream cryptography wheels. PADIT builds patched cryptography 3.3.2 against OpenSSL 3.5.9. Windows H71 and Unix H73 native linkage validated. Evidence: H71-T, H73-F/G/T. |
| #41 ([GHSA](https://github.com/advisories/GHSA-h5cg-53g7-gqjw)) | CVE-2024-27758 | rpyc | requirements-agent.txt | = 4.1.5 | high | dismissed/fix_started | PADIT W22: CVE-2024-27758 backported to RPyC 4.1.5 for Python 2.7. Commits 626326bb, c3b2bd83, 8e15f5e3. Unix Bookworm and Windows x86 autonomous runtimes PASS; security tests 2/2 PASS on both, pip check PASS. Historical runtimes preserved. |
| #42 ([GHSA](https://github.com/advisories/GHSA-jjg7-2v4v-x38h)) | CVE-2024-3651 | idna | requirements-agent.txt | = 2.10 | medium | dismissed/fix_started | PADIT Python 2.7: CVE backports on idna 2.10 validated Unix/Windows x86 (5/5 tests each). Windows full build interrupted; functional acceptance PASS. Applies only to patched PADIT runtimes. Evidence: WAPT_CHECKPOINT.md W15; commits 9fe6a544, 93ed38fa. |
| #43 ([GHSA](https://github.com/advisories/GHSA-3rq5-2g8h-59hc)) | CVE-2023-29483 | eventlet | requirements-agent.txt | = 0.33.3 | medium | dismissed/fix_started | CVE-2023-29483 backported for Eventlet 0.33.3 and dnspython 1.16.0. Unix regression PASS (7b652210); Windows x86 runtime build and DNS/UDP tests 3/3 PASS (4bb0b8993). |
| #44 ([GHSA](https://github.com/advisories/GHSA-h75v-3vvj-5mfj)) | CVE-2024-34064 | Jinja2 | requirements-agent.txt | = 2.11.3 | medium | dismissed/fix_started | PADIT 1.8.3: Jinja2 2.11.3 security backport for CVE-2024-34064. Unix R5 patch verified; Windows x86 autonomous W14 build, regression tests and module provenance PASS. Commit 9fe4b1e8e. |
| #45 ([GHSA](https://github.com/advisories/GHSA-2g68-c3qc-8985)) | CVE-2024-34069 | Werkzeug | requirements-agent.txt | = 1.0.1 | high | dismissed/fix_started | PADIT 1.8.3: Werkzeug 1.0.1 security backport for CVE-2024-34069. Unix R5 patches verified; Windows x86 autonomous W12 build and 5 regression suites PASS. Commit 3c46f49a. |
| #46 ([GHSA](https://github.com/advisories/GHSA-9wx4-h78v-vm56)) | CVE-2024-35195 | requests | requirements-agent.txt | = 2.27.1 | medium | dismissed/fix_started | Backported CVE-2024-35195 to requests 2.27.1 for Python 2.7 compatibility. Unix R5 patch presence confirmed; Windows x86 autonomous W10 build PASS, four security regression tests PASS, SHA256-controlled patches. Commit 0fc9e382c. |
| #47 ([GHSA](https://github.com/advisories/GHSA-34jh-p97f-mpxf)) | CVE-2024-37891 | urllib3 | requirements-agent.txt | = 1.26.7 | medium | fixed | — |
| #48 ([GHSA](https://github.com/advisories/GHSA-cwvm-v4w8-q58c)) | CVE-2023-41040 | GitPython | requirements-agent.txt | = 2.1.14 | medium | fixed | — |
| #49 ([GHSA](https://github.com/advisories/GHSA-f9vj-2wh5-fj8j)) | CVE-2024-49766 | Werkzeug | requirements-agent.txt | = 1.0.1 | medium | dismissed/fix_started | PADIT 1.8.3: Werkzeug 1.0.1 security backport for CVE-2024-49766. Unix R5 patches verified; Windows x86 autonomous W12 build and 5 regression suites PASS. Commit 3c46f49a. |
| #50 ([GHSA](https://github.com/advisories/GHSA-3f84-rpwh-47g6)) | CVE-2024-49769 | waitress | requirements-agent.txt | = 1.4.4 | high | dismissed/fix_started | PADIT W20: CVE-2024-49769 backported to waitress 1.4.4 for Python 2.7.18. Validated on Windows x86/VC9 and Debian 12 Unix: 34/34 security regressions PASS per platform; clean autonomous builds PASS. Commits 5dbe16cc, 8859562c; checkpoint 412c31e4. |
| #51 ([GHSA](https://github.com/advisories/GHSA-q2x7-8rv6-6q7h)) | CVE-2024-56326 | jinja2 | requirements-agent.txt | = 2.11.3 | medium | dismissed/fix_started | PADIT 1.8.3: Jinja2 2.11.3 security backport for CVE-2024-56326. Unix R5 patch verified; Windows x86 autonomous W14 build, regression tests and module provenance PASS. Commit 9fe4b1e8e. |
| #52 ([GHSA](https://github.com/advisories/GHSA-248v-346w-9cwc)) | CVE-2024-39689 | certifi | requirements-agent.txt | = 2021.10.8 | low | dismissed/fix_started | Backported certifi 2026.7.22 CA bundle to Python 2.7. TrustCor, E-Tugra and GLOBALTRUST roots removed (SHA256 verified). Windows W11 build PASS; Unix isolated tests PASS. Commits 90a81bd0, 2e8671bdc. |
| #53 ([GHSA](https://github.com/advisories/GHSA-cpwx-vrp4-4pq7)) | CVE-2025-27516 | Jinja2 | requirements-agent.txt | = 2.11.3 | medium | dismissed/fix_started | PADIT 1.8.3: Jinja2 2.11.3 security backport for CVE-2025-27516. Unix R5 patch verified; Windows x86 autonomous W14 build, regression tests and module provenance PASS. Commit 9fe4b1e8e. |
| #54 ([GHSA](https://github.com/advisories/GHSA-9hjg-9r4m-mvj7)) | CVE-2024-47081 | requests | requirements-agent.txt | = 2.27.1 | medium | dismissed/fix_started | Backported CVE-2024-47081 to requests 2.27.1 for Python 2.7 compatibility. Unix R5 patch presence confirmed; Windows x86 autonomous W10 build PASS, four security regression tests PASS, SHA256-controlled patches. Commit 0fc9e382c. |
| #55 ([GHSA](https://github.com/advisories/GHSA-pq67-6m6q-mj2v)) | CVE-2025-50181 | urllib3 | requirements-agent.txt | = 1.26.20 | medium | dismissed/fix_started | PADIT W25: CVE-2025-50181 security backport integrated into urllib3 1.26.20 for Unix Bookworm and Windows x86/VC9 agents. Regression tests PASS on both platforms; pip check PASS. Commit 059f0103. |
| #56 ([GHSA](https://github.com/advisories/GHSA-hw6f-rjfj-j7j7)) | CVE-2025-58068 | eventlet | requirements-agent.txt | = 0.33.3 | medium | dismissed/fix_started | PADIT W26: CVE-2025-58068 HTTP trailer handling backport integrated into Eventlet 0.33.3 for Unix Bookworm and Windows x86/VC9 agents. Security regression 2/2 PASS and pip check PASS on both platforms. Windows integration commit 5fba724d. |
| #57 ([GHSA](https://github.com/advisories/GHSA-g8c6-8fjj-2r4m)) | CVE-2025-61765 | python-socketio | requirements-agent.txt | = 4.4.0 | medium | dismissed/not_used | PADIT W27: CVE-2025-61765 requires an inter-server message queue. PADIT uses local Socket.IO BaseManager with Eventlet; no Redis/Kombu/Kafka manager configured. Not applicable to this deployment. Reassess if message queues are introduced. |
| #58 ([GHSA](https://github.com/advisories/GHSA-hgf8-39gv-g3f2)) | CVE-2025-66221 | werkzeug | requirements-agent.txt | = 1.0.1 | medium | dismissed/fix_started | PADIT 1.8.3: Werkzeug 1.0.1 security backport for CVE-2025-66221. Unix R5 patches verified; Windows x86 autonomous W12 build and 5 regression suites PASS. Commit 3c46f49a. |
| #59 ([GHSA](https://github.com/advisories/GHSA-gm62-xv2j-4w53)) | CVE-2025-66418 | urllib3 | requirements-agent.txt | = 1.26.20 | high | dismissed/fix_started | Backported CVE-2025-66418 to urllib3 1.26.20. Autonomous Unix R5 validated (7b652210); Windows W08 build and security regression tests PASS (4bb0b899). |
| #60 ([GHSA](https://github.com/advisories/GHSA-2xpw-w6gg-jr37)) | CVE-2025-66471 | urllib3 | requirements-agent.txt | = 1.26.20 | high | dismissed/fix_started | Backported CVE-2025-66471 to urllib3 1.26.20. Autonomous Unix R5 validated (7b652210); Windows W08 build and security regression tests PASS (4bb0b899). |
| #61 ([GHSA](https://github.com/advisories/GHSA-38jv-5279-wg99)) | CVE-2026-21441 | urllib3 | requirements-agent.txt | = 1.26.20 | high | dismissed/fix_started | Backported CVE-2026-21441 to urllib3 1.26.20. Autonomous Unix R5 validated (7b652210); Windows W08 build and security regression tests PASS (4bb0b899). |
| #62 ([GHSA](https://github.com/advisories/GHSA-87hc-h4r5-73f7)) | CVE-2026-21860 | Werkzeug | requirements-agent.txt | = 1.0.1 | medium | dismissed/fix_started | PADIT 1.8.3: Werkzeug 1.0.1 security backport for CVE-2026-21860. Unix R5 patches verified; Windows x86 autonomous W12 build and 5 regression suites PASS. Commit 3c46f49a. |
| #63 ([GHSA](https://github.com/advisories/GHSA-r6ph-v2qm-q3c2)) | CVE-2026-26007 | cryptography | requirements-agent.txt | = 3.3.2 | high | dismissed/fix_started | CVE-2026-26007 backported to cryptography 3.3.2. Patch: CVE-2026-26007-sect-guard.patch. SECT public key and ECDH operations blocked; P-256 ECDH preserved. Regression PASS on installed Windows agent 1.8.3.7694 and Unix H73. Evidence: H71-U, H73-G. |
| #64 ([GHSA](https://github.com/advisories/GHSA-29vq-49wr-vm6x)) | CVE-2026-27199 | werkzeug | requirements-agent.txt | = 1.0.1 | medium | dismissed/fix_started | PADIT 1.8.3: Werkzeug 1.0.1 security backport for CVE-2026-27199. Unix R5 patches verified; Windows x86 autonomous W12 build and 5 regression suites PASS. Commit 3c46f49a. |
| #65 ([GHSA](https://github.com/advisories/GHSA-68rp-wp8r-4726)) | CVE-2026-27205 | flask | requirements-agent.txt | = 1.1.4 | low | dismissed/fix_started | PADIT 1.8.3: Flask 1.1.4 security backport for CVE-2026-27205. Unix R5 patch verified; Windows x86 autonomous W13 build, regression tests and module provenance PASS. Commit d9530910d. |
| #66 ([GHSA](https://github.com/advisories/GHSA-vp96-hxj8-p424)) | CVE-2026-27448 | pyopenssl | requirements-agent.txt | = 19.0.0 | low | dismissed/fix_started | CVE-2026-27448 backported to pyOpenSSL 19.0.0. Unix Bookworm and Windows x86/VC9 validated. Windows W28-v2 TLS regression PASS: normal SNI accepted, callback exception rejected. Builder commits 6875d54f and ed8e35a6. |
| #67 ([GHSA](https://github.com/advisories/GHSA-gc5v-m9x4-r6x2)) | CVE-2026-25645 | requests | requirements-agent.txt | = 2.27.1 | medium | dismissed/fix_started | Backported CVE-2026-25645 to requests 2.27.1 for Python 2.7 compatibility. Unix R5 patch presence confirmed; Windows x86 autonomous W10 build PASS, four security regression tests PASS, SHA256-controlled patches. Commit 0fc9e382c. |
| #68 ([GHSA](https://github.com/advisories/GHSA-m959-cc7f-wv43)) | CVE-2026-34073 | cryptography | requirements-agent.txt | = 3.3.2 | low | dismissed/not_used | CVE-2026-34073 affects modern cryptography X509 peer-name verification. PADIT cryptography 3.3.2 uses a legacy X509 API; PolicyBuilder, ServerVerifier, ClientVerifier and Store are absent on Windows and Unix H73. Source audit H74-T2 PASS. |
| #69 ([GHSA](https://github.com/advisories/GHSA-x2qx-6953-8485)) | CVE-2026-42284 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #70 ([GHSA](https://github.com/advisories/GHSA-7545-fcxq-7j24)) | CVE-2026-44243 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #71 ([GHSA](https://github.com/advisories/GHSA-v87r-6q3f-2j67)) | CVE-2026-44244 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #72 ([GHSA](https://github.com/advisories/GHSA-mv93-w799-cj2w)) | GHSA-mv93-w799-cj2w | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #73 ([GHSA](https://github.com/advisories/GHSA-qccp-gfcp-xxvc)) | CVE-2026-44431 | urllib3 | requirements-agent.txt | = 1.26.20 | high | dismissed/fix_started | PADIT W25: CVE-2026-44431 security backport integrated into urllib3 1.26.20 for Unix Bookworm and Windows x86/VC9 agents. Regression tests PASS on both platforms; pip check PASS. Commit 059f0103. |
| #74 ([GHSA](https://github.com/advisories/GHSA-65pc-fj4g-8rjx)) | CVE-2026-45409 | idna | requirements-agent.txt | = 2.10 | medium | dismissed/fix_started | PADIT Python 2.7: CVE backports on idna 2.10 validated Unix/Windows x86 (5/5 tests each). Windows full build interrupted; functional acceptance PASS. Applies only to patched PADIT runtimes. Evidence: WAPT_CHECKPOINT.md W15; commits 9fe6a544, 93ed38fa. |
| #75 ([GHSA](https://github.com/advisories/GHSA-537c-gmf6-5ccf)) | GHSA-537c-gmf6-5ccf | cryptography | requirements-agent.txt | = 3.3.2 | high | dismissed/fix_started | GHSA-537c-gmf6-5ccf concerns OpenSSL bundled in upstream cryptography wheels. PADIT builds cryptography 3.3.2 from patched sources against OpenSSL 3.5.9 (fix included since 3.5.7). Windows H71 and Unix H73 validated. Git 337863c6. |
| #76 ([GHSA](https://github.com/advisories/GHSA-m9gh-vj53-gvh9)) | CVE-2026-48809 | python-engineio | requirements-agent.txt | = 3.11.2 | high | dismissed/not_used | PADIT W24: CVE-2026-48809 affects ASGI polling and aiohttp WebSocket paths. PADIT Flask-SocketIO runtime uses eventlet (dynamically verified on Bookworm). Vulnerable async drivers are not used by PADIT. No patch applied; deployment-specific non-applicability. |
| #77 ([GHSA](https://github.com/advisories/GHSA-cgwc-pv48-fhj5)) | CVE-2026-48802 | python-engineio | requirements-agent.txt | = 3.11.2 | high | dismissed/not_used | PADIT W24: CVE-2026-48802 heartbeat issue does not match Engine.IO 3.11.2. Historical implementation uses client PING/server PONG with no background task creation per packet. Verified in Bookworm runtime. No patch applied; affected heartbeat mechanism absent. |
| #78 ([GHSA](https://github.com/advisories/GHSA-5w7q-77mv-v69f)) | CVE-2026-48804 | python-socketio | requirements-agent.txt | = 4.4.0 | high | dismissed/fix_started | PADIT W23: CVE-2026-48804 backported to python-socketio 4.4.0 for Python 2.7. Reused validated Bookworm server patch 38e4ffc8; Windows integration 5ce7c0eb. Unix and Windows x86 security tests 2/2 PASS; pip check PASS; autonomous runtimes validated. |
| #79 ([GHSA](https://github.com/advisories/GHSA-2wc2-fm75-p42x)) | CVE-2026-49476 | soupsieve | requirements-agent.txt | = 1.9.6 | high | dismissed/fix_started | PADIT W16: soupsieve 1.9.6 security backports for Python 2.7. Unix/Windows autonomous builds PASS; 6/6 security tests PASS. Evidence: WAPT_CHECKPOINT.md W16, commit 70ca5b78. Only PADIT patched runtimes are covered; upstream 1.9.6 remains vulnerable. |
| #80 ([GHSA](https://github.com/advisories/GHSA-836r-79rf-4m37)) | CVE-2026-49477 | soupsieve | requirements-agent.txt | = 1.9.6 | high | dismissed/fix_started | PADIT W16: soupsieve 1.9.6 security backports for Python 2.7. Unix/Windows autonomous builds PASS; 6/6 security tests PASS. Evidence: WAPT_CHECKPOINT.md W16, commit 70ca5b78. Only PADIT patched runtimes are covered; upstream 1.9.6 remains vulnerable. |
| #81 ([GHSA](https://github.com/advisories/GHSA-2f96-g7mh-g2hx)) | CVE-2026-67325 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #82 ([GHSA](https://github.com/advisories/GHSA-956x-8gvw-wg5v)) | CVE-2026-67323 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #83 ([GHSA](https://github.com/advisories/GHSA-3rp5-jjmw-4wv2)) | CVE-2026-69097 | gitpython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #84 ([GHSA](https://github.com/advisories/GHSA-fjr4-x663-mwxc)) | GHSA-fjr4-x663-mwxc | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #85 ([GHSA](https://github.com/advisories/GHSA-6p8h-3wgx-97gf)) | GHSA-6p8h-3wgx-97gf | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #86 ([GHSA](https://github.com/advisories/GHSA-r9mr-m37c-5fr3)) | GHSA-r9mr-m37c-5fr3 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #87 ([GHSA](https://github.com/advisories/GHSA-3f7w-8rr8-f37f)) | GHSA-3f7w-8rr8-f37f | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #88 ([GHSA](https://github.com/advisories/GHSA-539m-9xh6-q6rr)) | GHSA-539m-9xh6-q6rr | GitPython | requirements-agent.txt | = 2.1.14 | medium | fixed | — |
| #89 ([GHSA](https://github.com/advisories/GHSA-p538-c434-8v24)) | GHSA-p538-c434-8v24 | GitPython | requirements-agent.txt | = 2.1.14 | medium | fixed | — |
| #90 ([GHSA](https://github.com/advisories/GHSA-4gmw-gg2m-w46p)) | CVE-2026-76219 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #91 ([GHSA](https://github.com/advisories/GHSA-9rj7-rf2p-w77r)) | CVE-2026-76218 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #92 ([GHSA](https://github.com/advisories/GHSA-hh9p-6wh2-4mfc)) | CVE-2026-76217 | GitPython | requirements-agent.txt | = 2.1.14 | medium | fixed | — |
| #93 ([GHSA](https://github.com/advisories/GHSA-hmq2-w58f-27jc)) | CVE-2026-76222 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #94 ([GHSA](https://github.com/advisories/GHSA-jm78-9fvv-mhgr)) | GHSA-jm78-9fvv-mhgr | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #95 ([GHSA](https://github.com/advisories/GHSA-wvpp-8hx9-p66j)) | CVE-2026-76220 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #96 ([GHSA](https://github.com/advisories/GHSA-7833-fr7j-v32q)) | CVE-2026-78675 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #97 ([GHSA](https://github.com/advisories/GHSA-284h-m62q-gf8w)) | CVE-2026-78676 | GitPython | requirements-agent.txt | = 2.1.14 | critical | fixed | — |
| #98 ([GHSA](https://github.com/advisories/GHSA-5xxx-qhh7-9287)) | CVE-2026-78678 | GitPython | requirements-agent.txt | = 2.1.14 | medium | fixed | — |
| #99 ([GHSA](https://github.com/advisories/GHSA-8mcc-hrx5-hvxc)) | CVE-2026-78677 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #100 ([GHSA](https://github.com/advisories/GHSA-3wxw-xv34-2frg)) | CVE-2026-78679 | GitPython | requirements-agent.txt | = 2.1.14 | medium | fixed | — |
| #101 ([GHSA](https://github.com/advisories/GHSA-j934-xhv5-fg8f)) | CVE-2026-85999 | soupsieve | requirements-agent.txt | = 1.9.6 | medium | dismissed/fix_started | PADIT W16: soupsieve 1.9.6 security backports for Python 2.7. Unix/Windows autonomous builds PASS; 6/6 security tests PASS. Evidence: WAPT_CHECKPOINT.md W16, commit 70ca5b78. Only PADIT patched runtimes are covered; upstream 1.9.6 remains vulnerable. |
| #102 ([GHSA](https://github.com/advisories/GHSA-gjv8-xp57-g29c)) | CVE-2026-86000 | soupsieve | requirements-agent.txt | = 1.9.6 | medium | dismissed/fix_started | PADIT W16: soupsieve 1.9.6 security backports for Python 2.7. Unix/Windows autonomous builds PASS; 6/6 security tests PASS. Evidence: WAPT_CHECKPOINT.md W16, commit 70ca5b78. Only PADIT patched runtimes are covered; upstream 1.9.6 remains vulnerable. |
| #103 ([GHSA](https://github.com/advisories/GHSA-94p4-4cq8-9g67)) | GHSA-94p4-4cq8-9g67 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #104 ([GHSA](https://github.com/advisories/GHSA-rwj8-pgh3-r573)) | CVE-2026-67322 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #105 ([GHSA](https://github.com/advisories/GHSA-8988-9cw3-xx77)) | CVE-2026-97687 | urllib3 | requirements-agent.txt | = 1.26.20 | high | dismissed/fix_started | Backported CVE-2026-97687 to urllib3 1.26.20. Autonomous Unix R5 validated (7b652210); Windows W08 build and security regression tests PASS (4bb0b899). |
| #106 ([GHSA](https://github.com/advisories/GHSA-vxq7-64xx-v4gw)) | CVE-2026-97689 | urllib3 | requirements-agent.txt | = 1.26.20 | high | dismissed/fix_started | Backported urllib3 CVE-2026-97689 in commit 0b013a14ad6417b8e9f47fce508009cd4cacf958 with a dedicated regression test in the Bookworm runtime builder. |
| #107 ([GHSA](https://github.com/advisories/GHSA-239g-whfq-7xj9)) | CVE-2026-87817 | gitpython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #108 ([GHSA](https://github.com/advisories/GHSA-g5vv-9gxw-82hx)) | CVE-2026-87819 | GitPython | requirements-agent.txt | = 2.1.14 | high | fixed | — |
| #109 ([GHSA](https://github.com/advisories/GHSA-59cr-6r3x-644w)) | GHSA-59cr-6r3x-644w | GitPython | requirements-agent.txt | = 2.1.14 | medium | fixed | — |
| #110 ([GHSA](https://github.com/advisories/GHSA-qfc5-mcwq-26q8)) | CVE-2019-18874 | psutil | requirements-server.txt | = 3.4.2 | high | fixed | — |
| #111 ([GHSA](https://github.com/advisories/GHSA-hggm-jpg3-v476)) | CVE-2020-25659 | cryptography | requirements-server.txt | = 2.5.0 | high | fixed | — |
| #112 ([GHSA](https://github.com/advisories/GHSA-pgww-xf46-h92r)) | CVE-2020-27783 | lxml | requirements-server.txt | = 4.1.1 | medium | fixed | — |
| #113 ([GHSA](https://github.com/advisories/GHSA-g3rq-g295-4j3m)) | CVE-2020-28493 | jinja2 | requirements-server.txt | = 2.10.1 | medium | fixed | — |
| #114 ([GHSA](https://github.com/advisories/GHSA-jq4v-f5q6-mjqq)) | CVE-2021-28957 | lxml | requirements-server.txt | = 4.1.1 | medium | fixed | — |
| #115 ([GHSA](https://github.com/advisories/GHSA-9p9m-jm8w-94p2)) | CVE-2021-21419 | eventlet | requirements-server.txt | = 0.25.1 | medium | fixed | — |
| #116 ([GHSA](https://github.com/advisories/GHSA-55x5-fj6c-h6m8)) | CVE-2021-43818 | lxml | requirements-server.txt | = 4.1.1 | medium | fixed | — |
| #117 ([GHSA](https://github.com/advisories/GHSA-fh56-85cw-5pq6)) | CVE-2021-45958 | ujson | requirements-server.txt | = 2.0.3 | medium | dismissed/fix_started | Fixed by backporting the upstream ujson issue #334 buffer overflow fix. Rebuilt and pushed in commit 96b8b8e4a919219c642dd4534db3b3df9b55e471. |
| #118 ([GHSA](https://github.com/advisories/GHSA-xp26-p53h-6h2p)) | CVE-2018-19787 | lxml | requirements-server.txt | = 4.1.1 | medium | fixed | — |
| #119 ([GHSA](https://github.com/advisories/GHSA-fm67-cv37-96ff)) | CVE-2022-31117 | ujson | requirements-server.txt | = 2.0.3 | medium | dismissed/not_used | CVE-2022-31117 cannot be triggered through the UltraJSON Python API according to the advisory. PADIT uses only ujson Python bindings and has no direct UltraJSON C decoder API usage. |
| #120 ([GHSA](https://github.com/advisories/GHSA-wpqr-jcpx-745r)) | CVE-2022-31116 | ujson | requirements-server.txt | = 2.0.3 | high | dismissed/tolerable_risk | CVE-2022-31116 backported to ujson 2.0.3 in a6560468 using upstream fix e0e5db9. Vulnerability reproduced before fix; patched surrogate decoding matches Python stdlib. Full Bookworm runtime build and regression tests PASS. |
| #121 ([GHSA](https://github.com/advisories/GHSA-wrxv-2j5q-m38w)) | CVE-2022-2309 | lxml | requirements-server.txt | = 4.1.1 | medium | fixed | — |
| #122 ([GHSA](https://github.com/advisories/GHSA-v3c5-jqr6-7qm8)) | CVE-2022-40899 | future | requirements-server.txt | = 0.16.0 | high | fixed | — |
| #123 ([GHSA](https://github.com/advisories/GHSA-w7pp-m8wf-vj6r)) | CVE-2023-23931 | cryptography | requirements-server.txt | = 3.3.2 | medium | dismissed/not_used | CVE-2023-23931 affects Cipher.update_into() with immutable output buffers. No use of update_into, CipherContext, encryptor, decryptor, or direct Cipher construction was found in the PADIT server Python code. |
| #124 ([GHSA](https://github.com/advisories/GHSA-x4qr-2fvf-3mr5)) | CVE-2023-0286 | cryptography | requirements-server.txt | = 3.3.2 | high | dismissed/not_used | Server runtime no longer uses cryptography bundled-OpenSSL wheels. Commit 9fba2a048e58c08368ca4a4f100595eafe075416 builds cryptography 3.3.2 from source and links it to Debian system OpenSSL 3.0.22. |
| #125 ([GHSA](https://github.com/advisories/GHSA-xg9f-g7g7-2323)) | CVE-2023-25577 | Werkzeug | requirements-server.txt | = 1.0.1 | high | dismissed/fix_started | Backported upstream CVE-2023-25577 multipart part limit to Werkzeug 1.0.1 for the Bookworm server runtime. 1000/1001 regression test added and full PADIT runtime build passed. Commit d685542d1cc6c9d6ae58a81a8b08fb7927358de9. |
| #126 ([GHSA](https://github.com/advisories/GHSA-px8h-6qxv-m22q)) | CVE-2023-23934 | Werkzeug | requirements-server.txt | = 1.0.1 | low | dismissed/fix_started | Backported upstream CVE-2023-23934 fix to Werkzeug 1.0.1 for the Bookworm server runtime. Regression test added and full PADIT runtime build passed. Commit 6594d01b6503194f772e17ebe8570572e8523f2e. |
| #127 ([GHSA](https://github.com/advisories/GHSA-m2qf-hxjv-5gpq)) | CVE-2023-30861 | flask | requirements-server.txt | = 1.1.4 | high | dismissed/fix_started | Backported and validated on Flask 1.1.4 for Python 2.7 in commit 834df22d786483a30013b0f39953280fe0ed06e9. Targeted regression tests and full Bookworm runtime build passed. |
| #128 ([GHSA](https://github.com/advisories/GHSA-j8r2-6x86-q33q)) | CVE-2023-32681 | requests | requirements-server.txt | = 2.27.1 | medium | dismissed/fix_started | Backported upstream CVE-2023-32681 proxy authorization fix to requests 2.27.1 for the Bookworm server runtime. Regression test added and full PADIT runtime build passed. Commit 19d1e444b9a7664b84516cce22b57f5b0d2e6645. |
| #129 ([GHSA](https://github.com/advisories/GHSA-5cpq-8wj7-hf2v)) | GHSA-5cpq-8wj7-hf2v | cryptography | requirements-server.txt | = 3.3.2 | low | dismissed/not_used | Server runtime no longer uses cryptography bundled-OpenSSL wheels. Commit 9fba2a048e58c08368ca4a4f100595eafe075416 builds cryptography 3.3.2 from source and links it to Debian system OpenSSL 3.0.22. |
| #130 ([GHSA](https://github.com/advisories/GHSA-jm77-qphf-c4w8)) | GHSA-jm77-qphf-c4w8 | cryptography | requirements-server.txt | = 3.3.2 | low | dismissed/not_used | Server runtime no longer uses cryptography bundled-OpenSSL wheels. Commit 9fba2a048e58c08368ca4a4f100595eafe075416 builds cryptography 3.3.2 from source and links it to Debian system OpenSSL 3.0.22. |
| #131 ([GHSA](https://github.com/advisories/GHSA-v8gr-m533-ghj9)) | GHSA-v8gr-m533-ghj9 | cryptography | requirements-server.txt | = 3.3.2 | low | dismissed/not_used | Server runtime no longer uses cryptography bundled-OpenSSL wheels. Commit 9fba2a048e58c08368ca4a4f100595eafe075416 builds cryptography 3.3.2 from source and links it to Debian system OpenSSL 3.0.22. |
| #132 ([GHSA](https://github.com/advisories/GHSA-v845-jxx5-vc9f)) | CVE-2023-43804 | urllib3 | requirements-server.txt | = 1.26.7 | high | fixed | — |
| #133 ([GHSA](https://github.com/advisories/GHSA-g4mx-q9vg-27p4)) | CVE-2023-45803 | urllib3 | requirements-server.txt | = 1.26.7 | medium | fixed | — |
| #134 ([GHSA](https://github.com/advisories/GHSA-h5c8-rqwp-cp95)) | CVE-2024-22195 | jinja2 | requirements-server.txt | = 2.11.3 | medium | dismissed/fix_started | Fixed in e0221eb6: Jinja2 2.11.3 backports xmlattr key validation for CVE-2024-22195 and CVE-2024-34064. Full Python 2.7 Bookworm runtime rebuild and regression tests pass. |
| #135 ([GHSA](https://github.com/advisories/GHSA-3ww4-gg4f-jr7f)) | CVE-2023-50782 | cryptography | requirements-server.txt | = 3.3.2 | high | dismissed/not_used | CVE-2023-50782 affects RSA PKCS#1 v1.5 decryption. PADIT server code uses PKCS1v15 only for RSA sign/verify; RSA decryption in waptcrypto.py uses OAEP. No server-side PKCS1v15 decryption path was found. |
| #136 ([GHSA](https://github.com/advisories/GHSA-9v9h-cgj8-h64p)) | CVE-2024-0727 | cryptography | requirements-server.txt | = 3.3.2 | medium | dismissed/not_used | CVE-2024-0727 affects PKCS#12 parsing. No server-side SSLPKCS12/load_key_and_certificates call site was found; the only SSLPKCS12 instantiation is in wapt-get/uwaptcrypto.pas on the Windows console/client side. |
| #137 ([GHSA](https://github.com/advisories/GHSA-3rq5-2g8h-59hc)) | CVE-2023-29483 | eventlet | requirements-server.txt | = 0.33.3 | medium | dismissed/fix_started | Backported CVE-2023-29483 for the Python 2 server runtime in commit d0f4780bd6b96de0c6a6e34bf2f510f012bdeab9. Eventlet 0.33.3 and dnspython 1.16.0 were patched with regression tests covering standalone dnspython, Eventlet greendns, and direct UDP compatibility. |
| #138 ([GHSA](https://github.com/advisories/GHSA-h75v-3vvj-5mfj)) | CVE-2024-34064 | Jinja2 | requirements-server.txt | = 2.11.3 | medium | dismissed/fix_started | Fixed in e0221eb6: Jinja2 2.11.3 backports xmlattr key validation for CVE-2024-22195 and CVE-2024-34064. Full Python 2.7 Bookworm runtime rebuild and regression tests pass. |
| #139 ([GHSA](https://github.com/advisories/GHSA-2g68-c3qc-8985)) | CVE-2024-34069 | Werkzeug | requirements-server.txt | = 1.0.1 | high | dismissed/fix_started | Backported upstream CVE-2024-34069 debugger host trust fix to Werkzeug 1.0.1 for the Bookworm server runtime. Regression test added and full PADIT runtime build passed. Commit 6c9ecf63a5c4e456642dd70aa0ed4d387158084e. |
| #140 ([GHSA](https://github.com/advisories/GHSA-9wx4-h78v-vm56)) | CVE-2024-35195 | requests | requirements-server.txt | = 2.27.1 | medium | dismissed/fix_started | Backported Requests CVE-2024-35195 TLS pool isolation fix to requests 2.27.1 for Python 2.7. Bookworm runtime rebuild and dedicated regression test passed. Commit 75fe5fb03a2f024d030da980cb4482361a6f697a. |
| #141 ([GHSA](https://github.com/advisories/GHSA-34jh-p97f-mpxf)) | CVE-2024-37891 | urllib3 | requirements-server.txt | = 1.26.7 | medium | fixed | — |
| #142 ([GHSA](https://github.com/advisories/GHSA-f9vj-2wh5-fj8j)) | CVE-2024-49766 | Werkzeug | requirements-server.txt | = 1.0.1 | medium | dismissed/fix_started | Backported the upstream Werkzeug safe_join security fixes to Werkzeug 1.0.1 for the Bookworm server runtime. Consolidated regression tests pass and the full PADIT runtime build succeeds. Commit 2c8a42b7ea51fab87fde2af052f6956545906676. |
| #143 ([GHSA](https://github.com/advisories/GHSA-q2x7-8rv6-6q7h)) | CVE-2024-56326 | jinja2 | requirements-server.txt | = 2.11.3 | medium | dismissed/fix_started | Fixed in 571a91e5: Jinja2 2.11.3 backports sandbox protections for CVE-2024-56326 and CVE-2025-27516. Targeted regression tests and full Python 2.7 Bookworm runtime rebuild pass. |
| #144 ([GHSA](https://github.com/advisories/GHSA-cpwx-vrp4-4pq7)) | CVE-2025-27516 | Jinja2 | requirements-server.txt | = 2.11.3 | medium | dismissed/fix_started | Fixed in 571a91e5: Jinja2 2.11.3 backports sandbox protections for CVE-2024-56326 and CVE-2025-27516. Targeted regression tests and full Python 2.7 Bookworm runtime rebuild pass. |
| #145 ([GHSA](https://github.com/advisories/GHSA-9hjg-9r4m-mvj7)) | CVE-2024-47081 | requests | requirements-server.txt | = 2.27.1 | medium | dismissed/fix_started | Backported Requests CVE-2024-47081 netrc hostname fix to requests 2.27.1 for Python 2.7. Full Bookworm runtime rebuild and dedicated regression test passed. Commit 3ba709361d31ff800ae0e6ca70b8eb9547013e65. |
| #146 ([GHSA](https://github.com/advisories/GHSA-pq67-6m6q-mj2v)) | CVE-2025-50181 | urllib3 | requirements-server.txt | = 1.26.20 | medium | dismissed/not_used | PADIT server does not instantiate urllib3 PoolManager/ProxyManager/Retry or configure PoolManager-level retries to control redirects. HTTP access uses Requests sessions/adapters; upstream advisory states default Requests users are not affected. No vulnerable usage found. |
| #147 ([GHSA](https://github.com/advisories/GHSA-hw6f-rjfj-j7j7)) | CVE-2025-58068 | eventlet | requirements-server.txt | = 0.33.3 | medium | dismissed/fix_started | Backported upstream Eventlet fix for CVE-2025-58068 on eventlet 0.33.3. Full Bookworm runtime build and regression test passed. Commit: 09a675749055deb26b2fad0182f775c8b76ec1e8 |
| #148 ([GHSA](https://github.com/advisories/GHSA-g8c6-8fjj-2r4m)) | CVE-2025-61765 | python-socketio | requirements-server.txt | = 4.4.0 | medium | dismissed/not_used | CVE affects python-socketio multi-server message queue managers using pickle. PADIT server uses BaseManager with no message_queue/client_manager configuration, and the agent uses socketIO_client instead. Runtime verification confirmed socketio.base_manager.BaseManager. |
| #149 ([GHSA](https://github.com/advisories/GHSA-hgf8-39gv-g3f2)) | CVE-2025-66221 | werkzeug | requirements-server.txt | = 1.0.1 | medium | dismissed/fix_started | Backported the upstream Werkzeug safe_join security fixes to Werkzeug 1.0.1 for the Bookworm server runtime. Consolidated regression tests pass and the full PADIT runtime build succeeds. Commit 2c8a42b7ea51fab87fde2af052f6956545906676. |
| #150 ([GHSA](https://github.com/advisories/GHSA-gm62-xv2j-4w53)) | CVE-2025-66418 | urllib3 | requirements-server.txt | = 1.26.20 | high | dismissed/tolerable_risk | Applicable to PADIT Bookworm. CVE-2025-66418 mitigation backported to urllib3 1.26.20 in c801fa45. Validation: 5 chained gzip encodings decode successfully; 6 are rejected with ContentDecodingError. Full Bookworm runtime build/regression PASS. |
| #151 ([GHSA](https://github.com/advisories/GHSA-2xpw-w6gg-jr37)) | CVE-2025-66471 | urllib3 | requirements-server.txt | = 1.26.20 | high | dismissed/tolerable_risk | CVE-2025-66471 backported to urllib3 1.26.20 in 1b0173b2. Normal/chunked gzip, deflate, raw deflate and MultiDecoder tests PASS. Full Bookworm runtime regression PASS. Compatible with Requests 2.26.0 and 2.27.1. |
| #152 ([GHSA](https://github.com/advisories/GHSA-38jv-5279-wg99)) | CVE-2026-21441 | urllib3 | requirements-server.txt | = 1.26.20 | high | dismissed/not_used | PADIT uses Requests, which calls urllib3 with redirect=False and handles redirects itself. No direct urllib3 PoolManager/ProxyManager redirect usage found in the codebase. CVE-2026-21441 path is not used. |
| #153 ([GHSA](https://github.com/advisories/GHSA-87hc-h4r5-73f7)) | CVE-2026-21860 | Werkzeug | requirements-server.txt | = 1.0.1 | medium | dismissed/fix_started | Backported the upstream Werkzeug safe_join security fixes to Werkzeug 1.0.1 for the Bookworm server runtime. Consolidated regression tests pass and the full PADIT runtime build succeeds. Commit 2c8a42b7ea51fab87fde2af052f6956545906676. |
| #154 ([GHSA](https://github.com/advisories/GHSA-r6ph-v2qm-q3c2)) | CVE-2026-26007 | cryptography | requirements-server.txt | = 3.3.2 | high | dismissed/not_used | CVE-2026-26007 affects subgroup validation for SECT elliptic curves. PADIT server Python code uses RSA primitives only; no EllipticCurve, ECDSA, ECDH, SECT, or SECP cryptography API usage was found. |
| #155 ([GHSA](https://github.com/advisories/GHSA-29vq-49wr-vm6x)) | CVE-2026-27199 | werkzeug | requirements-server.txt | = 1.0.1 | medium | dismissed/fix_started | Backported the upstream Werkzeug safe_join security fixes to Werkzeug 1.0.1 for the Bookworm server runtime. Consolidated regression tests pass and the full PADIT runtime build succeeds. Commit 2c8a42b7ea51fab87fde2af052f6956545906676. |
| #156 ([GHSA](https://github.com/advisories/GHSA-68rp-wp8r-4726)) | CVE-2026-27205 | flask | requirements-server.txt | = 1.1.4 | low | dismissed/fix_started | Backported and validated on Flask 1.1.4 for Python 2.7 in commit 834df22d786483a30013b0f39953280fe0ed06e9. Targeted regression tests and full Bookworm runtime build passed. |
| #157 ([GHSA](https://github.com/advisories/GHSA-vp96-hxj8-p424)) | CVE-2026-27448 | pyopenssl | requirements-server.txt | = 19.0.0 | low | dismissed/fix_started | CVE-2026-27448 backported to pyOpenSSL 19.0.0 for PADIT Python 2.7. Commit bc03a837 on release/1.8.3. SNI TLS regression PASS (normal and fatal alert). Debian 12 Bookworm autonomous rebuild PASS (40 sections, exit 0). |
| #158 ([GHSA](https://github.com/advisories/GHSA-gc5v-m9x4-r6x2)) | CVE-2026-25645 | requests | requirements-server.txt | = 2.27.1 | medium | dismissed/fix_started | Backported Requests CVE-2026-25645 temp-file fix to requests 2.27.1 for Python 2.7. Full Bookworm runtime rebuild and dedicated uniqueness regression test passed. Commit 8e63b72c1c7671e4e6390afba50dda2aaa63c4e0. |
| #159 ([GHSA](https://github.com/advisories/GHSA-m959-cc7f-wv43)) | CVE-2026-34073 | cryptography | requirements-server.txt | = 3.3.2 | low | dismissed/not_used | CVE-2026-34073 affects DNS NameConstraints enforcement on peer names. PADIT server uses its custom CertificateVerificationContext, which validates issuer linkage and certificate signatures only; it does not perform DNS peer-name or NameConstraints validation. |
| #160 ([GHSA](https://github.com/advisories/GHSA-vfmq-68hx-4jfw)) | CVE-2026-41066 | lxml | requirements-server.txt | = 5.0.2 | high | dismissed/fix_started | Fixed in fbaf3047: lxml 5.0.2 + PADIT backport sets ETCompatXMLParser/iterparse resolve_entities="internal" by default. etree.c regenerated with Cython 3.0.9; Python 2.7 wheel built and regression-tested. Full Bookworm runtime rebuild passes. |
| #161 ([GHSA](https://github.com/advisories/GHSA-qccp-gfcp-xxvc)) | CVE-2026-44431 | urllib3 | requirements-server.txt | = 1.26.20 | high | dismissed/not_used | PADIT does not use urllib3 ProxyManager.connection_from_url().urlopen() or low-level proxy redirects. Requests disables urllib3 redirects and handles them itself. CVE-2026-44431 affected path is not used. |
| #162 ([GHSA](https://github.com/advisories/GHSA-c38f-wx89-p2xg)) | CVE-2026-44660 | ujson | requirements-server.txt | = 2.0.3 | high | dismissed/not_used | PADIT does not use ujson.dump(). The codebase uses ujson.dumps() and loads(), which the advisory explicitly states are unaffected by CVE-2026-44660. |
| #163 ([GHSA](https://github.com/advisories/GHSA-537c-gmf6-5ccf)) | GHSA-537c-gmf6-5ccf | cryptography | requirements-server.txt | = 3.3.2 | high | dismissed/not_used | Server runtime no longer uses cryptography bundled-OpenSSL wheels. Commit 9fba2a048e58c08368ca4a4f100595eafe075416 builds cryptography 3.3.2 from source and links it to Debian system OpenSSL 3.0.22. |
| #164 ([GHSA](https://github.com/advisories/GHSA-3j69-69wj-xqx2)) | CVE-2026-54911 | ujson | requirements-server.txt | = 2.0.3 | medium | dismissed/not_used | PADIT does not use ujson reject_bytes=False. ujson.dumps() is called only with default options, while the remaining usages are loads(). CVE-2026-54911 affected serialization path is not used. |
| #165 ([GHSA](https://github.com/advisories/GHSA-m9gh-vj53-gvh9)) | CVE-2026-48809 | python-engineio | requirements-server.txt | = 3.11.2 | high | dismissed/not_used | PADIT uses Flask-SocketIO/Engine.IO in eventlet mode. The CVE-2026-48809 affected paths are ASGI long-polling POST and Aiohttp WebSocket, neither of which is used by the PADIT server. |
| #166 ([GHSA](https://github.com/advisories/GHSA-cgwc-pv48-fhj5)) | CVE-2026-48802 | python-engineio | requirements-server.txt | = 3.11.2 | high | dismissed/not_used | python-engineio 3.11.2 does not contain the vulnerable server-driven heartbeat implementation. No schedule_ping/_send_ping path exists; PING only updates last_ping and returns PONG. CVE-2026-48802 path is not used. |
| #167 ([GHSA](https://github.com/advisories/GHSA-5w7q-77mv-v69f)) | CVE-2026-48804 | python-socketio | requirements-server.txt | = 4.4.0 | high | dismissed/tolerable_risk | CVE-2026-48804 backported to python-socketio 4.4.0 in 38e4ffc8. Unknown binary clients are rejected and partial binary packets are cleared on disconnect. Regression test and full Bookworm runtime validation PASS. |
| #168 ([GHSA](https://github.com/advisories/GHSA-8988-9cw3-xx77)) | CVE-2026-97687 | urllib3 | requirements-server.txt | = 1.26.20 | high | dismissed/not_used | PADIT uses Requests proxy support with urllib3 defaults. No proxy_ssl_context, proxy TLS assertions, or use_forwarding_for_https configuration found. Requests 2.26/2.27 do not supply these options. CVE-2026-97687 affected configuration is not used. |
| #169 ([GHSA](https://github.com/advisories/GHSA-vxq7-64xx-v4gw)) | CVE-2026-97689 | urllib3 | requirements-server.txt | = 1.26.20 | high | dismissed/tolerable_risk | Applicable to PADIT Bookworm. Python 2.7 prevents urllib3 2.8.0. CVE-2026-97689 mitigation backported to urllib3 1.26.20 in 0b013a14, merged by 2aec590a. Chunked normal/oversized tests, Requests compatibility and full runtime regression all PASS. |
| #170 ([GHSA](https://github.com/advisories/GHSA-g6x2-hccm-hh4m)) | CVE-2026-102598 | Werkzeug | requirements-agent.txt | = 1.0.1 | medium | dismissed/fix_started | Backported Werkzeug safe_join security fixes including CVE-2026-102598 in commit 2c8a42b7ea51fab87fde2af052f6956545906676. Runtime regression coverage is included in the Bookworm builder. |
| #171 ([GHSA](https://github.com/advisories/GHSA-g6x2-hccm-hh4m)) | CVE-2026-102598 | Werkzeug | requirements-server.txt | = 1.0.1 | medium | dismissed/fix_started | Backported the upstream Werkzeug safe_join security fixes to Werkzeug 1.0.1 for the Bookworm server runtime. Consolidated regression tests pass and the full PADIT runtime build succeeds. Commit 2c8a42b7ea51fab87fde2af052f6956545906676. |
| #172 ([GHSA](https://github.com/advisories/GHSA-jfhm-5ghh-2f97)) | CVE-2023-49083 | cryptography | requirements-server.txt | = 3.3.2 | medium | dismissed/fix_started | Fixed in 3208227f: cryptography 3.3.2 backports CVE-2023-49083 NULL guard for PKCS7 loading. Python 2.7/OpenSSL 3 wheel rebuilt; PKCS7 NoCerts regression returns []; full Bookworm PADIT runtime tests pass. |
| #173 ([GHSA](https://github.com/advisories/GHSA-jfhm-5ghh-2f97)) | CVE-2023-49083 | cryptography | requirements-agent.txt | = 3.3.2 | medium | dismissed/fix_started | CVE-2023-49083 backported to cryptography 3.3.2. Patch: utils/patch-cryptography-3.3.2/CVE-2023-49083.patch. PKCS7 DER/PEM regression PASS on Windows (1.8.3.7694) and Unix Bookworm H73. Evidence: W32-H74-B/C/F, commit 337863c6. |
| #174 ([GHSA](https://github.com/advisories/GHSA-hwfp-hg2m-9vr2)) | CVE-2021-32559 | pywin32 | requirements-agent-windows.txt | = 228 | high | dismissed/fix_started | CVE-2021-32559 backported to pywin32 228 for Python 2.7 x86. PADIT fc83e60a5: two upstream security patches, SHA256 checks, VC9 native rebuild in script 02, corrected DLL deployment. Full autonomous runtime build PASS; 7/7 ACL overflow tests PASS. |
| #175 ([GHSA](https://github.com/advisories/GHSA-3rq5-2g8h-59hc)) | CVE-2023-29483 | dnspython | requirements-agent-windows.txt | = 1.16.0 | medium | dismissed/fix_started | CVE-2023-29483 backported to dnspython 1.16.0 and Eventlet 0.33.3 in the Windows autonomous runtime. Windows x86/Python 2.7 build PASS; standalone DNS, Eventlet post-fix and direct UDP regression tests 3/3 PASS. |
| #176 ([GHSA](https://github.com/advisories/GHSA-jr27-m4p2-rc6r)) | CVE-2026-30922 | pyasn1 | requirements-agent-windows.txt | = 0.5.1 | high | fixed | — |
| #177 ([GHSA](https://github.com/advisories/GHSA-8ppf-4f7h-5ppj)) | CVE-2026-59885 | pyasn1 | requirements-agent-windows.txt | = 0.5.1 | high | fixed | — |
| #178 ([GHSA](https://github.com/advisories/GHSA-hm4w-wwcw-mr6r)) | CVE-2026-59886 | pyasn1 | requirements-agent-windows.txt | = 0.5.1 | high | fixed | — |
| #179 ([GHSA](https://github.com/advisories/GHSA-m4p7-r5rc-7g4j)) | CVE-2026-59884 | pyasn1 | requirements-agent-windows.txt | = 0.5.1 | high | fixed | — |
| #180 ([GHSA](https://github.com/advisories/GHSA-jr27-m4p2-rc6r)) | CVE-2026-30922 | pyasn1 | requirements-agent.txt | = 0.5.1 | high | dismissed/fix_started | Backported CVE-2026-30922 to pyasn1 0.5.1 for Python 2.7. Windows patched-wheel build validated; Unix 1174 tests (3 skipped), isolated installation and constructor integration PASS. Commit 61c8593e. |
| #181 ([GHSA](https://github.com/advisories/GHSA-8ppf-4f7h-5ppj)) | CVE-2026-59885 | pyasn1 | requirements-agent.txt | = 0.5.1 | high | dismissed/fix_started | Backported CVE-2026-59885 to pyasn1 0.5.1 for Python 2.7. Windows patched-wheel build validated; Unix 1174 tests (3 skipped), isolated installation and constructor integration PASS. Commit 61c8593e. |
| #182 ([GHSA](https://github.com/advisories/GHSA-hm4w-wwcw-mr6r)) | CVE-2026-59886 | pyasn1 | requirements-agent.txt | = 0.5.1 | high | dismissed/fix_started | Backported CVE-2026-59886 to pyasn1 0.5.1 for Python 2.7. Windows patched-wheel build validated; Unix 1174 tests (3 skipped), isolated installation and constructor integration PASS. Commit 61c8593e. |
| #183 ([GHSA](https://github.com/advisories/GHSA-m4p7-r5rc-7g4j)) | CVE-2026-59884 | pyasn1 | requirements-agent.txt | = 0.5.1 | high | dismissed/fix_started | Backported CVE-2026-59884 to pyasn1 0.5.1 for Python 2.7. Windows patched-wheel build validated; Unix 1174 tests (3 skipped), isolated installation and constructor integration PASS. Commit 61c8593e. |
| #185 ([GHSA](https://github.com/advisories/GHSA-6q48-6c7w-9gw2)) | CVE-2026-144304 | certifi | requirements-agent.txt | = 2021.10.8 | critical | dismissed/fix_started | PADIT W17: certifi 2021.10.8 with controlled Mozilla 2026.10.19 CA bundle. Compromised emSign G3 root removed. Unix/Windows Python 2.7 builds PASS; runtime and pip-vendored bundles SHA256 PASS. Commit 65cc83f8. Only PADIT patched runtimes covered. |
| #186 ([GHSA](https://github.com/advisories/GHSA-22qq-2fwx-7p67)) | CVE-2026-114608 | pylint | requirements-agent.txt | = 1.7.4 | medium | fixed | — |
| #187 ([GHSA](https://github.com/advisories/GHSA-45c3-73f7-pv4m)) | CVE-2026-114605 | dnspython | requirements-agent-windows.txt | = 1.16.0 | high | dismissed/fix_started | PADIT W18: dnspython 1.16.0 CVE-2026-114605 backport limits DNS compression pointer hops to 16. Unix Bookworm and Windows x86/VC9 autonomous builds PASS; 16/17-hop regression PASS. Previous CVE-2023-29483 fix preserved. Commit fe3a594c. PADIT patched runtimes only. |
| #188 ([GHSA](https://github.com/advisories/GHSA-fm9c-5rcf-2q5p)) | CVE-2026-119194 | pyasn1 | requirements-agent.txt | = 0.5.1 | high | dismissed/fix_started | PADIT W21: pyasn1 0.5.1 CVE backport (Python 2.7), commit 3a9c2e88. Debian Bookworm and Windows x86: 1174 tests OK (3 skipped). Windows wheel built, installed and verified. Full PADIT runtime rebuild pending. |
| #189 ([GHSA](https://github.com/advisories/GHSA-9m75-vc3g-4x39)) | CVE-2026-119195 | pyasn1 | requirements-agent.txt | = 0.5.1 | high | dismissed/fix_started | PADIT W21: pyasn1 0.5.1 CVE backport (Python 2.7), commit 3a9c2e88. Debian Bookworm and Windows x86: 1174 tests OK (3 skipped). Windows wheel built, installed and verified. Full PADIT runtime rebuild pending. |
| #190 ([GHSA](https://github.com/advisories/GHSA-mm57-4v3p-rchx)) | CVE-2026-119197 | pyasn1 | requirements-agent.txt | = 0.5.1 | high | dismissed/fix_started | PADIT W21: pyasn1 0.5.1 CVE backport (Python 2.7), commit 3a9c2e88. Debian Bookworm and Windows x86: 1174 tests OK (3 skipped). Windows wheel built, installed and verified. Full PADIT runtime rebuild pending. |
| #191 ([GHSA](https://github.com/advisories/GHSA-2qm8-x737-gmw5)) | CVE-2026-119196 | pyasn1 | requirements-agent.txt | = 0.5.1 | high | dismissed/fix_started | PADIT W21: pyasn1 0.5.1 CVE backport (Python 2.7), commit 3a9c2e88. Debian Bookworm and Windows x86: 1174 tests OK (3 skipped). Windows wheel built, installed and verified. Full PADIT runtime rebuild pending. |
| #192 ([GHSA](https://github.com/advisories/GHSA-4j63-6c4x-wfg4)) | CVE-2026-126192 | soupsieve | requirements-agent.txt | = 1.9.6 | medium | dismissed/fix_started | Soup Sieve 1.9.6 security backport integrated in PADIT Community 1.8.3, commit 66541274 (release/1.8.3). CVE-2026-126190 through CVE-2026-126193. Windows x86: 13/13 regression tests PASS. Debian Bookworm Python 2.7: 13/13 regression tests PASS. |
| #193 ([GHSA](https://github.com/advisories/GHSA-mmhr-3c5m-f64f)) | CVE-2026-126190 | soupsieve | requirements-agent.txt | = 1.9.6 | high | dismissed/fix_started | Soup Sieve 1.9.6 security backport integrated in PADIT Community 1.8.3, commit 66541274 (release/1.8.3). CVE-2026-126190 through CVE-2026-126193. Windows x86: 13/13 regression tests PASS. Debian Bookworm Python 2.7: 13/13 regression tests PASS. |
| #194 ([GHSA](https://github.com/advisories/GHSA-7g44-g9rc-x53w)) | CVE-2026-126193 | soupsieve | requirements-agent.txt | = 1.9.6 | medium | dismissed/fix_started | Soup Sieve 1.9.6 security backport integrated in PADIT Community 1.8.3, commit 66541274 (release/1.8.3). CVE-2026-126190 through CVE-2026-126193. Windows x86: 13/13 regression tests PASS. Debian Bookworm Python 2.7: 13/13 regression tests PASS. |
| #195 ([GHSA](https://github.com/advisories/GHSA-6655-6qjp-jx7x)) | CVE-2026-126191 | soupsieve | requirements-agent.txt | = 1.9.6 | high | dismissed/fix_started | Soup Sieve 1.9.6 security backport integrated in PADIT Community 1.8.3, commit 66541274 (release/1.8.3). CVE-2026-126190 through CVE-2026-126193. Windows x86: 13/13 regression tests PASS. Debian Bookworm Python 2.7: 13/13 regression tests PASS. |
| #196 ([GHSA](https://github.com/advisories/GHSA-vvf4-9x63-8xvv)) | CVE-2026-128089 | dnspython | requirements-agent-windows.txt | = 1.16.0 | high | dismissed/fix_started | CVE-2026-128089 backported to dnspython 1.16.0 for PADIT Community 1.8.3 Windows x86. Commit 1655673f on release/1.8.3. Six regression tests PASS on isolated patched package and six PASS on installed autonomous Windows runtime. Full constructor reproducibility remains pending. |

## 7. Conclusion

PADIT a fait l’objet d’un travail de modernisation et de remédiation documenté, comprenant des mises à niveau, des rétroportages, des suppressions de dépendances et des analyses d’applicabilité. Les limitations exposées ci-dessus restent partie intégrante du bilan de cette RC1.
