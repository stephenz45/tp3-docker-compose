<p align="center">
  <img src="assets/logo-ufhb.jpg" alt="Université Félix Houphouët-Boigny" width="120">
</p>

# Compte rendu : TP 3, une application multi-services avec Docker Compose

**Introduction au Cloud Computing** · L3 SI, RIST & BDGL · Séance 4
**Étudiant :** TRA BI TRA Christian David (travail individuel)
**Sujet :** API Flask + PostgreSQL + stockage objet MinIO, décrits dans un fichier Compose
**Date limite :** vendredi 27 novembre 2026
🎥 **Vidéo :** *lien à ajouter*

## Sommaire

0. [Préparer la VM](#partie-0--préparer-la-vm)
1. [Décrire et lancer l'application](#partie-1--décrire-et-lancer-lapplication)
2. [Vérifier la persistance](#partie-2--vérifier-la-persistance)
3. [Brancher l'API sur la base et le stockage](#partie-3--brancher-lapi-sur-la-base-et-le-stockage)
4. [Sortir les secrets et nettoyer](#partie-4--sortir-les-secrets-et-nettoyer)
5. [Difficultés rencontrées](#difficultés-rencontrées)
6. [Conclusion](#conclusion)

---

## Architecture

```mermaid
flowchart LR
    U["Client<br/>curl / navigateur"] -->|"5000"| API["api<br/>Flask, build ./api"]
    U -->|"9001 (console)"| M
    API -->|"SQL, 5432"| DB[("db<br/>postgres:17<br/>volume db-data")]
    API -->|"API S3, 9000"| M[("minio<br/>bucket fichiers<br/>volume minio-data")]
```

| Service | Image | Rôle | Port publié |
|---|---|---|---|
| `api` | construite depuis `./api` | Reçoit les requêtes, écrit en base et dans le stockage | 5000 |
| `db` | `postgres:17` | Données structurées (table `fichiers`) | aucun |
| `minio` | `cgr.dev/chainguard/minio` | Stockage objet compatible S3 (bucket `fichiers`) | 9001 (console) |

Les trois services partagent le réseau privé `tp3_default` créé par Compose. Seuls l'API (5000) et la console MinIO (9001) sont publiés vers l'hôte ; la base et l'API S3 de MinIO restent internes.

---

## Partie 0 : préparer la VM

**Objectif :** donner 3 Go de RAM à la VM `ubuntu-srv` (trois services tournent ensemble) et ajouter les redirections de ports de la console MinIO (9001) et de l'API (5000).

**PowerShell (hôte)**

```powershell
$env:Path += ";C:\Program Files\Oracle\VirtualBox"
VBoxManage controlvm ubuntu-srv acpipowerbutton
VBoxManage modifyvm ubuntu-srv --memory 3072
VBoxManage modifyvm ubuntu-srv --natpf1 "minio,tcp,127.0.0.1,9001,,9001"
VBoxManage modifyvm ubuntu-srv --natpf1 "api,tcp,127.0.0.1,5000,,5000"
VBoxManage startvm ubuntu-srv --type headless
ssh -p 2222 etudiant@127.0.0.1
```

**VM ubuntu-srv**

```bash
docker rm -f $(docker ps -aq) 2>/dev/null
mkdir -p ~/tp3 && cp -r ~/api ~/tp3/api && cd ~/tp3
docker pull postgres:17
docker pull cgr.dev/chainguard/minio:latest
```

| Vérification | Capture |
|---|---|
| Mémoire 3 072 Mo et redirections `minio` et `api` (`VBoxManage showvminfo ubuntu-srv`) | ![VM](captures/00_vm_preparee.png) |
| Images `postgres:17` et `chainguard/minio` téléchargées (`docker images`) | ![images](captures/00b_docker_images.png) |

---

## Partie 1 : décrire et lancer l'application

### 1.1 Le fichier `docker-compose.yml`

Le fichier décrit trois services, deux volumes nommés (`db-data`, `minio-data`), un healthcheck sur `db` et une dépendance `service_healthy` de `api` envers `db`. Il est dans le dépôt : [`docker-compose.yml`](docker-compose.yml) (version finale, avec les secrets sortis dans `.env`, voir la partie 4).

Vérification de la syntaxe : `docker compose config -q` (aucun message = fichier valide).

### 1.2 Lancement et observation

```bash
docker compose config -q
docker compose up -d --build
docker compose ps
docker compose logs --tail 5 minio
curl -s http://localhost:5000
```

**Sortie (`docker compose ps`)**

```text
NAME          IMAGE                             SERVICE   STATUS                   PORTS
tp3-api-1     tp3-api                           api       Up 22 seconds            0.0.0.0:5000->5000/tcp, [::]:5000->5000/tcp
tp3-db-1      postgres:17                       db        Up 59 seconds (healthy)  5432/tcp
tp3-minio-1   cgr.dev/chainguard/minio:latest   minio     Up 59 seconds            0.0.0.0:9001->9001/tcp, [::]:9001->9001/tcp
```

![config](captures/01b_config_q.png)
![compose ps](captures/01_compose_up_ps.png)

### 1.3 Réseau et résolution des noms

```bash
docker network ls | grep tp3
docker network inspect tp3_default --format '{{range .Containers}}{{.Name}} {{.IPv4Address}}{{"\n"}}{{end}}'
docker compose exec api python -c "import socket; print(socket.gethostbyname('db'), socket.gethostbyname('minio'))"
nc -zv localhost 5432
```

![réseau](captures/02_reseau_dns.png)
![nc](captures/03_nc_5432.png)

### 1.4 Base et console MinIO

```bash
docker compose exec db psql -U app -d app -c "SELECT version();"
```

Console MinIO dans le navigateur de l'hôte : <http://127.0.0.1:9001> (utilisateur `tp3admin`).

![psql](captures/04_psql_version.png)
![console MinIO](captures/05_console_minio.png)

### Réponses aux questions de la partie 1

**Q1. Quels sont les noms des trois conteneurs ? D'où vient le préfixe `tp3` ?**
`tp3-api-1`, `tp3-db-1` et `tp3-minio-1`. Compose les nomme `<projet>-<service>-<numéro>`. Le préfixe `tp3` est le **nom du projet Compose**, qui vaut par défaut le nom du dossier où se trouve `docker-compose.yml` (ici `~/tp3`). Le même préfixe sert au réseau (`tp3_default`) et aux volumes (`tp3_db-data`, `tp3_minio-data`). On pourrait le changer avec l'option `-p` ou la clé `name:` du fichier.

**Q2. Quelles adresses IP ont les trois services sur `tp3_default` ? À quelle adresse le nom `db` se résout-il depuis l'API ?**
Les trois conteneurs reçoivent une adresse du sous-réseau privé `172.18.0.0/16` : **`db` = 172.18.0.2**, **`minio` = 172.18.0.3**, **`api` = 172.18.0.4**. Depuis l'API, `gethostbyname('db')` renvoie **172.18.0.2** (et `gethostbyname('minio')` renvoie 172.18.0.3), soit l'adresse IP du conteneur `db`, celle qui apparaît dans `docker network inspect`. C'est le DNS interne de Docker (résolveur `127.0.0.11`) qui associe le nom de chaque service à l'IP de son conteneur. Les adresses peuvent changer à chaque recréation, d'où l'intérêt d'utiliser les **noms** (`db`, `minio`) dans la configuration, jamais les IP.

**Q3. Le port 5432 est-il joignable depuis la VM ? Pourquoi ? Est-ce un bon choix de sécurité ?**
Non : `nc -zv localhost 5432` échoue (`Connection refused`). Le service `db` n'a pas de ligne `ports:` dans le fichier Compose, donc Docker ne publie pas le port 5432 sur la VM. PostgreSQL n'est joignable que depuis le réseau `tp3_default`, c'est-à-dire par `api` (et par `docker compose exec`). C'est un **bon choix de sécurité** : on réduit la surface d'attaque, la base n'est pas exposée à l'extérieur et seul le service qui en a besoin peut l'atteindre. C'est le même principe que dans le cloud : la base est placée dans un **sous-réseau privé** (sans adresse publique, sans route directe depuis Internet), alors que seul le composant d'entrée (API, répartiteur de charge) est dans un sous-réseau public. Les groupes de sécurité complètent le dispositif en n'autorisant le port de la base que depuis le sous-réseau de l'application.

**Q4. À quoi servent le healthcheck de `db` et `service_healthy` ? Que pourrait-il se passer sans eux ?**
Le **healthcheck** exécute `pg_isready -U app -d app` toutes les 5 secondes (jusqu'à 10 échecs tolérés) : il indique si PostgreSQL **accepte réellement des connexions**. La condition `service_healthy` de `depends_on` fait attendre à Compose que `db` soit « healthy » avant de démarrer `api`. Sans eux, `depends_on` n'attend que le **démarrage** du conteneur : le processus existe, mais PostgreSQL est encore en train d'initialiser le volume, et l'API démarrerait trop tôt. Elle tenterait de se connecter, recevrait « connection refused » et pourrait s'arrêter en erreur.

---

## Partie 2 : vérifier la persistance

### 2.1 Données de test

```bash
docker compose exec db psql -U app -d app -c "CREATE TABLE test (msg TEXT); INSERT INTO test VALUES ('bonjour TP3');"
docker compose exec db psql -U app -d app -c "SELECT * FROM test;"
```

La table contient deux lignes `bonjour TP3`, car l'insertion a été lancée deux fois (la première commande `SELECT` ne s'était pas exécutée).

![table test](captures/06_table_test.png)

### 2.2 `docker compose down` (sans `-v`)

```bash
docker compose down
docker compose ps -a
docker volume ls | grep tp3
docker compose up -d
docker compose exec db psql -U app -d app -c "SELECT * FROM test;"
```

Les deux lignes `bonjour TP3` sont toujours là.

![down](captures/07_down_sans_v.png)

### 2.3 Où Docker range le volume

```bash
docker volume inspect tp3_db-data --format '{{.Mountpoint}}'
sudo du -sh $(docker volume inspect tp3_db-data --format '{{.Mountpoint}}')
docker system df -v | grep tp3
```

Le point de montage est `/var/lib/docker/volumes/tp3_db-data/_data`. La taille relevée avec `du -sh` est **47 Mo** ; `docker system df -v` indique 48,49 Mo pour `tp3_db-data` et 33,23 ko pour `tp3_minio-data`.

![volume](captures/08_volume_mountpoint.png)

### 2.4 `docker compose down -v`

```bash
docker compose down -v
docker compose up -d
docker compose exec db psql -U app -d app -c "SELECT * FROM test;"
```

Résultat : `ERROR: relation "test" does not exist`. La base a été recréée à vide.

![down -v](captures/09_down_v.png)

### Réponses aux questions de la partie 2

**Q1. Tableau : qu'arrive-t-il aux conteneurs, au réseau, aux volumes et à la ligne `bonjour TP3` ?**

| Élément | Après `docker compose down` | Après `docker compose down -v` |
|---|---|---|
| Conteneurs `api`, `db`, `minio` | supprimés | supprimés |
| Réseau `tp3_default` | supprimé | supprimé |
| Volumes `tp3_db-data`, `tp3_minio-data` | **conservés** | **supprimés** |
| Ligne `bonjour TP3` | **conservée** (retrouvée après `up -d`) | **perdue** (la table `test` n'existe plus) |
| Images (`postgres:17`, `tp3-api`, MinIO) | conservées | conservées |

Les conteneurs sont jetables, les volumes portent l'état. Après `down -v`, les fichiers du bucket MinIO sont aussi perdus : l'API recrée simplement un bucket vide au démarrage.

**Q2. Où se trouvent physiquement les données de PostgreSQL ? Quel est l'équivalent cloud d'un volume attaché à un serveur ?**
Dans le volume Docker `tp3_db-data`, soit le dossier `/var/lib/docker/volumes/tp3_db-data/_data` sur le disque de la VM (monté dans le conteneur sur `/var/lib/postgresql/data`). L'équivalent cloud est le **stockage bloc** : un disque réseau attaché à une machine virtuelle, qui survit à la suppression de la VM si on le conserve (Amazon EBS, Azure Managed Disks, Persistent Disk de Google Cloud). À ne pas confondre avec le **stockage objet** (S3, Azure Blob), qui joue ici le rôle de MinIO.

**Q3. Pourquoi ne faut-il jamais lancer `down -v` sur un serveur de production sans sauvegarde ?**
Parce que `-v` supprime les volumes, donc **toutes les données persistantes** (base et fichiers) de façon **définitive** : il n'y a ni corbeille ni commande pour annuler. Sans sauvegarde récente, la perte est irréversible. Une faute de frappe ou un mauvais dossier courant suffit. En production, on sauvegarde régulièrement, on teste la restauration, et on réserve `down -v` aux environnements de test.

---

## Partie 3 : brancher l'API sur la base et le stockage

La version 2.0 de l'API garde le **fichier** dans le bucket MinIO et sa **description** (nom, clé, taille, date) dans PostgreSQL. Elle crée la table et le bucket au démarrage (fonction `initialiser`, qui réessaie jusqu'à 30 fois). Code : [`api/app.py`](api/app.py), dépendances : [`api/requirements.txt`](api/requirements.txt) (`flask`, `psycopg[binary]`, `boto3`).

| Méthode et route | Rôle |
|---|---|
| `GET /` | Informations sur l'API (version 2.0, nom du binôme) |
| `GET /sante` | Vérifie la base et le stockage |
| `POST /fichiers` | Reçoit un fichier (champ `fichier`), l'écrit dans le bucket, enregistre sa clé en base |
| `GET /fichiers` | Liste les fichiers déposés, depuis la base |
| `GET /fichiers/<id>` | Renvoie le contenu du fichier, lu dans le bucket |

### 3.1 Reconstruire l'API et vérifier

```bash
docker compose up -d --build api
docker compose logs api | head -n 5
curl -s http://localhost:5000
curl -s http://localhost:5000/sante
```

```text
api-1  | Base et stockage prêts
{"binome":"TRA BI TRA Christian David (travail individuel)","message":"API fil rouge","version":"2.0"}
{"base":"ok","stockage":"ok"}
```

![sante](captures/10_api_sante.png)

### 3.2 Déposer, lister, télécharger

```bash
echo "Relevé de notes fictif" > releve.txt
curl -s -F "fichier=@releve.txt" http://localhost:5000/fichiers
curl -s -F "fichier=@/etc/hostname" http://localhost:5000/fichiers
curl -s http://localhost:5000/fichiers
curl -s http://localhost:5000/fichiers/1
curl -s -F "autre=@releve.txt" http://localhost:5000/fichiers      # erreur volontaire
```

```text
{"cle":"8ea2e77e218148568879cc1e8f135fcd-releve.txt","id":1,"nom":"releve.txt","taille":24}
{"cle":"5e4b67ced56f422b9023480b64d1e5fa-hostname","id":2,"nom":"hostname","taille":11}
[{"cle":"8ea2e77e218148568879cc1e8f135fcd-releve.txt","depose_le":"2026-11-30T01:41:06.117544","id":1,"nom":"releve.txt","taille":24},{"cle":"5e4b67ced56f422b9023480b64d1e5fa-hostname","depose_le":"2026-11-30T01:41:06.301733","id":2,"nom":"hostname","taille":11}]
Relevé de notes fictif
{"erreur":"champ 'fichier' manquant"}
```

L'erreur volontaire renvoie le code 400 et le message `champ 'fichier' manquant`.

![dépôt](captures/11_depot_fichiers.png)

### 3.3 Vérifier les deux côtés

```bash
docker compose exec db psql -U app -d app -c "SELECT id, nom, cle, taille FROM fichiers;"
```

![psql fichiers](captures/12_psql_fichiers.png)
![bucket MinIO](captures/13_console_minio_bucket.png)

### 3.4 Image déposée depuis Windows

**PowerShell (hôte)**

```powershell
curl.exe -F "fichier=@C:\Users\Dell\OneDrive\Bureau\projet d'aide\images\black.webp" http://127.0.0.1:5000/fichiers
```

```text
{"cle":"82122d3182914fb6843f44739311b0a1-black.webp","id":3,"nom":"black.webp","taille":36292}
```

![dépôt depuis Windows](captures/11b_depot_photo_windows.png)

Ouvert dans le navigateur, `http://127.0.0.1:5000/fichiers/3` **téléchargeait** le fichier au lieu d'afficher l'image : `curl.exe` n'avait pas indiqué le type du fichier, et l'API le renvoyait donc en `application/octet-stream`. J'ai redéposé l'image en précisant son type (`;type=image/webp`) :

```powershell
curl.exe -F "fichier=@C:\Users\Dell\OneDrive\Bureau\projet d'aide\images\black.webp;type=image/webp" http://127.0.0.1:5000/fichiers
```

Elle reçoit alors l'identifiant 4. Ouverte sur <http://127.0.0.1:5000/fichiers/4>, la photo s'affiche, servie par l'API depuis le bucket.

![photo](captures/14_photo_navigateur.png)
![aperçu dans MinIO](captures/13b_apercu_minio.png)

### Réponses aux questions de la partie 3

**Q1. Pourquoi ajouter un identifiant aléatoire (`uuid4`) devant le nom du fichier pour construire la clé ? Que se passerait-il si deux étudiants déposaient chacun un `photo.jpg` ?**
Dans un stockage objet, la **clé identifie l'objet de façon unique** dans le bucket, et écrire une clé qui existe déjà **remplace** l'objet sans avertissement. Le préfixe `uuid4` rend la clé unique, même quand le nom d'origine est identique ; le nom d'origine reste conservé dans la colonne `nom` de la base. Sans lui, le second `photo.jpg` écraserait le premier : les deux lignes de la base pointeraient vers la même clé, et les deux étudiants récupéreraient la photo du dernier arrivé. Le préfixe évite aussi de deviner une clé à partir d'un nom de fichier.

**Q2. Que trouve-t-on dans PostgreSQL et dans MinIO pour un même fichier ? Pourquoi ne pas stocker le fichier dans la base ?**
- **PostgreSQL** : la **description** (métadonnées) : `id`, `nom` d'origine, `cle`, `taille`, `depose_le`.
- **MinIO** : le **contenu** du fichier (les octets), rangé dans le bucket `fichiers` sous la clé enregistrée en base.

Mettre les fichiers dans la base serait un mauvais choix : une base relationnelle est conçue pour des données structurées et des requêtes, pas pour de gros binaires. Ils alourdiraient les tables, la mémoire, les sauvegardes et les temps de réplication, et la base coûte plus cher à agrandir qu'un stockage objet, qui est peu coûteux, quasi illimité, conçu pour les gros fichiers, et accessible par HTTP (liens temporaires, CDN). Chaque brique fait ce qu'elle fait de mieux.

**Q3. Quelles lignes changer dans le code pour utiliser Amazon S3 à la place de MinIO ? Et dans le fichier Compose ?**
- **Code :** presque rien. L'API parle déjà l'API S3 via `boto3`. Il faut seulement que le client n'impose plus d'adresse : supprimer (ou rendre facultatif) `endpoint_url=os.environ["S3_ENDPOINT"]`, qui pointe sur MinIO, de sorte que `boto3` utilise les adresses d'AWS, et mettre la vraie région dans `region_name` (par exemple `eu-west-3`) au lieu de `us-east-1`.
- **Compose :** supprimer le service `minio` et le volume `minio-data`, retirer `minio` de `depends_on`, supprimer `S3_ENDPOINT`, remplacer `S3_ACCESS_KEY` et `S3_SECRET_KEY` par des identifiants AWS (idéalement un rôle IAM plutôt que des clés statiques) et donner à `S3_BUCKET` le nom d'un vrai bucket S3 (un nom unique au monde).

C'est tout l'intérêt de l'abstraction : l'application ne change pas, seule la configuration change.

**Q4. L'API attend la base et le stockage au démarrage (`initialiser`). Pourquoi est-ce nécessaire même avec `depends_on` ?**
Parce que `depends_on` ne garantit que l'ordre de **démarrage** et, au mieux, l'état « healthy » d'un seul service. Ici, `minio` n'a pas de healthcheck : la condition `service_started` signifie que le processus est lancé, pas que MinIO accepte déjà des requêtes S3. Et même pour `db`, la base peut redémarrer ou devenir indisponible plus tard. Une application robuste **ne suppose pas** que ses dépendances sont prêtes : elle réessaie. D'ailleurs, dans le cloud (services managés séparés), il n'existe plus de `depends_on` : l'application doit tolérer l'indisponibilité temporaire de ses dépendances.

---

## Partie 4 : sortir les secrets et nettoyer

Les mots de passe écrits dans `docker-compose.yml` finiraient sur GitHub avec le dépôt. On les déplace dans un fichier `.env`, lu automatiquement par Compose et **jamais versionné**.

```bash
cat > .env <<'EOT'
POSTGRES_PASSWORD=app_mdp
MINIO_ROOT_PASSWORD=tp3-secret-123
EOT
chmod 600 .env
echo ".env" >> .gitignore
```

Dans `docker-compose.yml`, `app_mdp` devient `${POSTGRES_PASSWORD}` (dans `db` et dans `DATABASE_URL`) et `tp3-secret-123` devient `${MINIO_ROOT_PASSWORD}` (dans `minio` et dans `S3_SECRET_KEY`). Les **valeurs sont restées identiques** : PostgreSQL ne lit `POSTGRES_PASSWORD` qu'à la première création du volume.

```bash
grep -n 'PASSWORD\|SECRET\|DATABASE_URL' docker-compose.yml
docker compose config | grep -n 'PASSWORD\|SECRET'
docker compose up -d && curl -s http://localhost:5000/sante
docker compose down
docker volume ls | grep tp3
```

![secrets](captures/15_env_et_config.png)
![sante après .env](captures/16_sante_apres_env.png)
![down final](captures/17_down_volumes_gardes.png)

Le `docker compose down` final garde les volumes `tp3_db-data` et `tp3_minio-data` pour la séance 6. Le dépôt contient `docker-compose.yml`, `.gitignore`, `api/` et `.env.example` (modèle sans secret), mais **pas** `.env`.

### Réponses aux questions de la partie 4

**Q1. Que montre `docker compose config` à la place de `${POSTGRES_PASSWORD}` ? Le secret a-t-il disparu de la machine ou seulement du dépôt Git ?**
`docker compose config` affiche le fichier **après substitution** : à la place de `${POSTGRES_PASSWORD}` on lit la **valeur en clair** (`app_mdp`). Le secret n'a donc pas disparu de la machine : il est toujours dans le fichier `.env` (protégé par `chmod 600`), dans les variables d'environnement des conteneurs (visibles avec `docker inspect` ou `docker compose exec db env`) et dans la sortie de `config`. Il a seulement quitté **le fichier versionné**, donc le dépôt Git. Attention : un secret déjà validé (`git commit`) reste dans l'historique même si on le supprime ensuite ; il faut donc créer le `.env` **avant** le premier commit.

**Q2. Deux solutions plus sûres qu'un fichier `.env` pour gérer des secrets dans le cloud ?**
1. Un **gestionnaire de secrets managé** : AWS Secrets Manager (ou SSM Parameter Store), Azure Key Vault, Google Secret Manager. Les secrets y sont chiffrés, l'accès est contrôlé et journalisé, et ils peuvent être renouvelés automatiquement.
2. Une **identité gérée pour le service** : rôle IAM (AWS) ou identité managée (Azure) attribué à la machine ou au conteneur, ce qui permet d'accéder à S3 ou à la base **sans aucun mot de passe stocké**. (Autre option : HashiCorp Vault.)

---

## Difficultés rencontrées

| Symptôme | Cause | Solution appliquée |
|---|---|---|
| `ssh: connect to host 127.0.0.1 port 2222: Connection refused`, puis `kex_exchange_identification: Connection reset` | La VM `ubuntu-srv` était éteinte, puis encore en train de démarrer | `VBoxManage startvm ubuntu-srv --type headless`, puis attendre que la VM ait fini de démarrer avant de relancer `ssh` |
| `The machine 'ubuntu-srv' is already locked for a session` en ajoutant la règle `minio` | La VM n'était pas encore complètement libérée après l'arrêt | Relancer la commande une fois la VM éteinte : la règle a été ajoutée |
| Disque de la VM plein à 88 % (11 Go) | Le volume logique n'occupait que la moitié du disque virtuel de 25 Go | `sudo lvextend -r -l +100%FREE /dev/ubuntu-vg/ubuntu-lv` : la VM est passée à 23 Go (44 % utilisés), sans l'éteindre |
| Le conteneur `db` ne démarrait pas | Le fichier `.env` n'existait pas : `POSTGRES_PASSWORD` et `MINIO_ROOT_PASSWORD` étaient vides | `cp .env.example .env && chmod 600 .env` avant `docker compose up -d` |
| La commande `SELECT` n'affichait rien après deux commandes collées ensemble | Le terminal n'avait pas fini la première commande : la seconde a été saisie à moitié | Taper les commandes une par une |
| `curl: (26) Failed to open/read local data from file/application` | La photo n'était pas dans `Pictures` : le chemin était incorrect (dossier OneDrive) | Retrouver le fichier avec `Get-ChildItem -Recurse -Filter "black.webp"`, puis utiliser son chemin complet |
| Le navigateur téléchargeait l'image au lieu de l'afficher | Type du fichier non précisé à l'envoi : renvoyé en `application/octet-stream` | Redépôt avec `;type=image/webp` (la photo affichée a alors l'identifiant 4) |

---

## Conclusion

Le TP a permis d'assembler une application de trois services (API, base PostgreSQL, stockage objet compatible S3) décrite dans un seul fichier Compose. On y retient : le réseau privé créé par Compose et la résolution des noms de services ; la **séparation entre conteneurs jetables et volumes persistants** ; la répartition des rôles entre base (métadonnées) et stockage objet (fichiers) ; et la sortie des secrets du dépôt. Chaque brique a un équivalent managé dans le cloud (base managée, S3 ou Azure Blob, gestionnaire de secrets), ce qui prépare la séance 7.
