# Milestone 5: Advanced Map Features - acceptance

Criteria come from `maps-api-contract.md`, `maps-integration-setup.md`, `maps-integration-architecture.md`, the Maps
module's own documentation and what the three apps already do. No new product features. They are PROVISIONAL until
the owner confirms them.

**Result on 24 December 2026: BLOCKED.** Every implementation criterion passes its tests, but no real Google map has
ever drawn inside the main app (V1 to V3).

How each was checked: **tests** means automated tests with a stand-in map; **real remote** means the built Maps
remote inside the built dashboard against a running backend and database in a browser, with Google refusing the key.

| # | Criterion | Checked with | Status |
|---|---|---|---|
| M1 | Web map initialises; a missing or refused key shows a fallback, not a broken map | tests; refused key: real remote and real Google | PASS |
| M2 | Production web builds need a real Map ID; the demo ID is never substituted | module build checks and tests | PASS |
| M3 | Keys are never committed; an app build with maps on and no key stops (Android) | real Android debug builds | PASS |
| M4 | Advanced Markers with a Map ID; a clear fallback without one (web; the apps use standard markers) | tests | PASS |
| M5 | Camera follows the value; starting point respected; reset clears the pin | tests | PASS |
| M6 | Nullable selection contract: `null` clears, a half point is never reported | tests | PASS |
| M7 | Loading, error, retry and permission denial with recovery, web and Flutter | tests | PASS |
| M8 | Web and Flutter behave alike, including refusing a position wider than 500 m | tests | PASS |
| A1 | Customer app: pick an address location on a map, saved with the address | tests | PASS |
| A2 | Customer app: starts at the saved point; a changed area drops a stale saved point | tests | PASS |
| A3 | Maps off, or no server: the address form works as before | tests | PASS |
| A4 | Worker positions reach the backend and nearby search uses them | backend integration tests | PASS |
| A5 | Dashboard: zone list and map show circles, outlines and MultiPolygons, selection both ways | tests; list and data: real remote | PASS |
| A6 | Dashboard: draw, edit, save and retrieve a zone boundary | drawing: tests; save and retrieve: real remote | PASS |
| A7 | Dashboard: location picker in the zone form and location check | tests; typed coordinates and zone lookup: real remote | PASS |
| A8 | Null, invalid and stale coordinates are refused or ignored by the backend | backend integration tests | PASS |
| A9 | Dashboard loads the remote and Google's script under its Content-Security-Policy | real remote | PASS |
| V1 | Real map in the browser: tiles, labels, markers, drawing, camera, under the CSP | - | BLOCKED |
| V2 | Real map on an Android device, and location permission by hand | - | BLOCKED |
| V3 | iOS build and map | - | BLOCKED |

The worker app shows no map, and none of the documentation asks for one, so none was added.

## Test results

Backend 306 passed. Dashboard 96 unit tests, 36 browser tests (1 skipped). Customer app 108 passed (2 skipped),
worker app 100 passed (2 skipped), host package 10 passed. Maps module: 194 web tests, 13 dashboard-loader
integration tests and 46 Flutter tests. The browser tests run with maps off.

## What unblocks V1 to V3

| # | Needed from the owner |
|---|---|
| V1 | In Google Cloud, allow `http://localhost:5173/*` (and `http://localhost:5174/*` for the module's preview page) on the development browser key. Both are refused today (`RefererNotAllowedMapError`). |
| V2 | An Android Maps key restricted to `com.takemyhelp.customer` and the debug (and later release) SHA-1; a phone, and permission to install on it. |
| V3 | A Mac, an Apple signing team and an iOS Maps key. |

## Found and fixed while checking

- A refused key crashed every map opened afterwards on the same page, and took the coordinate input with it.
- The dashboard's security policy blocked a `data:` request the map makes.
- `Referrer-Policy: no-referrer` would get a referrer-restricted key refused in production.
- The web picker accepted a device position kilometres wide.
- MultiPolygon boundaries were drawn as the radius circle.
- There was no way to draw a boundary on the map, and no loading state.
