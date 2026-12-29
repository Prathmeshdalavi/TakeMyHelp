# Naming inventory: TakeMyHelp

Product name: **takemyhelp** (display form **TakeMyHelp**). Work done on `feature/location-intelligence` from `63fbd7a`.

The rebrand runs in two batches. **Batch 1** changes the code base. **Batch 2** changes the things that already
exist on a computer or server (databases, roles, Docker volumes, folders).

## Renamed in Batch 1

| Old | New | Notes |
|---|---|---|
| Java package `com.helper_backend` | `com.takemyhelp.backend` | 221 Java files moved |
| `HelperBackendApplication(Tests)` | `TakeMyHelpBackendApplication(Tests)` | |
| `com.helper_app` / `helper-backend` | `com.takemyhelp` / `takemyhelp-backend` | The JAR name changes with it |
| Spring application name, health `service`, image tags `helper-backend`, `hercare-backend` | `takemyhelp-backend` | |
| Authenticator label `Helper` | `TakeMyHelp` | New sign-ups only; existing entries keep working |
| `hercare-admin-web`, `hercare.admin.lastActivity` | `takemyhelp-admin-web`, `takemyhelp.admin.lastActivity` | |
| Token issuers `hercare` (prod), `helper` (dev), `helper-test` | `takemyhelp`, `takemyhelp-dev`, `takemyhelp-test` | The old prod and dev issuers are still accepted |
| Booking codes `HC1001` | `TMH1001` | New records only |
| Expert numbers `HC-100002` | `TMH-100002` | New records only |
| Receipt numbers `HCR-00000001` | `TMHR-00000001` | New records only |
| Worker referral code `HER-…` | `TMH-<expert number>` | Referrals are matched by phone, so old codes need no handling |
| Database role `hercare`, password `hercare_dev_password` (defaults) | `takemyhelp`, `takemyhelp_dev_password` | Existing databases change in Batch 2 |
| Databases `helper_app_dev`, `hercare_admin_dev_test` (defaults) | `takemyhelp_dev`, `takemyhelp_admin_dev_test` | As above |
| Roles `helper_migrator`, `helper_service`, `helper_readonly` | `takemyhelp_*` | `database/roles.sql` |
| Compose project `helper_app`, Dockerfile user `hercare`, volume `hercare-uploads` | `takemyhelp`, `takemyhelp`, `takemyhelp-uploads` | See `docs/local-setup.md` to keep old volumes |
| Database, user and container names in CI and scripts | `takemyhelp*` | |
| `Takemyhelp` in website and app text | `TakeMyHelp` | |

## Old names kept on purpose

| Where | What | Why |
|---|---|---|
| `Crypto.java`, `EncryptionKeyCheck.java` | `HC` header on encrypted values | Every stored encrypted value starts with it |
| Migrations `V10`, `V19` | `HerCare` | Applied migrations are never edited |
| `application-dev.properties`, `application-prod.properties` | Previous token issuers | Remove once one access-token lifetime has passed after release |
| `StartupSafety.java` | `hercare_dev` | Still rejected as a weak password in production |
| `VisitFeaturesIntegrationTest.java`, `referral_code_test.dart`, `refer_store.dart` | `HC…`, `HER-` | Prove old records and numbers still work |
| `docker-compose.yml`, `docs/local-setup.md`, `scripts/migrate-*.ps1` | `hercare`, `helper_app` | Instructions and tools for moving off the old names |
| Backup drill, audits, verification notes, frontend guide (`HERCARE20`), ADR 0001, toolchain setup | Old names | Records of what existed then, or a warning about the `helper_app` database |
| `CLAUDE.md` | `D:\Helper_App*` folders | The folders have not moved (Batch 2) |

"Helper" as the word for the worker (`HELPER` role, `modules/helper`, `features/helpers`,
`features/helper`, API fields, screen text) names a job, not the product, and is unchanged.

The logo artwork reads "Takemyhelp"; changing it needs new artwork.

## Batch 2

Details, evidence and rollback: [batch2-plan.md](batch2-plan.md).

| Item | State |
|---|---|
| Role `hercare` to `takemyhelp`, database `helper_app_dev` to `takemyhelp_dev` | Done and verified on 2026-12-29 |
| Database `helper_app` | Not found on port 5432, in Docker or in the old test cluster. Nothing to rename |
| Docker project, user and volumes | No old resources existed; new project built and verified |
| Old leftovers `mobile/android`, `mobile/ios`, `mobile/.idea`, `mobile/hercare_app.iml`, `helper-backend` JARs | Moved to `D:\TakeMyHelp_archive` |
| `D:\Helper_App*` folders | Kept: caches, test data and working git worktrees |
| Old `com.hercare.*` apps on test phones | Not uninstalled |
