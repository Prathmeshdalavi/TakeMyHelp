# Development roadmap

The milestone names and their order are fixed by the project owner. Last reviewed 25 December 2026 on
`integration/milestone-4` at `bd25257` (PR #6, open, not merged, not deployed).

## How to read this

**Milestone status:** COMPLETE (every criterion met), PARTIAL, BLOCKED (nothing further can be done without access,
hardware or a decision), AUDIT PERFORMED — SIGN-OFF PENDING (milestone 1: the work was done; the consolidated written
audit and the owner's formal sign-off are not).

**Criterion status:** MET, PARTIAL, PENDING (not done), BLOCKED (needs access, hardware or a decision).

**How far something is verified.** Each level is separate; one does not imply another.

| Level | Meaning |
|---|---|
| Built | The code exists. |
| Local | Automated tests or a manual check run on a development computer. |
| CI | Automated checks passed on GitHub. CI uses no real Google key, sends no real OTP and tests no iOS. |
| Device | Checked by hand on a real phone. |
| Production | Verified on deployed infrastructure. **Nothing is deployed, so nothing has this level.** |

**Acceptance criteria.** Criteria marked PROVISIONAL (milestones 2 and 4) come from the owner's descriptions of the
work. Criteria marked PROPOSED were written on 25 December 2026 to fill gaps. **The owner has approved neither.**
Redis itself is a confirmed requirement of milestone 4; only the wording of its criteria is proposed.

## Summary

| # | Milestone | Status | Verified so far | Main gaps |
|---|---|---|---|---|
| 1 | Complete Project Audit | AUDIT PERFORMED — SIGN-OFF PENDING | Audit performed in working sessions | Consolidated written audit, owner's formal sign-off |
| 2 | Production Environment Setup | PARTIAL (2C BLOCKED) | CI, Device (Android) | Cloud Console, release keys, domain, real OTP, iOS |
| 3 | Google Maps Integration | PARTIAL | Local (web), Device (Android customer) | iOS, Places, Geocoding, Routes |
| 4 | Backend & Location Intelligence | PARTIAL | CI, Device (part) | Redis implementation and validation, worker movement on a phone |
| 5 | Advanced Map Features | PARTIAL | CI, Local (web), Device (part) | Live tracking, routes, real ETA, geofencing scope |
| 6 | Production Security & Performance | PARTIAL | CI (dependencies), Local (older audit) | Real infrastructure, monitoring, privacy |
| 7 | Testing & Validation | PARTIAL | CI, Device (Android) | iOS, real providers, staging, remaining phone cases |
| 8 | Main App Integration | PARTIAL | CI | Merge, maps switched on, deployment |

**CI on `bd25257`:** 11 of 11 checks passed (backend on PostgreSQL 16, PostgreSQL 17 and PostGIS 17, for the push and the
pull request; admin dashboard; browser tests with maps off; host package; both mobile apps, analyze and test).

## Milestone 1: Complete Project Audit

**AUDIT PERFORMED — SIGN-OFF PENDING.** The project audit was performed in two working sessions. It has not been
consolidated into one written document, and the owner has not formally signed it off.

| ID | Criterion (PROPOSED) | Status | Evidence or gap |
|---|---|---|---|
| 1.1 | A written audit in the repository covers repositories, branches, backend, database, APIs, apps and CI | PENDING | None found. Related but narrower: `step10-audit.md`, `security-audit.md` |
| 1.2 | Every gap found is listed against a milestone | PARTIAL | This roadmap |
| 1.3 | The owner's formal sign-off is recorded with a date and commit | PENDING | Not signed off |

## Milestone 2: Production Environment Setup

**Milestone 2 status: IN PROGRESS, not completed** (PARTIAL in the summary table above). The code and CI checks pass on
`b4e2c09`; the criteria that need the owner's accounts, keys, domains or devices are still open.

The four sub-milestones are the owner's. Their criteria are PROVISIONAL.

### 2A React module alignment: COMPLETE

| Criterion | Status | Verified by |
|---|---|---|
| The dashboard loads a remote module with shared React and falls back safely | MET | Unit tests in `admin-web/src/features/maps/` (CI); the module's dashboard-loader test (module CI) |
| Typecheck, lint, tests and build pass | MET | CI |

### 2B Flutter package alignment: COMPLETE

| Criterion | Status | Verified by |
|---|---|---|
| The apps use a host package giving read-only, allow-listed backend access | MET | `mobile/packages/takemyhelp_maps_host/` tests (CI) |
| Both apps analyze and test cleanly | MET | CI |
| Both apps build an Android debug APK | MET | Device checks installed both builds; CI job `android` passed for both apps |

### 2C API key and environment setup: BLOCKED

| Criterion | Status | Evidence or gap |
|---|---|---|
| API inventory, key separation plan, documentation | MET | [setup, section 4](maps-integration-setup.md) |
| No Google key in tracked files, history or the dashboard build | MET | Pattern search for `AIza` keys, 25 December (local) |
| Development web key, Map ID and Android key exist outside Git | MET | Ignored local files |
| Production Google Cloud project, billing, APIs, quotas, Map ID | BLOCKED | Owner's access |
| Each key restricted by application and by API, confirmed in Cloud Console | BLOCKED | Owner's access. Not confirmed for any key |
| iOS key and Android release keystore | BLOCKED | Neither exists here |
| Production API address and dashboard domain | BLOCKED | Not decided; `env/prod.json` holds placeholders |
| A staging or production build refuses the placeholder API address | MET | `transport_test.dart` in both apps (local) |
| Android release builds stop without a signing key and sign with the one given | MET | Both apps, throwaway keystore (CI job `android`); customer app also checked locally |
| An iOS build with maps on and no key stops | MET | CI job `ios (customer_app)`: stopped without a key, built with a placeholder |

### 2D Integration testing: PARTIAL

| Criterion | Status | Verified by |
|---|---|---|
| Host components, API failure and crash handling | MET | Unit tests (CI) |
| Coordinate fallback: half-entered, cleared and form-reset values | MET | Unit tests (CI) |
| Backend nearby search: validation, limits, authorization, PostGIS | MET | Integration tests (CI, with and without PostGIS) |
| Android: both apps build, install, launch and reach a test backend | MET | Device (moto g06, Android 15) |
| Android: location permission and availability by hand | MET | Device: the nine checks below |
| Map rendering, camera and markers end to end, web and Android customer app | MET | Real Google maps, [milestone 5 checks](milestone-5-acceptance.md): browser (local) and one phone. No screenshots of the 25 December phone map run were found |
| Android: sign-in with a real OTP | BLOCKED | Needs MSG91; development codes used |
| iOS: both apps compile without signing | MET | CI job `ios`, debug builds on a macOS runner; not installed or run |
| iOS: signed build, map, location and sign-in on an iPhone | BLOCKED | Needs a Mac with Xcode, an Apple signing account and an iPhone |

### 2D Android device checklist, 25 December 2026

moto g06 power, Android 15, debug builds of `045f3fc` plus the nearby-search fix committed with this list, test server over USB.
Positions were mock GPS points, so no real location was used. Evidence, kept outside the repository: `D:\Helper_App_evidence\m2d`.

| # | Check | Expected | Actual | Result |
|---|---|---|---|---|
| 1 | Customer, location services off | Explain, capture nothing | "Turn on location and try again." | PASS |
| 2 | Customer, 900 m fix, then 8 m | Refuse, then accept | "Your location is not exact enough", then "Location added" | PASS |
| 3 | Change the area of a saved address | Drop the old point, ask again | "The area changed. Add the location again from that place." | PASS |
| 4 | Stale coordinates after saving | Not kept | Both columns empty; edit screen shows no location | PASS |
| 5 | Worker refuses permission | Offline, with the reason | "Location permission was not given. You are now offline." | PASS |
| 6 | Permission revoked while online | Offline on reopening | Android closes the app; on reopening, refusing shows "Location is blocked" and goes offline | PASS |
| 7 | Worker unavailable to customers | Not listed once offers stop | First FAIL: still listed after 104 s. After the fix, not listed at 112 s | PASS |
| 8 | Permission restored | Online, position sent | Recovered after a refusal and after "blocked" | PASS |
| 9 | Server position and availability | Matches the app | Online with a position seconds old; offline after refusal; no coordinates in server logs | PASS |

Limits: revoking and restoring "blocked" used adb, not the Settings screens. The worker's documents were marked
verified directly in the throwaway database. One refusal run was discarded because the permission ended up granted
without a scripted tap. Until the worker app is reopened, the server still shows a revoked worker as online; new
offers and both customer lists ignore them after `allocation.location-fresh-seconds`.

Test results for `bd25257`: the new test `aWorkerWhoStoppedReportingIsNoLongerListedOnceOffersStop` in
`NearbyExpertIntegrationTest` passed in CI with the rest of the backend suite. The latest backend report saved on the
development computer (306 tests, none failed or skipped) is from 24 December, before this commit.

### Milestone 2 code-side check, 25 December 2026

Run on `a46449f` plus the Milestone 2 changes committed with this table. Nothing was deployed.

| Check | Result |
|---|---|
| Customer app: analyze, test | Clean; 109 passed, 2 skipped |
| Worker app: analyze, test | Clean; 101 passed, 2 skipped |
| Host package: analyze, test | Clean; 10 passed |
| Dashboard: typecheck, lint, unit tests, build | Passed; 96 tests |
| Customer release APK without, then with, a throwaway keystore | Stopped; then built and signed with that key |
| Backend | Not run again locally: unchanged since `bd25257` (307 passed locally); passed in CI below |

#### CI on `b4e2c0910afbab7aacb5137acb67e101ce932637`

All 19 checks on the commit passed: 12 in the pull request runs for PR #6 and 7 in the push run of the mobile workflow.

| Check | Pull request | Push |
|---|---|---|
| `test (customer_app)`, `test (worker_app)`, `maps-host` | Passed | Passed |
| `android (customer_app)`, `android (worker_app)` | Passed | Passed |
| `ios (customer_app)` | Passed | Passed |
| `ios (worker_app)` | Passed on attempt 3 | Passed |
| `test` (backend): Java 17 with PostgreSQL 16; Java 21 with PostgreSQL 17 and with PostGIS 17 | Passed | Not triggered |
| `types, lint, unit tests, audit, build`, `browser tests against the nginx image` | Passed | Not triggered |

Attempts 1 and 2 of `ios (worker_app)` in the pull request run were cancelled because no GitHub-hosted macOS runner
picked the job up. No code changed between attempts.

## Milestone 3: Google Maps Integration

| ID | Criterion (PROPOSED) | Status | Evidence or gap |
|---|---|---|---|
| 3.1 | Web: with a real key and Map ID, tiles, labels, markers and zone drawing work under the Content-Security-Policy, with no console or policy errors | MET | Local browser check, 24 December ([checks](milestone-5-acceptance.md)). Not in CI, not deployed |
| 3.2 | Android customer app: the map draws, a tap places a pin, the saved coordinates equal the pin, editing reopens it | MET | Device, 25 December, debug build. Written record only, no screenshots found |
| 3.3 | iOS customer app: the same four checks as 3.2 | BLOCKED | Wired in code, never built |
| 3.4 | Places: typing an address offers suggestions, and choosing one sets the pin, on Android, iOS and the dashboard | PENDING | The main app makes no Places call |
| 3.5 | Geocoding: a picked point shows a readable address, and a typed address can be turned into a point | PENDING | No Geocoding call in the main app |
| 3.6 | Routes: the backend gets road distance and travel time from the Routes API with a server key that no client holds | PENDING | `Providers.Maps` estimates from straight-line distance |
| 3.7 | No key in Git; every key restricted by application and API | PARTIAL | First part met; restrictions not confirmed (2C) |

The worker app shows no map and no document asks for one.

## Milestone 4: Backend & Location Intelligence

Spring Boot, PostgreSQL with optional PostGIS, and Redis. PostgreSQL remains the permanent source of truth; Redis is a
required additional component that is not yet implemented. Criteria 4.1 to 4.7 are PROVISIONAL; 4.8 to 4.10 are PROPOSED.

| ID | Criterion | Status | Verified by or gap |
|---|---|---|---|
| 4.1 | Locations stored as latitude and longitude, with geography indexes when PostGIS is present | MET | CI; `afterMigrate.sql` |
| 4.2 | Nearby search returns eligible workers within the radius, nearest first, with and without PostGIS | MET | `NearbyExpertIntegrationTest` (CI) |
| 4.3 | Offline, on-leave and silent workers are not listed; silent means older than the offer limit (60 s by default) | MET | CI; device check 7 |
| 4.4 | A point is reported served or not served according to the active zones | MET | `ZoneService`, integration tests (CI) |
| 4.5 | Half, non-numeric and out-of-range coordinates are refused; a worker's 0,0 is ignored | MET | CI |
| 4.6 | Location APIs require the right role, are rate limited, and return no worker coordinates to customers | MET | CI |
| 4.7 | A worker's position keeps arriving while online: minimised, locked, and after walking 200 m or more | PARTIAL | Device, 24 December: minimised and locked passed. Walking, Doze and battery not tried |
| 4.8 | Redis is implemented in the backend for uses written down first, and PostgreSQL still holds every permanent record | PENDING | No Redis client, dependency or configuration; `ExpertLocationSource` only notes it as a later option. [architecture](architecture.md) still says no other store is needed and must be updated |
| 4.9 | With Redis stopped or emptied, no permanent data is lost and the location APIs behave as documented | PENDING | Depends on 4.8 |
| 4.10 | Automated tests run against a real Redis in CI, and the deployment documents cover its setup, access control and monitoring | PENDING | Depends on 4.8 |

## Milestone 5: Advanced Map Features

[milestone-5-acceptance.md](milestone-5-acceptance.md) covers the location picker, zone drawing and serviceability
only. Passing it does **not** complete this milestone.

| ID | Criterion (PROPOSED) | Status | Evidence or gap |
|---|---|---|---|
| 5.1 | Serviceability: points inside and outside a zone are answered correctly in the backend, dashboard and customer app | MET | CI; device showed a served point (an unserved point was tested automatically only) |
| 5.2 | Zones can be drawn, edited, saved and shown again in the dashboard | MET | CI; real browser map (local) |
| 5.3 | Geofencing: the owner lists the events that need it, and each is enforced by the backend and tested | PARTIAL | Zone containment and a 100 m arrival check exist. A worker with location off can still mark arrival. No list of required events |
| 5.4 | Live tracking: during an active booking only, the customer sees the assigned worker move on a map, updated at least every 30 s | PARTIAL | Built and tested automatically, switched off. Needs product and legal approval and a test on two phones |
| 5.5 | Routes: the worker's route to the address is drawn from real road data | PENDING | Depends on 3.6 |
| 5.6 | ETA: shown from road data, refreshed while travelling, and never presented as real when estimated | PENDING | The estimate is flagged as simulated; the dashboard labels it |

## Milestone 6: Production Security & Performance

| ID | Criterion (PROPOSED) | Status | Evidence or gap |
|---|---|---|---|
| 6.1 | The security probe and race tests pass on the release commit | PARTIAL | [step10-audit.md](step10-audit.md), local, 10 December: passed, but predates the location work |
| 6.2 | Dependency checks report no known vulnerability that the project's policy refuses | MET | CI: backend scan, `npm audit` |
| 6.3 | On production-like infrastructure, nearby search and booking APIs have a p95 under 500 ms at an agreed request rate | PENDING | Only a local run (10 December, older code). The owner sets the rate |
| 6.4 | Health, error rate, database pool, disk and backup failures raise alerts | PENDING | No metrics endpoint configured |
| 6.5 | A backup is restored and timed on the real infrastructure | PENDING | Local drill only |
| 6.6 | Secrets are held in a secret manager, and HTTPS is enforced on every public address | BLOCKED | No hosting chosen |
| 6.7 | A reviewed privacy policy states location collection and retention | BLOCKED | The website page is an empty draft |

## Milestone 7: Testing & Validation

| ID | Criterion (PROPOSED) | Status | Evidence or gap |
|---|---|---|---|
| 7.1 | All CI checks pass on the release commit | MET for `bd25257` | 11 of 11 |
| 7.2 | Android, on release builds: the nine checks above, plus walking, battery, Doze, refused notifications and push | PARTIAL | Debug builds only; the extra cases are untried |
| 7.3 | iOS: the customer map checks and the worker location checks | BLOCKED | No build yet |
| 7.4 | Real OTP sign-in works in both apps | BLOCKED | MSG91 account |
| 7.5 | Browser tests cover the dashboard with maps on | PENDING | They run with maps off |
| 7.6 | One booking runs from request to completion on staging, on real phones | PENDING | No staging |

## Milestone 8: Main App Integration

| ID | Criterion (PROPOSED) | Status | Evidence or gap |
|---|---|---|---|
| 8.1 | The maps and location work is reviewed and merged to `main` with CI passing | PENDING | PR #6: no review yet |
| 8.2 | The Maps module's work is on its own `main`, and the apps depend on a commit reachable from it | PENDING | The customer app pins a commit on a feature branch of the module |
| 8.3 | Maps are switched on in staging and the remote module is deployed there | PENDING | `MAPS_ENABLED` is false; no remote address set |
| 8.4 | Upgrading an existing installation is rehearsed, including the database name change | PENDING | See the upgrade note below |
| 8.5 | Production is deployed and smoke tested, with the owner's approval | PENDING | Nothing deployed |

## Release blockers

As of 25 December 2026. Each needs an account, a credential, a device or a decision.

| Blocker | Blocks | Needed from the owner |
|---|---|---|
| Google Cloud Console access | 2C, 3.4 to 3.7 | Check restrictions, APIs, quotas, billing |
| Mac, Apple signing account, iPhone, iOS Maps key | Everything on iOS | Build machine and account |
| MSG91 account settings | Real OTP (2D, 7.4) | `MSG91_AUTH_KEY`, widget id and token; a test on a real number |
| Firebase project and credentials | Real push ([location and push](location-and-push-release.md)) | Project, app config files, server credential |
| Android upload keystore | Release builds ([release signing](release-signing.md)) | Keystore, Play Console account |
| Production API and dashboard domain with TLS | Deployment | Domain and hosting |
| Payment, payout, calling and WhatsApp providers | `StartupSafety` refuses simulated ones in prod | Accounts and contracts |
| Privacy policy and retention periods | Store listing | Legal text and decisions |
| Approval of these acceptance criteria | Closing any milestone | Approval or changes |

Upgrading an installation: the database is now named explicitly (`DB_NAME`, see
`backend/docs/deployment-and-operations.md`), and migration V21 adds one index.

## Next

Work in order. Approve or change the acceptance criteria, then close milestone 1 (write the consolidated audit and get
the owner's sign-off) and milestone 2 (Cloud Console checks first, then iOS and real OTP). Redis implementation and
validation follows under milestone 4.
