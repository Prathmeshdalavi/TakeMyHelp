#!/usr/bin/env bash
# CI only. Checks the database server of this matrix job with real queries.
# Needs EXPECT_PG (major version) and EXPECT_POSTGIS (true or false).
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
export PGPASSWORD=ci_password
sql() { psql -h localhost -U takemyhelp -v ON_ERROR_STOP=1 -qtA "$@"; }

version="$(sql -d takemyhelp_test -c 'show server_version')"
major="$(( $(sql -d takemyhelp_test -c 'show server_version_num') / 10000 ))"
[ "$major" = "$EXPECT_PG" ] || { echo "::error::Expected PostgreSQL $EXPECT_PG, the server is $version"; exit 1; }

if [ "$EXPECT_POSTGIS" = true ]; then
  sql -d takemyhelp_test -c 'create database takemyhelp_spatial'
  sql -d takemyhelp_spatial -f "$here/postgis-check.sql"
  spatial="PostGIS $(sql -d takemyhelp_spatial -c 'select postgis_lib_version()'): spatial queries passed (server check; the zone tests of the application run its PostGIS path)"
else
  spatial="PostGIS not part of this job"
fi

line="PostgreSQL $version. $spatial"
echo "$line"
echo "::notice title=Database server::$line"
printf '## Database server\n\n%s\n\n' "$line" >> "$GITHUB_STEP_SUMMARY"
