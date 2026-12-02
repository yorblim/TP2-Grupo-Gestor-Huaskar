<#
  Instalación en un comando (Windows). Requiere Docker Desktop abierto.
  Uso:   powershell -ExecutionPolicy Bypass -File scripts/setup.ps1
  Por defecto crea 3 cuentas de DEMOSTRACIÓN (administrador, cajero y almacén) con contraseñas públicas.
  Opcional: -AdminEmail correo@tienda.pe -AdminPassword "clave-de-12+-caracteres"  (crea además ese administrador)
  Opcional: -SinCuentasDemo  (no crea las cuentas de demostración; crea solo un administrador con clave aleatoria)
#>
param(
  [string]$AdminEmail = "",
  [string]$AdminPassword = "",
  [switch]$SinCuentasDemo
)
$ErrorActionPreference = "Stop"
Set-Location (Join-Path $PSScriptRoot "..")

function New-Secret([int]$bytes) {
  $b = New-Object byte[] $bytes
  [System.Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b)
  -join ($b | ForEach-Object { $_.ToString("x2") })
}

if (-not (Get-Command docker -ErrorAction SilentlyContinue)) { throw "Docker no está instalado. Instala Docker Desktop: https://www.docker.com/products/docker-desktop" }
docker info *> $null
if ($LASTEXITCODE -ne 0) { throw "Docker Desktop no está en ejecución. Ábrelo, espera a que diga 'Running' y vuelve a ejecutar este script." }

if (-not (Test-Path ".env")) {
  $envText = @"
JWT_SECRET=$(New-Secret 48)
POSTGRES_PASSWORD=$(New-Secret 16)
CORS_ORIGIN=http://localhost
"@
  [System.IO.File]::WriteAllText((Join-Path (Get-Location) ".env"), $envText, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "Se creó .env con claves aleatorias (no se sube a GitHub)."
} else {
  Write-Host "Se usa el .env existente."
}

Write-Host "Construyendo y levantando los servicios (la primera vez tarda unos minutos)..."
docker compose up -d --build
if ($LASTEXITCODE -ne 0) { throw "docker compose falló. Si el puerto 80, 3000 o 55432 está ocupado, ciérralo o define POSTGRES_HOST_PORT en .env (por defecto 55432)." }

Write-Host "Esperando a que el backend esté listo..."
$ok = $false
for ($i = 0; $i -lt 60; $i++) {
  try { if ((Invoke-WebRequest -UseBasicParsing -Uri "http://localhost:3000/health" -TimeoutSec 3).StatusCode -eq 200) { $ok = $true; break } } catch {}
  Start-Sleep -Seconds 3
}
if (-not $ok) { docker compose logs backend --tail 30; throw "El backend no respondió a tiempo." }

if (-not $SinCuentasDemo) {
  docker compose exec -T -e DEMO_USERS=1 backend node prisma/seed-demo-users.cjs
}

$generated = $false
if ($SinCuentasDemo -or $AdminEmail -ne "") {
  if ($AdminEmail -eq "") { $AdminEmail = "admin@minimarket.local" }
  if ($AdminPassword.Length -lt 12) { $AdminPassword = (New-Secret 8) + "Aa1"; $generated = $true }
  docker compose exec -T -e "SEED_ADMIN_EMAIL=$AdminEmail" -e "SEED_ADMIN_NAME=Administrador" -e "SEED_ADMIN_PASSWORD=$AdminPassword" backend node prisma/seed.cjs
}

Write-Host ""
Write-Host "Listo. Abre http://localhost"
if (-not $SinCuentasDemo) {
  Write-Host ""
  Write-Host "Cuentas de DEMOSTRACIÓN (contraseñas públicas; cámbialas o elimínalas antes de usar datos reales):"
  Write-Host "  Administrador: admin@huaskar.com    Admin-Huaskar-2026"
  Write-Host "  Cajero:        cajero@huaskar.com   Cajero-Huaskar-2026"
  Write-Host "  Almacén:       almacen@huaskar.com  Almacen-Huaskar-2026"
}
if ($SinCuentasDemo -or $AdminEmail -ne "") {
  Write-Host ""
  Write-Host "Administrador propio: $AdminEmail"
  if ($generated) { Write-Host "Clave generada: $AdminPassword   (guárdala; no se vuelve a mostrar)" }
}
Write-Host "API: http://localhost:3000/api/docs"
