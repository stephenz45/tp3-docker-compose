# Checklist : captures à prendre (dossier `captures/`)

Nommer les fichiers exactement ainsi, ils sont déjà référencés dans `TP3.md`.
Astuce : lancer `./scripts/tp3_commandes.sh partieN` dans la VM pour avoir des sorties propres à capturer.

| Fichier | Ce qu'il doit montrer |
|---|---|
| `00_vm_preparee.png` | `VBoxManage showvminfo ubuntu-srv` : 3072 Mo et règles `minio` (9001) et `api` (5000) |
| `00b_docker_images.png` | `docker images` avec `postgres:17` et `cgr.dev/chainguard/minio` |
| `01_compose_up_ps.png` | `docker compose config -q`, `up -d --build`, `ps` (db « healthy ») |
| `02_reseau_dns.png` | `network ls`, `network inspect` (IP) et `gethostbyname('db'), ('minio')` |
| `03_nc_5432.png` | `nc -zv localhost 5432` : échec |
| `04_psql_version.png` | `SELECT version();` |
| `05_console_minio.png` | Console MinIO ouverte dans le navigateur (connecté) |
| `06_table_test.png` | Création de `test` et `SELECT` : `bonjour TP3` |
| `07_down_sans_v.png` | `down`, `ps -a`, `volume ls`, `up -d`, ligne retrouvée |
| `08_volume_mountpoint.png` | `volume inspect`, `du -sh`, `system df -v` |
| `09_down_v.png` | `down -v`, `up -d`, erreur `relation "test" does not exist` |
| `10_api_sante.png` | logs « Base et stockage prêts », `/` et `/sante` |
| `11_depot_fichiers.png` | Les `curl` de dépôt, liste, lecture, erreur volontaire |
| `12_psql_fichiers.png` | `SELECT id, nom, cle, taille FROM fichiers;` |
| `13_console_minio_bucket.png` | Bucket `fichiers` avec les objets (clés uuid) |
| `14_photo_navigateur.png` | `http://127.0.0.1:5000/fichiers/3` : la photo affichée |
| `15_env_et_config.png` | `ls -l .env`, `grep` du compose, `docker compose config` avec valeurs |
| `16_sante_apres_env.png` | `up -d` puis `/sante` : ok |
| `17_down_volumes_gardes.png` | `down` puis `volume ls` : volumes `tp3_*` toujours là |

## Avant de pousser sur GitHub

- [ ] `.env` n'est **pas** dans le dépôt (`git status`, `git ls-files | grep env` ne doit montrer que `.env.example`)
- [ ] Les IP, tailles (`du -sh`) et « Difficultés rencontrées » de `TP3.md` sont remplacées par vos vraies valeurs
- [ ] Le lien de la vidéo est collé dans `README.md` et `TP3.md`
- [ ] Les 19 captures sont dans `captures/`
