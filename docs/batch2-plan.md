# Batch 2: moving existing data and folders to TakeMyHelp

Record of what was done on 2026-12-29, how to check it and how to undo it. The names are listed in
[naming-inventory.md](naming-inventory.md). `helper_app` and the existing `takemyhelp` database were not
changed by any step.

## Status

| Step | State |
|---|---|
| A. Local PostgreSQL | Done and verified |
| B. Docker | Done: nothing old to migrate; new setup built and verified |
| C. Find `helper_app` | Done: not found (see below) |
| D. Folders | Done |
| E. Verification | Done |

## A. Local PostgreSQL (port 5432)

| Old | New |
|---|---|
| role `hercare` | `takemyhelp` |
| database `helper_app_dev` | `takemyhelp_dev` |

Before: `hercare` owned 98 objects in `helper_app_dev` and nothing in any other database; no connections were
open. `hercare_admin_dev_test` does not exist on this server. It exists only in the old test cluster at
`D:\Helper_App_data\testdb`, where it was left.

**Backup:** `backups\helper_app_dev-pre-batch2-20261229-130135.dump` (213,509 bytes, on D:, ignored by Git),
restored into a throwaway server and compared: 78 tables, 105 rows, 9 sequences, 173 indexes, 1 view, 40
functions and 19 applied migrations all match. PostgreSQL rewrites the spelling of some check expressions on
restore, and a superuser restore owns the `pg_trgm` extension itself. The migration script takes another
backup of its own before renaming.

**Run** (asks for the PostgreSQL superuser password in your terminal):

```powershell
.\scripts\migrate-local-db-names.ps1
```

**Result (2026-12-29):** run by the owner. The script wrote `backups\helper_app_dev-20261229-135822.dump` first. Compared
with the snapshot taken before, with the role name mapped, there are no differences: 78 tables, 105 rows,
sequences, indexes, view, functions, constraints, permissions, owners and 19 migrations. The role `hercare` no
longer exists. The backend started on `takemyhelp_dev` (migrations validated, readiness UP) and changed nothing;
sign-in and booking journeys passed on a restored copy of it.

**Starting the backend against this server** needs the database named, because the default URL is for the
Docker database called `takemyhelp` (see [run locally](../backend/docs/run-locally.md)):

```powershell
$env:DB_URL="jdbc:postgresql://localhost:5432/takemyhelp_dev"; $env:DB_USERNAME="takemyhelp"; $env:DB_PASSWORD="takemyhelp_dev_password"
```

**Undo:** run it with `-Rollback`, then `\password hercare` in psql. Rehearsed on a restored copy.

**`DB_PASSWORD`:** a user-level environment variable of this name is set on this computer (not
machine-wide). It overrides the app's default, and a backend started with it could not sign in as
`takemyhelp`. It has not been read out, changed or removed. Remove it, or set it to the role's password.

## B. Docker

Docker Desktop keeps its data on `D:\DockerData`. There were **no** `helper_app_*` volumes, networks,
containers or Compose projects, so `scripts\migrate-docker-volumes.ps1` was not needed. It remains for any
other computer that has them, and has never been run.

Left as they are: 48 stopped CI test containers, 30 unnamed volumes (test databases and one `callingrobo`
database), old `hercare-*` images and two CI networks. None were removed.

Verified with a trial project, `takemyhelp-verify` (its containers are stopped; its volumes are kept):

- backend and admin images build;
- 19 migrations, 78 tables, backend healthy, running as user `takemyhelp`;
- customer and worker journeys pass; uploaded files are owned by `takemyhelp`;
- the production image refuses a development secret and can export a Devanagari PDF;
- the admin container passes `admin-web/scripts/container-check.sh`.

Undo: nothing was migrated. On a computer with old volumes, see the comment at the top of
`docker-compose.yml`.

## C. `helper_app`

No database of that name is on the server at port 5432 (all databases listed), in any Docker volume, or in
the old test cluster on D:. The only trace is the note in [backup-restore-drill.md](backup-restore-drill.md).
The Ubuntu distribution under WSL was not started or searched. Do not treat it as deleted.

## D. Folders

- Three worktrees (`D:\Helper_App_ajit`, `_fix`, `_website`) pointed at the former location
  `D:\Helper_App\.git`. Fixed with `git worktree repair`; their files and branches are unchanged.
- Moved to `D:\TakeMyHelp_archive\pre-rebrand-2026-12-29` (nothing deleted): `mobile\android`, `mobile\ios`,
  `mobile\.idea`, `mobile\hercare_app.iml` (34 files, checksums verified), the old `helper-backend` JARs and the
  three former worktree pointers.
- Kept: `D:\Helper_App\.devtmp` (Gradle, pub and Maven caches), `D:\Helper_App_data`,
  `D:\Helper_App_evidence` and the worktrees. `CLAUDE.md` still points at them correctly.

## Still to do later

- Once released and one access-token lifetime has passed, empty the previous token issuers.
- Branches cut before the rebrand (`integration/milestone-4` and others) will conflict with the moved Java
  files and still default to the old database role.

## Verification on 2026-12-29

Batch 1 (the code rename) and Batch 2 (this record) are complete.

| Check | Result |
|---|---|
| Backend, five consecutive full runs | 302/302 each, JAR built |
| Customer app | 101 passed, 2 live tests skipped; analyze clean; debug APK built |
| Worker app | 62 passed, 2 live tests skipped; analyze clean; debug APK built |
| Maps package | 10/10; analyze clean |
| Admin | 90/90; typecheck and build pass; 1 existing lint warning |
| Website | 62/62; typecheck and build pass |
| Docker | Compose valid; both images build; container checks pass |
| Live journeys against the Compose stack | customer 2/2; worker screens pass on a fresh database |

Not run: GitHub CI and the admin browser end-to-end tests.

### Fixed while verifying

Timing faults that were there before the rename, each reproduced by `ClockSkewTest`:

- A queued push or SMS could be skipped, because the database stamped its due time and Java judged it.
- A new coupon could be refused for the first milliseconds, for the same reason.
- Any time saved from Java could be rounded up by the database, so it looked a moment in the future on a
  clock that had not ticked since. Times are now cut to microseconds before they are sent.

### Found, not changed

- **The worker app never sends its location**, and the backend now offers jobs only to workers with a current
  position. On a real phone no offers would arrive. The worker live journey test fails for this reason, on the
  original code too; with a position added in a scratch copy it passes.
- The worker screens live test times out on a database that other journeys have already filled.
- `CLAUDE.md` says Docker keeps its data on C:. It is on `D:\DockerData`.
