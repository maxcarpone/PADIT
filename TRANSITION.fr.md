# PADIT Community — Transition des agents WAPT Community

[English](TRANSITION.md) | [Accueil](README.fr.md)

Ce guide décrit la transition progressive des postes Windows déjà équipés de WAPT Community vers PADIT Community 1.8.3 RC1. Il complète le [guide de migration serveur](WAPT_DR_DEBIAN10.fr.md) et le [guide d'installation](INSTALL.fr.md).

Agent cible **1.8.3.7812** (`release/1.8.3`, `407c3682`).

L'objectif est de conserver l'identité des postes et leurs affectations, sans imposer une réinstallation manuelle de chaque agent ni un redémarrage forcé du parc.

## 1. Principe général

Les deux infrastructures coexistent pendant la migration :

| Infrastructure | Rôle |
|---|---|
| WAPT Community historique | Continue à administrer les postes non migrés et distribue le paquet de transition. |
| PADIT Community cible | Héberge les données restaurées, fournit l'agent personnalisé et reçoit les postes migrés. |

Le paquet de transition est créé et signé depuis la console PADIT, puis importé et déployé depuis la console WAPT historique. Son installation prépare localement le poste. La mise à niveau de l'agent intervient au prochain démarrage naturel de Windows. Le moteur confirme ensuite l'enregistrement sur le serveur cible.

Ne pas confondre ce paquet avec le paquet habituel `<préfixe>-waptupgrade`, destiné à une mise à niveau classique de l'agent. La transition change également le serveur de rattachement.

## 2. Prérequis

- Infrastructure historique WAPT Community 1.8.2 opérationnelle ; scénario de référence testé : 1.8.2.7393.
- Serveur PADIT RC1 installé sous Debian 12, données historiques restaurées et contrôlées conformément au guide de migration serveur.
- Console PADIT et console WAPT historique accessibles à l'administrateur.
- Résolution DNS et accès réseau des postes vers les deux infrastructures pendant la coexistence.
- Certificat de signature de paquets autorisé par les agents historiques et clé privée correspondante disponible sur le poste d'administration qui signe le paquet de transition.
- Agent PADIT personnalisé pour la cible, généré et publié correctement.
- Poste pilote Windows disposant d'un agent historique fonctionnel. Choisir d'abord un poste non critique.

Le projet cible Windows 10 et 11 avec des binaires x86. Les essais ne couvrent pas toutes les éditions et versions. Les versions antérieures de Windows sont hors qualification RC1. Les binaires x86 fonctionnent aussi sur les systèmes x64 testés. Les agents Windows x64 natifs et Unix ainsi que les autres éditions de WAPT sont hors périmètre.

### 2.1. Préparer les adresses des serveurs

Exemple utilisé dans ce guide :

| Paramètre | Exemple fictif |
|---|---|
| Serveur historique | `https://wapt.example.org` |
| Dépôt historique | `https://wapt.example.org/wapt` |
| Serveur cible | `https://padit.example.org` |
| Dépôt cible | `https://padit.example.org/wapt` |

Adapter ces valeurs à l'installation réelle. L'adresse historique doit correspondre à celle effectivement configurée sur les agents à migrer ; ne pas substituer arbitrairement un FQDN à une adresse IP utilisée dans leur configuration. Ne pas rediriger le DNS historique vers la cible pour simuler une transition.

### 2.2. Préparer la confiance et les certificats

La signature WAPT du paquet de transition doit être reconnue par les agents historiques. Sélectionner également les certificats publics nécessaires à la vérification des paquets sur l'infrastructure cible. Ne pas distribuer les clés privées.

La signature Authenticode des exécutables Windows et la confiance HTTPS sont des mécanismes distincts de la signature WAPT. Les certificats doivent correspondre à leur usage ; suivre les contrôles proposés par le générateur sans contourner ses refus.

Activer la vérification HTTPS. Si `verify_cert` est vide ou vaut `0`, le canal reste chiffré mais un tiers peut usurper le serveur et intercepter les échanges. Avec `verify_cert=1`, la vérification utilise les autorités configurées. Un chemin personnalisé désigne le certificat ou le bundle à utiliser. En cas d’échec, aucun repli automatique ne désactive la vérification.

Avant le déploiement, vérifier aussi les prérequis du [guide d’installation](INSTALL.fr.md). Le programme d’installation 7812 détecte si le runtime Microsoft Visual C++ 2008 x86 (VC9) est nécessaire. Le redistribuable n’est pas embarqué. Si le prérequis manque, prévoir un accès réseau à Microsoft pour télécharger directement KB2538243. Le programme vérifie le SHA256 avant l’installation silencieuse du composant.

## 3. Générer et publier l'agent PADIT cible

Depuis la console PADIT, utiliser la fonction habituelle de génération d'un agent personnalisé, comme décrit dans [INSTALL.fr.md](INSTALL.fr.md).

1. Vérifier les URL du serveur et du dépôt cibles.
2. Sélectionner les certificats publics de signature des paquets autorisés et adapter les paramètres à la politique du site.
3. Vérifier séparément les paramètres de confiance HTTPS de l'agent.
4. Générer l'agent, avec les paramètres de signature de l'installateur nécessaires à la configuration retenue.
5. Publier l'agent sur le serveur PADIT.

Le générateur produit un exécutable et son inventaire JSON associé. La publication lie ces deux fichiers à une même génération. Ne pas copier manuellement un ancien `waptagent.exe` à la place du nouvel agent et ne pas remplacer isolément l'un des deux fichiers.

Le correctif `407c3682` normalise le chemin du certificat HTTPS embarqué sous `{app}\ssl\server` lors du contrôle de l’inventaire de l’agent. L’empreinte attendue du code Inno reste inchangée.

Vérifier que la publication a réussi et que l'agent proposé par le portail cible correspond à la version souhaitée. Le générateur de transition utilise les entrées publiées sur le dépôt cible ; un ancien agent ou un inventaire incohérent ne doit pas servir à la migration.

## 4. Générer le paquet de transition

Dans la console PADIT, ouvrir **Outils → Générer un paquet de transition…**.

Renseigner les informations demandées par le dialogue : identifier le serveur historique à partir de l'adresse réellement utilisée par les agents, vérifier les adresses cibles, les éléments de confiance et de signature ainsi que les paramètres de sortie du paquet. Utiliser une identité de signature de paquets reconnue par les agents historiques.

Lancer la génération. Le générateur récupère l'agent et son inventaire depuis le dépôt cible, contrôle leur cohérence et prépare le paquet WAPT signé. La sortie est un fichier `.wapt` local destiné à l'infrastructure historique.

Conserver le chemin de sortie indiqué par le générateur. En cas d'échec, lire le diagnostic affiché, corriger la configuration ou les éléments de confiance concernés, puis recommencer. Ne pas publier un paquet incomplet et ne pas modifier manuellement son contenu après signature.

La génération ne constitue pas encore un déploiement : aucun poste historique ne doit être considéré comme migré à cette étape.

## 5. Importer le paquet dans WAPT Community

Cette étape s'effectue dans la **console WAPT historique**, connectée au serveur source, et non dans la console PADIT cible.

1. Utiliser la fonction habituelle d'importation d'un paquet WAPT depuis un fichier local et sélectionner le fichier `.wapt` produit précédemment.
2. Vérifier l'identité de signature du paquet et s'assurer qu'elle est autorisée par les agents historiques. Si la procédure d'importation de l'infrastructure implique une nouvelle signature, utiliser uniquement l'identité de signature autorisée prévue pour cette infrastructure, sans modifier la charge de transition.
3. Publier le paquet dans le dépôt historique et vérifier sa disponibilité.
4. Sélectionner le poste pilote dans la grille des hôtes et lui affecter le paquet comme une dépendance habituelle.
5. Enregistrer l'affectation puis déclencher la mise à jour et l'installation depuis la console historique.

Ne pas affecter immédiatement le paquet à l'ensemble du parc. Éviter les installations ou mises à niveau d'agent concurrentes, notamment un paquet historique `waptupgrade` susceptible de réinstaller l'ancien agent pendant la transition.

## 6. Déroulement sur le poste pilote

### 6.1. Préparation

L'installation du paquet sur l'agent historique prépare le moteur de transition et les fichiers nécessaires. Le moteur contrôle notamment la provenance des entrées, la configuration source, l'identité locale et la cohérence des fichiers attendus.

Une tâche planifiée unique `PADIT-Transition`, exécutée sous le compte SYSTEM au démarrage de Windows, prend en charge la suite. À ce stade, le poste n'est pas encore migré. Le paquet peut avoir été installé avec succès alors que l'agent reste rattaché à l'infrastructure historique.

### 6.2. Prochain démarrage

Lors du prochain démarrage de Windows, le moteur effectue la mise à niveau silencieuse avec l'installateur PADIT. Pour le pilote, l'administrateur peut choisir un redémarrage normal à un moment approprié, après la fermeture des travaux de l'utilisateur. En exploitation courante, laisser intervenir le prochain démarrage naturel.

Le paquet ne force pas de redémarrage. Aucune GPO de démarrage supplémentaire, modification de `waptexit` ou intervention manuelle sur la tâche planifiée n'est nécessaire dans le parcours nominal.

Le moteur conserve les éléments d'identité du poste et les données locales prévus par le mécanisme : mode d'identification, clés et certificats nécessaires, configuration effective et base SQLite. Les paramètres de rattachement sont adaptés à la cible. Il ne s'agit pas d'une sauvegarde complète du poste.

### 6.3. Enregistrement et confirmation

Après l'installation, le moteur poursuit l'enregistrement sur le serveur cible et sa confirmation. Une installation Inno réussie n'est pas à elle seule une preuve de migration : la confirmation sur le serveur cible est également nécessaire.

Le parcours prévoit jusqu'à trois tentatives d'installation et trois tentatives d'enregistrement. Si l'installation a déjà réussi, la reprise privilégie la poursuite de l'enregistrement plutôt qu'une réinstallation systématique. Après confirmation réussie, le plan local et la tâche de transition sont supprimés.

La durée dépend du poste, de l'installation et de la disponibilité du réseau. Ne pas imposer un délai fixe à partir duquel une transition doit être considérée comme échouée.

## 7. Suivre la migration dans PADIT

La console PADIT comporte une colonne **Transition** et des boutons de filtrage associés :

| État | Signification |
|---|---|
| Non migré | Hôte historique connu de la cible, sans confirmation de transition. |
| Migré | Hôte dont la transition vers PADIT a été confirmée. |
| Natif | Hôte relevant d'une installation PADIT sans transition historique enregistrée. |

Ces états sont indépendants de la joignabilité. Un hôte migré peut être temporairement hors ligne ; un hôte historique visible dans les données restaurées n'est pas nécessairement connecté à PADIT. Ne pas utiliser la seule colonne de connexion ou la seule version de l'agent pour conclure à une transition réussie.

Pour le pilote, actualiser la grille de la console cible et vérifier :

- La présence de l'hôte attendu, sans doublon d'identité inattendu ;
- L'état **Migré** et, lorsque le poste est en ligne, sa joignabilité ;
- La version de l'agent PADIT ;
- La réception de l'inventaire et la cohérence des affectations directes et de groupe ;
- L'exécution et le retour d'une action distante simple, par exemple une mise à jour de la liste des paquets.

L'ancienne console peut conserver l'enregistrement historique du poste. Sa présence dans cette console ne signifie pas que le poste continue à lui communiquer ses inventaires.

## 8. Diagnostic local en cas de difficulté

Les données de transition sont conservées dans le répertoire protégé :

```text
C:\ProgramData\PADIT\Transition\
```

Les éléments principaux sont `upgrade.json` (plan de transition, présent tant que la procédure le nécessite) et `upgrade.log` (journal local). Consulter ces fichiers avec les droits appropriés. Ne pas modifier le plan ni les permissions du répertoire pour forcer une exécution.

Depuis PowerShell administrateur, les commandes suivantes sont uniquement destinées à l'observation :

```powershell
Get-ScheduledTask -TaskName 'PADIT-Transition' -ErrorAction SilentlyContinue
Get-Service waptservice -ErrorAction SilentlyContinue
Test-Path "$env:ProgramData\PADIT\Transition\upgrade.json"
Get-Content "$env:ProgramData\PADIT\Transition\upgrade.log" -Tail 80
```

La dernière commande suppose que le journal existe. L'absence de tâche ou de plan après une confirmation réussie est normale ; elle ne permet pas, seule, de distinguer un succès d'une transition jamais préparée.

| Observation | Action recommandée |
|---|---|
| Paquet non installé | Contrôler sa disponibilité, sa signature, l'affectation et les tâches de l'agent historique. |
| Paquet installé, poste toujours historique | Vérifier si un démarrage a eu lieu et si la préparation a réussi. |
| Installation ou enregistrement en attente | Examiner le journal, la disponibilité réseau et la configuration cible ; laisser le moteur gérer les reprises prévues. |
| Tentatives épuisées ou erreur persistante | Suspendre la généralisation, conserver les journaux et identifier la cause avant un redéploiement explicite. |
| Hôte Migré mais non joignable | Vérifier le service agent, le réseau et la reconnexion ; ne pas relancer une transition simplement pour une perte de connexion. |

Un redéploiement explicite du même paquet authentifié peut permettre de réarmer une transition épuisée après correction de la cause. Ne pas substituer un paquet différent à un plan actif, supprimer les données protégées ou lancer manuellement les commandes internes du moteur. En cas de doute, conserver l'état pour le diagnostic.

Le moteur RC1 ne comporte pas de rollback automatique. Une sauvegarde du serveur historique ne restaure pas l'installation locale d'un agent déjà migré. Un agent historique endommagé avant la transition peut nécessiter une réparation distincte.

### Même UUID, clé publique différente

Si le serveur cible connaît déjà cet UUID avec une autre clé publique, la vérification de la signature échoue. Suspendre le déploiement concerné et conserver les journaux. Comparer l’UUID, l’identité du poste et les empreintes des clés publiques du poste et de la fiche serveur avec une source de confiance indépendante. Si l’écart reste inexpliqué, poursuivre l’investigation sans modifier la fiche.

Une fois l’identité vérifiée, sauvegarder les données nécessaires et faire traiter par un administrateur la fiche dont l’obsolescence est établie. Ne jamais supprimer automatiquement les fiches ni contourner les contrôles cryptographiques. Si l’installation locale est déjà validée, laisser l’enregistrement reprendre automatiquement au prochain démarrage, sans réinstaller l’agent. Vérifier ensuite le statut **Migré**.

## 9. Généraliser progressivement

Après validation du pilote, déployer le paquet depuis le serveur historique sur un groupe limité, puis élargir progressivement aux autres groupes de postes. Utiliser les mécanismes d'affectation habituels du site.

Pendant la coexistence, administrer les postes non migrés depuis WAPT Community et les postes migrés depuis PADIT. Éviter les opérations contradictoires. Les changements effectués sur le serveur historique après la sauvegarde ne sont pas répliqués automatiquement sur la cible : organiser leur gestion avant la généralisation.

Conserver le serveur historique, ses sauvegardes et les moyens de récupération des postes jusqu'à la validation de la migration. Ne retirer les anciennes affectations de transition et ne décommissionner l'infrastructure historique qu'après avoir examiné les postes restants, les erreurs éventuelles et les conséquences de ces opérations. Un poste déjà migré reçoit ensuite ses mises à niveau ordinaires depuis PADIT ; il ne doit pas être soumis à nouveau à la transition pour chaque nouvelle version.

## 10. Checklist de validation

- [ ] Serveur cible installé, restauré et contrôlé.
- [ ] Agent personnalisé PADIT généré et publié avec son inventaire.
- [ ] Certificats et paramètres de confiance vérifiés.
- [ ] Paquet de transition généré depuis PADIT et importé dans WAPT historique.
- [ ] Affectation et installation réussies sur un pilote historique.
- [ ] Mise à niveau exécutée au démarrage naturel, sans intervention manuelle sur le moteur.
- [ ] Hôte confirmé Migré, identité et affectations cohérentes.
- [ ] Inventaire et action distante validés.
- [ ] Absence d'erreur persistante dans le journal ; plan et tâche retirés après réussite.
- [ ] Plan de récupération et déploiement progressif définis avant généralisation.

## 11. Qualification et limites de la RC1

Le 14 décembre 2026, une transition nominale depuis WAPT Community 1.8.2.7393 a été validée sur un poste de test avec le jalon PADIT 1.8.3.7806 : préparation signée, démarrage naturel, installation Inno réussie, confirmation d'enregistrement, suppression du plan et de la tâche et état Migré/Joignable, sans intervention manuelle sur le moteur. Le parcours après démarrage a duré environ trois minutes dans cet environnement.

La version candidate 1.8.3.7808 a ensuite fait l'objet d'essais de mise à niveau classique, d'actions distantes et de reconnexion réseau. La transition nominale intégrale depuis 7393 n'a pas été rejouée sur le build 7808. Une migration généralisée du parc de production n'a pas été qualifiée.

**Qualification 7812.** Génération avec vérification HTTPS active, publication de l’agent et création du paquet de transition validées. Avec le serveur encore en 7808, la migration de WAPT Community 1.8.2.7393 vers l’agent PADIT 7812 a réussi en un seul redémarrage, sans ouverture de session. L’identité machine a été conservée et la console a reçu le statut **Migré**. Après résolution administrative d’une collision d’identité, l’enregistrement a repris automatiquement au démarrage suivant.

La mise à niveau ultérieure du serveur Debian 12 Bookworm amd64 de 7808 vers 7812 a réussi (PASS), tout comme les contrôles de l’API et des services après mise à niveau (PASS). Les parcours historiques n’ont pas tous été rejoués sur 7812.

Les coupures brutales, les configurations et permissions atypiques, les transitions successives et la diversité des environnements Windows restent à qualifier plus largement. La journalisation de transition est locale ; la RC1 ne fournit pas de supervision centralisée exhaustive des erreurs de transition. Le suivi dynamique de l'onglet Tâches présente par ailleurs une anomalie historique encore à reproduire sous PADIT.

## 12. Documentation complémentaire

- [Installation de PADIT](INSTALL.fr.md)
- [Migration du serveur Debian 10 vers Debian 12](WAPT_DR_DEBIAN10.fr.md)
- [Notes de publication](RELEASE_NOTES.fr.md)
- [Rapport de sécurité](SECURITY_FIXES.fr.md)
- [Documentation historique WAPT 1.8 de Tranquil IT](https://www.wapt.fr/fr/archives/doc-1.8/), pour les opérations habituelles d'importation, d'affectation et de déploiement des paquets WAPT.

Ce guide conserve les identifiants techniques WAPT nécessaires à la compatibilité avec les infrastructures historiques.
