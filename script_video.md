# Plan de montage de la vidéo : TP 3 Docker Compose

Ordre du montage, clip par clip : 4 clips « ep », 5 clips « part » et le README au début et à la fin. Chaque clip commence directement par sa première commande. Les phrases sont des idées à reformuler avec ses propres mots.

Ordre : README (début), ep1, ep2, ep3, ep4, part1, part1-1, part2, part3, part4, README (fin).

## README (début), environ 1 min 30

- Présentation : « Bonjour, je m'appelle TRA BI TRA Christian David, étudiant en Licence 3. Je présente le TP 3 d'Introduction au Cloud : une application multi-services avec Docker Compose. Une application réelle ne tient pas dans un seul conteneur : j'assemble une API Flask, une base PostgreSQL et un stockage objet MinIO, compatible S3. »
- Schéma d'architecture : « Compose crée un réseau privé. Seuls l'API, sur le port 5000, et la console MinIO, sur le port 9001, sont accessibles depuis Windows. La base reste interne. »

## ep1 · Partie 0

- `VBoxManage showvminfo ubuntu-srv | Select-String "Memory size|Rule"` : 3 Go de mémoire, redirections api 5000, minio 9001, ssh 2222.

## ep2 · Partie 1 : lancer les services

- `docker compose config -q` : vérifie la syntaxe du fichier Compose ; aucun message, il est valide.
- `docker compose up -d --build` : construit l'image de l'API et lance les trois services.
- `docker compose ps` : les trois services tournent, la base est « healthy ».

## ep3 · Partie 1 : le réseau

- `docker network ls | grep tp3` : Compose a créé le réseau tp3_default.
- `docker network inspect tp3_default ...` : db 172.18.0.2, minio 172.18.0.3, api 172.18.0.4.
- `docker compose exec api python -c "import socket; ..."` : db et minio se retrouvent par leur nom (DNS interne de Compose).
- `nc -zv localhost 5432` : port refusé depuis la VM, la base n'est pas publiée.

## ep4 · Partie 1 : PostgreSQL et console MinIO

- `docker compose exec db psql -U app -d app -c "SELECT version();"` : PostgreSQL 17 répond depuis le conteneur db.
- Page MinIO, http://127.0.0.1:9001 : connexion avec l'utilisateur tp3admin.
- `grep MINIO_ROOT_PASSWORD .env` : retrouver le mot de passe en cas d'oubli. Cette commande l'affiche en clair : à flouter ou à couper au montage.

## part1 · Partie 2 : la persistance

- `CREATE TABLE ... INSERT ...` : création de la table « test » et d'une ligne.
- `SELECT * FROM test;` : la ligne est là.
- `docker compose down` : conteneurs et réseau supprimés.
- `docker compose ps -a` : aucun conteneur.
- `docker volume ls | grep tp3` : les deux volumes existent toujours.
- `docker compose up -d` : relance.
- `SELECT * FROM test;` : la ligne est toujours là, les données sont dans le volume.
- `docker volume inspect ...` : emplacement du volume dans /var/lib/docker/volumes.
- `sudo du -sh ...` : 47 Mo.
- `docker system df -v | grep tp3` : taille des deux volumes.
- Console MinIO, bucket `fichiers`, Actualiser : le bucket existe, créé par l'API au démarrage.

## part1-1 · Partie 2 : down -v

- `docker compose down -v` : les volumes sont supprimés aussi.
- `docker compose up -d` : tout est recréé à neuf.
- `docker compose exec db psql -U app -d app -c "SELECT * FROM test;"` : « relation test does not exist ». Le conteneur est jetable ; ce qui porte les données, c'est le volume.

## part2 · Partie 3 : l'API

- `curl -s http://localhost:5000` : version 2.0 de l'API.
- `curl -s http://localhost:5000/sante` : base et stockage « ok ».
- `echo "Relevé de notes fictif" > releve.txt` : fichier de test.
- `curl -s -F "fichier=@releve.txt" ...` : dépôt ; identifiant, clé préfixée d'un uuid, taille.
- `curl -s -F "fichier=@/etc/hostname" ...` : deuxième fichier.
- `curl -s http://localhost:5000/fichiers` : liste, depuis PostgreSQL.
- `curl -s http://localhost:5000/fichiers/1` : lecture, depuis MinIO.
- `curl -s -F "autre=@releve.txt" ...` : erreur claire si le champ « fichier » manque.
- `SELECT id, nom, cle, taille FROM fichiers;` : le nom, la clé et la taille sont dans PostgreSQL, le contenu dans MinIO sous la même clé.

## part3 · Partie 3 : la photo depuis Windows

- `curl.exe -F "fichier=@...black.webp;type=image/webp" http://127.0.0.1:5000/fichiers` : envoi d'une photo en précisant son type.
- Navigateur, `127.0.0.1:5000/fichiers/<identifiant>` : l'API lit la photo dans le bucket et la renvoie (identifiant affiché par curl.exe).

## part4 · Partie 4 : les secrets

- `ls -l .env` : mots de passe dans .env, lisible par soi seul.
- `cat .gitignore` : .env n'est pas versionné.
- `grep -n 'PASSWORD\|SECRET\|DATABASE_URL' docker-compose.yml` : seulement des références.
- `docker compose config | grep -n 'PASSWORD\|SECRET'` : les vraies valeurs ; le secret a quitté le dépôt, pas la machine.
- `docker compose up -d` puis `curl -s http://localhost:5000/sante` : tout fonctionne.
- `docker compose down` puis `docker volume ls | grep tp3` : arrêt en gardant les volumes.

## README (fin), environ 30 s

« J'ai retenu la séparation entre conteneurs jetables et volumes persistants, la répartition entre base et stockage objet, et la sortie des secrets du dépôt. Chaque brique a son équivalent managé dans le cloud, ce qui prépare la séance 7. Le compte rendu et le code sont sur mon dépôt GitHub. Merci. »

## Durée

Environ 9 à 10 minutes. Pour raccourcir, couper `system df -v` dans part1.
