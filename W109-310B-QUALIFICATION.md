# W109-310B — Publication de l'agent et BuildKit 1.1.0

## Publication sous Debian Bookworm

Le serveur garde l'URL POST /upload_waptsetup et exige deux champs multipart :
file pour waptagent.exe et inventory pour waptagent.exe.inventory.json. Une
console ancienne qui tente de publier un EXE seul reçoit un refus explicite.
Les téléchargements WAPT conservent leurs URL historiques.

Avant activation, vérifier la configuration Nginx générée : le dépôt doit
être sur un seul système de fichiers Linux, le serveur doit pouvoir écrire
dans wapt_folder et Nginx doit pouvoir lire les générations validées.
Le préfixe privé /wapt/.agent- est bloqué en HTTP. Appliquer le template Nginx
mis à jour en même temps que le serveur. Sans ce template, Nginx peut continuer
à servir les fichiers historiques laissés en place durant la reprise.

Authenticode : pefile est déjà fourni par le serveur pour lire les ressources
PE. Il ne valide pas Authenticode. OpenSSL CMS seul ne relie pas le contenu
signé au hachage Authenticode du PE. Pour la publication, prévoir
/usr/bin/osslsigncode (paquet Debian Bookworm 2.5), ainsi que ces options dans
la section [options] de waptserver.ini :

    agent_signing_certificate = /chemin/administratif/certificat-signataire.pem
    agent_signing_ca = /chemin/administratif/ca-racine-signature.pem
    agent_timestamp_ca = /etc/ssl/certs/ca-certificates.crt

Le premier PEM contient uniquement le certificat public du signataire
Authenticode approuvé, avec l'usage de signature de code. Son empreinte SHA256
est épinglée. Le deuxième PEM contient les ancres de confiance de sa chaîne
Authenticode. Sur waptworm, utiliser la Thouet Software Signing Root CA dans
ce fichier. Le troisième PEM contient les ancres propres à l'horodatage TSA.
Laisser ces fichiers sous contrôle de
l'administrateur. Aucun certificat fourni par le POST n'est utilisé comme
ancre de confiance. Le serveur refuse la publication si le vérificateur ou
la configuration de confiance manque.

La génération active est désignée par .agent-current. Les fichiers d'une
génération publiée ne sont jamais réécrits. Une ancienne génération est
retenue au moins 24 h après sa désactivation. Au maximum huit générations
sont admises. Une nouvelle publication est refusée si toutes les places sont
prises par des générations encore à retenir. Le nettoyage des générations
expirées est effectué lors d'une publication suivante. Les URL historiques
peuvent servir les deux anciens fichiers déjà présents tant que le premier
lot valide n'a pas été publié. Répliquer une génération complète puis son
sélecteur sur chaque miroir. Tester la réplication locale avant de l'activer
sur les dépôts secondaires.

Sur Bookworm avec le venv du serveur, lancer :
    python -B -m unittest discover -s tests -p test_agent_publication.py

Sur Linux cette suite utilise flock, symlink et rename réels. Pour activer le
test Authenticode avec la commande ci-dessus, définir PADIT_TEST_SIGNED_AGENT
sur un EXE Community signé qui possède son JSON adjacent, et
PADIT_TEST_AGENT_SIGNER sur le certificat PEM du signataire.
Indiquer la racine distincte dans PADIT_TEST_AGENT_SIGNING_CA. Pour un EXE
horodaté, indiquer PADIT_TEST_TSA_CA. Le test vérifie l'agent intact avec la
racine et exige le refus si la CA manque ou si le certificat signataire est
fourni à sa place. Il altère ensuite une copie du PE et recalcule le SHA256
du JSON pour vérifier le refus Authenticode.

En complément,
depuis un dépôt jetable servi par Nginx, publier deux agents Community signés,
tenter une signature altérée et une signature d'un autre signataire, puis
basculer pendant un téléchargement lent. Vérifier les URL historiques, les
Range, les règles mTLS du dépôt et les URL épinglées. Vérifier aussi la
signature de production horodatée avec le paquet Debian exact.

## Construction de l'archive BuildKit 1.1.0

Conserver l'archive officielle 1.0.0 et son SHA256 sous leurs noms d'origine.
Extraire cette archive vérifiée vers un nouveau dossier
PADIT-BuildKit-v1.1.0. Ajouter uniquement le redistribuable Microsoft signé
KB2538243 dans runtime/vc_redist/vcredist_x86.exe. Garder les fichiers VC9
de la version de base dans le kit pour les anciens constructeurs.

Source Microsoft de l'EXE :
https://download.microsoft.com/download/5/D/8/5D8C65CB-C849-4025-8E95-C3966CAFD8AE/vcredist_x86.exe

SHA256 attendu de l'EXE :
8742BCBF24EF328A72D2A27B693CC7071E38D3BB4B9B44DEC42AA3D2C8D61D92

Vérifier Get-AuthenticodeSignature (Valid, Microsoft Corporation).
Version EXE 9.0.30729.5677 et version MSI embarquée 9.0.30729.6161.

Écrire VERSION (1.1.0), BuildKit.json (base, chemin, versions, provenance et
SHA256), puis SHA256SUMS (un enregistrement par fichier, hors SHA256SUMS,
chemins relatifs avec slash et triés). Comparer les autres entrées avec le
manifeste officiel de la v1.0.0. Créer PADIT-BuildKit-v1.1.0.tar.gz et un
fichier .sha256 externe. Vérifier la somme externe, extraire dans un
répertoire neuf, vérifier toutes les sommes du manifeste et la signature
Microsoft. Publier l'archive et sa somme ensemble sous une référence v1.1.0
distincte. Ne pas remplacer les liens ni les sommes qui identifient la v1.0.0.

La copie de qualification construite à partir du BuildKit local déballé
reste candidate tant que la comparaison avec l'archive 1.0.0 officielle n'a
pas été faite.
