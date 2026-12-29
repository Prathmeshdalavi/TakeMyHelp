# Local setup

No third-party account or key is needed.

1. PostgreSQL running, with a database `takemyhelp`.
2. Set `DB_URL`, `DB_USERNAME`, `DB_PASSWORD` (names in `.env.example`).
3. `scripts/run-backend.ps1`. Flyway creates or upgrades the schema on start, so read "Upgrading" first.
4. The OTP appears in the backend console ("OTP for +91******1234 is ....").
5. Swagger: http://localhost:8080/swagger-ui.html

Tests need a separate database whose name contains `test`: set `TEST_DB_URL`, `TEST_DB_USER`,
`TEST_DB_PASSWORD`, `DB_URL` (the same test database, for the start-up test) and run
`scripts/run-backend.ps1 -Test`.

## Upgrading a database that holds data
Starting the backend upgrades the database it points at. Rehearse on a copy first; the source is only read:
```powershell
scripts/db-upgrade-rehearsal.ps1 -Source takemyhelp -Copy takemyhelp_rehearsal -User postgres
```
(Set `$env:PGPASSWORD` first, and build the jar with `mvnw package`.) It prints row counts before and after.
Then back up with `scripts/db-backup.ps1` (it needs `$env:BACKUP_PASSPHRASE`) and only then start the backend on the real database.
The rehearsal's work files go to `backups\rehearsal` (`-WorkDir`), and its copy of the data is removed at the end.

Upgrading to V13 also **encrypts** emergency contacts, references, nominee names and birth dates on the
first start, with `DATA_ENCRYPTION_KEY`. Use the same key every time afterwards, and back up first: an older
build cannot read those values.

## First administrator
Set `ADMIN_EMAIL`, `ADMIN_PASSWORD` (12+ characters) and `ADMIN_PHONE` (a number not used by a customer or
worker) before the first start. Then `POST /api/v1/auth/admin/login` with email and password returns an
authenticator secret; add it to an authenticator app and send the same request with `code`.

## Separate database roles (shared environments)
Run `database/roles.sql` as a superuser, connect the app as `takemyhelp_service`, and give Flyway the owner:
`SPRING_FLYWAY_USER=takemyhelp_migrator`, `SPRING_FLYWAY_PASSWORD=...`. Tables that already exist belong to
whoever created them; move their ownership to `takemyhelp_migrator` first, after a backup.
Already ran the script under the old role names? Rename them instead of running it again, as a superuser:
`ALTER ROLE helper_migrator RENAME TO takemyhelp_migrator;` (likewise `_service` and `_readonly`), set
their passwords again if the server still uses MD5, and update the connection settings.
If you ran `roles.sql` before V13, also run:
`REVOKE SELECT ON incident_evidence, sms_outbox FROM takemyhelp_readonly;`

## Data from before the rebrand
Local PostgreSQL: stop the backend and run `scripts\migrate-local-db-names.ps1`. It backs up first and
renames role `hercare` to `takemyhelp` and database `helper_app_dev` to `takemyhelp_dev`. Until then, set
`DB_USERNAME`, `DB_PASSWORD` and `DB_URL` to the old values. A database called `helper_app` is never
renamed; point `DB_URL` at it to keep using it. Check for `DB_*` environment variables too: they override the
app's defaults. Undo with `-Rollback`; see [the Batch 2 record](batch2-plan.md).

### Docker data
`scripts\migrate-docker-volumes.ps1` copies the `helper_app_*` volumes to `takemyhelp_*` and keeps the old
ones. The copied database still has the role `hercare`. Rename it with a temporary superuser:

```powershell
docker compose up -d postgres
docker compose exec postgres psql -U hercare -d postgres -c "CREATE ROLE rename_tmp SUPERUSER LOGIN"
docker compose exec postgres psql -U rename_tmp -d postgres -c "ALTER ROLE hercare RENAME TO takemyhelp"
docker compose exec postgres psql -U takemyhelp -d postgres -c "DROP ROLE rename_tmp"
docker compose exec postgres psql -U takemyhelp -d postgres -c "\password takemyhelp"
```

Newer toolchain (JDK 21, PostgreSQL 17, PostGIS, Docker): [toolchain setup](toolchain-setup.md).
