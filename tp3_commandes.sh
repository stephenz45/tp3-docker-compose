#!/usr/bin/env bash
# Rejoue les commandes du TP 3 par partie et garde la sortie dans ~/tp3/logs/
# pour copier-coller dans TP3.md. À lancer dans la VM, depuis ~/tp3.
#   ./scripts/tp3_commandes.sh partie1 | partie2 | partie3 | partie4
# Les captures d'écran restent à prendre à la main (liste dans docs/checklist.md).
set -u
cd "$(dirname "$0")/.." || exit 1
mkdir -p logs
P="${1:-}"

run() { echo; echo "\$ $*"; "$@" 2>&1; }
sh_() { echo; echo "\$ $1"; bash -c "$1" 2>&1; }

partie1() {
  run docker compose config -q
  run docker compose up -d --build
  sleep 15
  run docker compose ps
  run docker compose logs --tail 5 minio
  sh_ "curl -s http://localhost:5000"
  sh_ "docker network ls | grep tp3"
  sh_ "docker network inspect tp3_default --format '{{range .Containers}}{{.Name}} {{.IPv4Address}}{{\"\\n\"}}{{end}}'"
  run docker compose exec api python -c "import socket; print(socket.gethostbyname('db'), socket.gethostbyname('minio'))"
  sh_ "nc -zv localhost 5432; echo \"code retour nc = \$?\""
  run docker compose exec db psql -U app -d app -c "SELECT version();"
}

partie2() {
  run docker compose exec db psql -U app -d app -c "CREATE TABLE IF NOT EXISTS test (msg TEXT); INSERT INTO test VALUES ('bonjour TP3');"
  run docker compose exec db psql -U app -d app -c "SELECT * FROM test;"
  echo; echo "===== docker compose down (sans -v) ====="
  run docker compose down
  run docker compose ps -a
  sh_ "docker volume ls | grep tp3"
  run docker compose up -d
  sleep 15
  run docker compose exec db psql -U app -d app -c "SELECT * FROM test;"
  sh_ "docker volume inspect tp3_db-data --format '{{.Mountpoint}}'"
  sh_ "sudo du -sh \$(docker volume inspect tp3_db-data --format '{{.Mountpoint}}')"
  sh_ "docker system df -v | grep tp3"
  echo; echo "===== docker compose down -v (efface les données) ====="
  run docker compose down -v
  sh_ "docker volume ls | grep tp3 || echo '(aucun volume tp3)'"
  run docker compose up -d
  sleep 20
  run docker compose exec db psql -U app -d app -c "SELECT * FROM test;"
}

partie3() {
  run docker compose up -d --build api
  sleep 10
  sh_ "docker compose logs api | head -n 5"
  sh_ "curl -s http://localhost:5000"
  sh_ "curl -s http://localhost:5000/sante"
  echo "Relevé de notes fictif" > releve.txt
  sh_ "curl -s -F 'fichier=@releve.txt' http://localhost:5000/fichiers"
  sh_ "curl -s -F 'fichier=@/etc/hostname' http://localhost:5000/fichiers"
  sh_ "curl -s http://localhost:5000/fichiers"
  sh_ "curl -s http://localhost:5000/fichiers/1"
  sh_ "curl -s -F 'autre=@releve.txt' http://localhost:5000/fichiers"
  run docker compose exec db psql -U app -d app -c "SELECT id, nom, cle, taille FROM fichiers;"
  echo; echo ">>> Depuis PowerShell (hôte) : curl.exe -F \"fichier=@C:\\Users\\\$env:USERNAME\\Pictures\\photo.jpg\" http://127.0.0.1:5000/fichiers"
}

partie4() {
  [ -f .env ] || { cp .env.example .env; chmod 600 .env; echo ".env créé depuis .env.example"; }
  sh_ "ls -l .env; cat .gitignore"
  sh_ "grep -n 'PASSWORD\\|SECRET\\|DATABASE_URL' docker-compose.yml"
  sh_ "docker compose config | grep -n 'PASSWORD\\|SECRET'"
  sh_ "docker compose up -d && sleep 10 && curl -s http://localhost:5000/sante"
  run docker compose down
  sh_ "docker volume ls | grep tp3"
}

case "$P" in
  partie1|partie2|partie3|partie4) "$P" | tee "logs/$P.log" ;;
  *) echo "usage: $0 partie1|partie2|partie3|partie4"; exit 1 ;;
esac
