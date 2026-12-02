<p align="center">
  <img src="assets/logo-ufhb.jpg" alt="Université Félix Houphouët-Boigny" width="130">
</p>

# TP 3 : application multi-services avec Docker Compose

**Introduction au Cloud Computing** · L3 SI, RIST & BDGL · Séance 4

| | |
|---|---|
| **Étudiant** | TRA BI TRA Christian David (travail individuel) |
| **Date limite** | vendredi 27 novembre 2026 |

🎥 **Vidéo de présentation :** collez ici votre lien

Une API Flask, une base PostgreSQL et un stockage objet MinIO (compatible S3) sont décrits dans un seul fichier Compose et tournent sur la VM `ubuntu-srv`. Le compte rendu complet, avec les commandes, les captures et les réponses aux questions, est dans [`TP3.md`](TP3.md).

## Architecture

```mermaid
flowchart LR
    U["Client"] -->|5000| API["api (Flask)"]
    U -->|"9001 console"| M
    API -->|SQL| DB[("db : postgres:17")]
    API -->|"API S3"| M[("minio : bucket fichiers")]
```

## Contenu du dépôt

| Fichier | Rôle |
|---|---|
| [`TP3.md`](TP3.md) | Compte rendu (parties 0 à 4, questions) |
| [`docker-compose.yml`](docker-compose.yml) | Les trois services, deux volumes, secrets lus dans `.env` |
| [`api/`](api) | API Flask 2.0 (`app.py`, `Dockerfile`, `requirements.txt`) |
| [`.env.example`](.env.example) | Modèle du fichier `.env` (le vrai `.env` n'est pas versionné) |
| [`scripts/tp3_commandes.sh`](scripts/tp3_commandes.sh) | Rejoue les commandes de chaque partie et garde les sorties |
| [`captures/`](captures) | Captures d'écran citées dans le compte rendu |
| [`docs/`](docs) | Liste des captures à faire, texte de la vidéo |
| `TP3_Presentation.pptx` | Présentation détaillée du TP, avec les captures comme preuves |
| `TP3_Presentation_Video.pptx` | Version pour la vidéo, avec les notes de narration |

## Lancer le projet

```bash
git clone <url-du-depot> tp3 && cd tp3
cp .env.example .env && chmod 600 .env     # puis ajuster les mots de passe
docker compose up -d --build
curl -s http://localhost:5000/sante         # {"base":"ok","stockage":"ok"}
```

| Route | Rôle |
|---|---|
| `GET /` | Informations sur l'API (version 2.0) |
| `GET /sante` | Vérifie la base et le stockage |
| `POST /fichiers` | Dépose un fichier (champ `fichier`) |
| `GET /fichiers` | Liste les fichiers (depuis PostgreSQL) |
| `GET /fichiers/<id>` | Renvoie le fichier (depuis MinIO) |

Console MinIO : <http://127.0.0.1:9001>. Arrêt en gardant les données : `docker compose down` (`-v` supprime aussi les volumes).
