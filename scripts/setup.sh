#!/usr/bin/env sh
# Instalación en un comando (Linux/macOS/Git Bash). Requiere Docker en ejecución.
# Uso:  sh scripts/setup.sh [correo-admin] [clave-admin-12+]
set -e
cd "$(dirname "$0")/.."
ADMIN_EMAIL="${1:-admin@minimarket.local}"
ADMIN_PASSWORD="${2:-}"

secret() { if command -v openssl >/dev/null 2>&1; then openssl rand -hex "$1"; else head -c "$1" /dev/urandom | od -An -tx1 | tr -d ' \n'; fi; }

command -v docker >/dev/null 2>&1 || { echo "Docker no está instalado: https://docs.docker.com/get-docker/"; exit 1; }
docker info >/dev/null 2>&1 || { echo "Docker no está en ejecución. Inícialo y vuelve a intentar."; exit 1; }

if [ ! -f .env ]; then
  printf 'JWT_SECRET=%s\nPOSTGRES_PASSWORD=%s\nCORS_ORIGIN=http://localhost\n' "$(secret 48)" "$(secret 16)" > .env
  echo "Se creó .env con claves aleatorias (no se sube a GitHub)."
else
  echo "Se usa el .env existente."
fi

echo "Construyendo y levantando los servicios (la primera vez tarda unos minutos)..."
docker compose up -d --build

echo "Esperando a que el backend esté listo..."
i=0
until curl -fsS http://localhost:3000/health >/dev/null 2>&1; do
  i=$((i+1)); [ "$i" -gt 60 ] && { docker compose logs backend --tail 30; echo "El backend no respondió a tiempo."; exit 1; }
  sleep 3
done

GENERATED=0
if [ "${#ADMIN_PASSWORD}" -lt 12 ]; then ADMIN_PASSWORD="$(secret 8)Aa1"; GENERATED=1; fi
docker compose exec -T -e SEED_ADMIN_EMAIL="$ADMIN_EMAIL" -e SEED_ADMIN_NAME="Administrador" -e SEED_ADMIN_PASSWORD="$ADMIN_PASSWORD" backend node prisma/seed.cjs

echo ""
echo "Listo. Abre http://localhost"
echo "Administrador: $ADMIN_EMAIL"
[ "$GENERATED" = 1 ] && echo "Clave generada: $ADMIN_PASSWORD   (guárdala; no se vuelve a mostrar)"
echo "API: http://localhost:3000/api/docs"
