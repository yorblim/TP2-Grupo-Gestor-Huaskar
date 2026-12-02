#!/usr/bin/env sh
# Instalación en un comando (Linux/macOS/Git Bash). Requiere Docker en ejecución.
# Por defecto crea 3 cuentas de DEMOSTRACIÓN (administrador, cajero y almacén) con contraseñas públicas.
# Uso:  sh scripts/setup.sh [correo-admin] [clave-admin-12+]   (crea además ese administrador)
#       sh scripts/setup.sh --sin-demo                         (solo un administrador con clave aleatoria)
set -e
cd "$(dirname "$0")/.."
NO_DEMO=0
if [ "$1" = "--sin-demo" ]; then NO_DEMO=1; shift; fi
ADMIN_EMAIL="${1:-}"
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

if [ "$NO_DEMO" = 0 ]; then
  docker compose exec -T -e DEMO_USERS=1 backend node prisma/seed-demo-users.cjs
fi

GENERATED=0
if [ "$NO_DEMO" = 1 ] || [ -n "$ADMIN_EMAIL" ]; then
  [ -z "$ADMIN_EMAIL" ] && ADMIN_EMAIL="admin@minimarket.local"
  if [ "${#ADMIN_PASSWORD}" -lt 12 ]; then ADMIN_PASSWORD="$(secret 8)Aa1"; GENERATED=1; fi
  docker compose exec -T -e SEED_ADMIN_EMAIL="$ADMIN_EMAIL" -e SEED_ADMIN_NAME="Administrador" -e SEED_ADMIN_PASSWORD="$ADMIN_PASSWORD" backend node prisma/seed.cjs
fi

echo ""
echo "Listo. Abre http://localhost"
if [ "$NO_DEMO" = 0 ]; then
  echo ""
  echo "Cuentas de DEMOSTRACIÓN (contraseñas públicas; cámbialas o elimínalas antes de usar datos reales):"
  echo "  Administrador: admin@huaskar.com    Admin-Huaskar-2026"
  echo "  Cajero:        cajero@huaskar.com   Cajero-Huaskar-2026"
  echo "  Almacén:       almacen@huaskar.com  Almacen-Huaskar-2026"
fi
if [ "$NO_DEMO" = 1 ] || [ -n "$ADMIN_EMAIL" ]; then
  echo ""
  echo "Administrador propio: $ADMIN_EMAIL"
  [ "$GENERATED" = 1 ] && echo "Clave generada: $ADMIN_PASSWORD   (guárdala; no se vuelve a mostrar)"
fi
echo "API: http://localhost:3000/api/docs"
