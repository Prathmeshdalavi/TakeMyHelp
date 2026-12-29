# Copies the Docker data made before the rebrand into the TakeMyHelp volumes:
#   helper_app_pgdata  -> takemyhelp_pgdata
#   helper_app_uploads -> takemyhelp_uploads
# The old volumes are only read and are never removed, so going back is COMPOSE_PROJECT_NAME=helper_app
# with the old DB_USERNAME and DB_PASSWORD in .env. Each old volume is also saved to a tar file first.
#
#   .\scripts\migrate-docker-volumes.ps1 -BackupDir D:\Helper_App_data\backups
#
# Docker Desktop keeps volumes on the C: drive, and the copy needs about as much free space again.
# Afterwards the database inside the copy still has the old role: see "Docker data" in
# docs\local-setup.md for renaming it.
param(
  [string]$BackupDir = (Join-Path $PSScriptRoot "..\backups"),
  [string]$Image = "postgres:16-alpine"
)
$ErrorActionPreference = "Stop"
function Invoke-Docker {
  $out = & docker @args
  if ($LASTEXITCODE -ne 0) { throw "docker $($args -join ' ') failed" }
  return $out
}

$volumes = @(Invoke-Docker volume ls -q)
New-Item -ItemType Directory -Force $BackupDir | Out-Null
$BackupDir = (Resolve-Path $BackupDir).Path
$stamp = Get-Date -Format "yyyyMMdd-HHmmss"

foreach ($name in "pgdata", "uploads") {
  $old = "helper_app_$name"
  $new = "takemyhelp_$name"
  if ($volumes -notcontains $old) { Write-Host "$old does not exist, skipped."; continue }
  if ($volumes -contains $new) { throw "Stopping: $new already exists. Nothing in it was changed." }
  if (@(Invoke-Docker ps -q --filter "volume=$old").Count -gt 0) {
    throw "Stopping: a container is using $old. Run: docker compose -p helper_app stop"
  }
  Invoke-Docker run --rm -v "${old}:/from:ro" -v "${BackupDir}:/backup" $Image tar -C /from -cf "/backup/$old-$stamp.tar" . | Out-Null
  Invoke-Docker run --rm -v "${BackupDir}:/backup:ro" $Image tar -tf "/backup/$old-$stamp.tar" | Out-Null
  Invoke-Docker volume create $new | Out-Null
  Invoke-Docker run --rm -v "${old}:/from:ro" -v "${new}:/to" $Image cp -a /from/. /to/ | Out-Null
  # Same names, sizes and owners on both sides.
  $list = 'cd /v && find . -type f -exec stat -c "%n %s %u" {} + | sort | sha256sum'
  $a = Invoke-Docker run --rm -v "${old}:/v:ro" $Image sh -c $list
  $b = Invoke-Docker run --rm -v "${new}:/v:ro" $Image sh -c $list
  if ($a -ne $b) { throw "The copy of $old does not match it. The old volume is untouched; check $new before using it." }
  Write-Host "$old copied to $new and checked. Backup: $BackupDir\$old-$stamp.tar"
}
