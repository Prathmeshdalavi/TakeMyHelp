# Development roadmap

The milestone names and their order are fixed by the project owner. Last reviewed 24 December 2026 on
`feature/location-intelligence`.

Statuses: COMPLETE (all criteria verified), PARTIAL, BLOCKED (needs access or approval), NOT STARTED, NOT VERIFIED.
Criteria: PROVISIONAL means written from a task description and not yet confirmed by the owner. NOT DEFINED means
no acceptance criteria are on record.

## Milestones

| # | Milestone | Status | Acceptance criteria | Note |
|---|---|---|---|---|
| 1 | Complete Project Audit | COMPLETE | NOT DEFINED | Completion stated by the owner; NOT VERIFIED from this repository |
| 2 | Production Environment Setup | PARTIAL | PROVISIONAL, see below | |
| 3 | Google Maps Integration | COMPLETE | NOT DEFINED | Closed by the owner for the Maps module; NOT VERIFIED here, and the main app mounts no map |
| 4 | Backend & Location Intelligence | PARTIAL | Owner's objectives, see below | Backend and worker location sharing built; not fully verified on physical devices |
| 5 | Advanced Map Features | BLOCKED | PROVISIONAL, [milestone-5-acceptance.md](milestone-5-acceptance.md) | Built; no real map has drawn: the key refuses local addresses, and there is no Android key or phone |
| 6 | Production Security & Performance | NOT VERIFIED | NOT DEFINED | |
| 7 | Testing & Validation | NOT VERIFIED | NOT DEFINED | |
| 8 | Main App Integration | NOT VERIFIED | NOT DEFINED | |

The independent Maps module lives in its own repository. It was inspected and extended for milestone 5.

## Milestone 2

The four sub-milestones are the owner's. Every acceptance criterion below is PROVISIONAL.

### 2A React module alignment: COMPLETE (previously completed)

Provisional criteria: the dashboard can load a remote module with shared React, falls back safely, and passes its
checks. Evidence: `admin-web/src/features/maps/`, unit tests, typecheck, lint, build; CI on PR #4.
Since then the zones page renders `LocationField` and `ZoneMap` (off by default); see milestone 5 for what was
checked against the real remote.

### 2B Flutter package alignment: COMPLETE (previously completed)

Provisional criteria: both apps depend on a host package that gives read-only, allow-listed backend access.
Evidence: `mobile/packages/takemyhelp_maps_host/` (10 tests); customer 92 and worker 61 tests; both debug APKs build.
Since then (milestone 5) the customer app depends on the Maps package and uses `mapsHostApiProvider`.

### 2C API key and environment setup: BLOCKED

| Provisional criterion | Status |
|---|---|
| API inventory, key separation plan, documentation | COMPLETE ([setup, section 4](maps-integration-setup.md)) |
| No Google key in tracked files, history or dashboard build | COMPLETE (pattern search for `AIza` keys) |
| Production Google Cloud project, billing, APIs, quotas, Map ID | NOT VERIFIED: needs the owner's access and approval |
| Platform keys and restrictions | BLOCKED: no keys in this repository and no release keystore |
| Production API address and dashboard domain | BLOCKED: not decided |

### 2D Integration testing: PARTIAL

| Provisional criterion | Status |
|---|---|
| Host components, API failure and crash handling (unit tests) | COMPLETE |
| Coordinate fallback: half-entered, cleared and form-reset values | COMPLETE (unit tests) |
| Backend nearby search: validation, limits, authorization, PostGIS | COMPLETE (276 tests, PostGIS 17) |
| Android: both apps build, install, launch and reach a test backend | COMPLETE (Moto G06, Android 15) |
| Android: location permission and sign-in by hand on a device | NOT VERIFIED |
| Map rendering, camera, markers, end to end | NOT STARTED: no map is connected to the main app |
| iOS | NOT VERIFIED: no macOS available |

## Needed to close milestone 2 (provisional)

1. Google Cloud access, or confirmation of the settings in setup section 4.
2. Android release keystore, production API address and dashboard domain.
3. A manual device check of location permission (allow, deny, deny permanently, location off).
4. A decision on whether map rendering tests belong to milestone 3, since the main app has no map to test.

## Milestone 4

Criteria are the objectives the owner gave. Evidence: 281 backend tests with PostGIS 17 and without PostGIS
(PostgreSQL 17), plus the location tests again after the last assertions were added.

| Objective | Status | Evidence or gap |
|---|---|---|
| Location storage and PostGIS audit | DONE | Plain latitude and longitude columns; geography indexes built by `afterMigrate.sql` |
| Nearby-worker spatial query | DONE | `DatabaseExpertLocationSource`, `NearbyExpertIntegrationTest` |
| Availability-aware discovery | DONE | Approved leave excluded from search, offers and dispatch; dispatch ignores old positions |
| Service area and serviceability | DONE | `ZoneService`; search answers `serviceable` |
| Customer and worker coordinate validation | DONE | Half locations, `NaN` and out-of-range values refused; a worker's 0,0 ignored |
| Secure, efficient APIs | DONE | Role checks, rate limits on search and worker location, no coordinates in search results |
| Live worker positions reaching the backend | BUILT | The worker app sends while online (`location-and-push-release.md`); not fully verified on physical devices |

## Release blockers

As of 2026-12-24. Each needs an account, a credential, a device or a decision; none can be closed by code here.

| Blocker | Blocks | Needed from the owner |
|---|---|---|
| Firebase project and credentials | Real push notifications (`location-and-push-release.md`) | Project, app config files, server credential |
| MSG91 account settings | Real OTP SMS; production sign-in for both apps | `MSG91_AUTH_KEY`, widget id and token; a test on a real number |
| Physical Android check | The two location permission fixes, background sharing | A phone and permission to install |
| macOS and an Apple account | Any iOS build, including the transport security and MSG91 changes | Build machine, signing team |
| Maps browser key referrers, Android and iOS Maps keys | Any real map (milestone 5, V1 to V3) | Allow `http://localhost:5173/*` on the web key; an Android key for the app id and signing SHA-1; a deployed remote for production |
| Android upload keystore | Store release (release builds stop without it, see `release-signing.md`) | Keystore, Play Console account |
| Production API and dashboard domain with TLS | `env/prod.json` holds placeholders | Domain and hosting |
| Payment, payout, calling and WhatsApp providers | `StartupSafety` refuses simulated ones in prod | Accounts and contracts |
| Privacy policy and retention periods | Store listing, data cleanup | Legal text and decisions |

Upgrading an installation: the database is now named explicitly (`DB_NAME`, see
`backend/docs/deployment-and-operations.md`), and migration V20 adds one index.

## Next

Clear the release blockers and close the open items of milestones 2 and 4. Milestones 5 to 8 have no
acceptance criteria on record; work under them follows gaps this repository documents.
