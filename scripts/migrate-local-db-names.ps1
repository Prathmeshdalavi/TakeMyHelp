# Renames the local development role and database to the TakeMyHelp names:
#   role      hercare         -> takemyhelp
#   database  helper_app_dev  -> takemyhelp_dev
# It backs the database up first, keeps every row, and never touches any other database
# (helper_app and takemyhelp are left exactly as they are). Stop the backend before running it.
#
#   .\scripts\migrate-local-db-names.ps1                  (asks for the postgres password)
#   .\scripts\migrate-local-db-names.ps1 -Port 5432 -BackupDir D:\Helper_App_data\backups
#
# psql asks for the superuser password itself; set $env:PGPASSWORD first to be asked nothing.
# The new role gets the development default password from application-dev.properties,
# unless -KeepPassword is given.
param(
  [string]$DbHost = "127.0.0.1",
  [int]$Port = 5432,
  [string]$SuperUser = "postgres",
  [string]$OldRole = "hercare",
  [string]$NewRole = "takemyhelp",
  [string]$OldDatabase = "helper_app_dev",
  [string]$NewDatabase = "takemyhelp_dev",
  [string]$BackupDir = (Join-Path $PSScriptRoot "..\backups"),
  [switch]$KeepPassword,
  [switch]$Rollback,
  [string]$PgBin
)
$ErrorActionPreference = "Stop"
# -Rollback renames the new names back to the old ones. The old password is not known to the script,
# so it is left alone; set it afterwards with psql's \password.
if ($Rollback) {
  $OldRole, $NewRole = $NewRole, $OldRole
  $OldDatabase, $NewDatabase = $NewDatabase, $OldDatabase
  $KeepPassword = $true
}
if (-not $PgBin) {
  $PgBin = Get-ChildItem "C:\Program Files\PostgreSQL" -Directory -ErrorAction SilentlyContinue |
    Sort-Object { [int]$_.Name } -Descending | Select-Object -First 1 | ForEach-Object { Join-Path $_.FullName "bin" }
}
if (-not $PgBin) { throw "PostgreSQL tools not found. Pass -PgBin." }
if (-not $env:PGPASSWORD) {
  $secure = Read-Host "Password of the PostgreSQL user $SuperUser" -AsSecureString
  $env:PGPASSWORD = (New-Object System.Net.NetworkCredential("", $secure)).Password
  $clearPassword = $true
}

function Invoke-Sql([string]$Database, [string]$Sql) {
  $out = $Sql | & "$PgBin\psql.exe" -h $DbHost -p $Port -U $SuperUser -w -d $Database -X -qtA -v ON_ERROR_STOP=1
  if ($LASTEXITCODE -ne 0) { throw "psql failed on database $Database" }
  return $out
}

# Exact row count of every table, to prove nothing was lost.
function Get-RowCounts([string]$Database) {
  Invoke-Sql $Database @"
SELECT format('%I.%I', schemaname, tablename) || '=' ||
       (xpath('/row/c/text()', query_to_xml(format('SELECT count(*) AS c FROM %I.%I', schemaname, tablename), false, true, '')))[1]::text
FROM pg_tables WHERE schemaname NOT IN ('pg_catalog', 'information_schema') ORDER BY 1;
"@
}

try {
  $hasOld = Invoke-Sql "postgres" "SELECT 1 FROM pg_database WHERE datname = '$OldDatabase';"
  $hasNew = Invoke-Sql "postgres" "SELECT 1 FROM pg_database WHERE datname = '$NewDatabase';"
  $roleOld = Invoke-Sql "postgres" "SELECT 1 FROM pg_roles WHERE rolname = '$OldRole';"
  $roleNew = Invoke-Sql "postgres" "SELECT 1 FROM pg_roles WHERE rolname = '$NewRole';"
  if (-not $hasOld -or -not $roleOld) { throw "Nothing to do: $OldDatabase or the role $OldRole does not exist." }
  if ($hasNew -or $roleNew) { throw "Stopping: $NewDatabase or the role $NewRole already exists. Nothing was changed." }
  $open = Invoke-Sql "postgres" "SELECT count(*) FROM pg_stat_activity WHERE datname = '$OldDatabase' OR usename = '$OldRole';"
  if ([int]$open -ne 0) { throw "Stopping: $open open connection(s). Stop the backend and close database tools first." }

  New-Item -ItemType Directory -Force $BackupDir | Out-Null
  $dump = Join-Path $BackupDir ("{0}-{1}.dump" -f $OldDatabase, (Get-Date -Format "yyyyMMdd-HHmmss"))
  & "$PgBin\pg_dump.exe" -h $DbHost -p $Port -U $SuperUser -w -Fc -f $dump $OldDatabase
  if ($LASTEXITCODE -ne 0) { throw "Backup failed. Nothing was changed." }
  & "$PgBin\pg_restore.exe" -l $dump | Out-Null
  if ($LASTEXITCODE -ne 0) { throw "The backup cannot be read. Nothing was changed." }
  Write-Host "Backup written: $dump"
  $before = Get-RowCounts $OldDatabase

  Invoke-Sql "postgres" "ALTER DATABASE `"$OldDatabase`" RENAME TO `"$NewDatabase`";" | Out-Null
  Invoke-Sql "postgres" "ALTER ROLE `"$OldRole`" RENAME TO `"$NewRole`";" | Out-Null
  if (-not $KeepPassword) {
    $props = Join-Path $PSScriptRoot "..\backend\src\main\resources\application-dev.properties"
    $line = Select-String -Path $props -Pattern 'spring\.datasource\.password=\$\{DB_PASSWORD:([^}]+)\}'
    if (-not $line) { throw "Names are renamed, but the development password was not found; set it with \password $NewRole." }
    $devPassword = $line.Matches[0].Groups[1].Value.Replace("'", "''")
    Invoke-Sql "postgres" "ALTER ROLE `"$NewRole`" PASSWORD '$devPassword';" | Out-Null
  }

  $after = Get-RowCounts $NewDatabase
  if (Compare-Object @($before) @($after)) { throw "Row counts differ after renaming. Keep the backup $dump and check before going on." }
  Write-Host "Done. $(@($after).Count) tables checked, row counts unchanged."
  Write-Host "If your .env or terminal sets DB_URL, DB_USERNAME or DB_PASSWORD, update them."
  if ($Rollback) {
    Write-Host "Set the password of $NewRole again with psql: \password $NewRole"
  } else {
    Write-Host "To undo: run this script again with -Rollback, then set the old password with \password $OldRole."
  }
} finally {
  if ($clearPassword) { Remove-Item Env:PGPASSWORD -ErrorAction SilentlyContinue }
}
