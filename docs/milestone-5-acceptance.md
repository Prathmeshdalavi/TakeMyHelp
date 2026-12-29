# Milestone 5: Advanced Map Features - acceptance

Criteria come from `maps-api-contract.md`, `maps-integration-setup.md`, `maps-integration-architecture.md`, the Maps
module's own documentation and what the three apps already do. No new product features. They are PROVISIONAL until
the owner confirms them.

**Result on 25 December 2026: BLOCKED, on iOS only.** The dashboard and the Android customer app pass on real Google
maps. iOS has not been built (V3).

How each was checked: **tests** means automated tests with a stand-in map; **real remote** means the built Maps
remote inside the built dashboard against a running backend and database in a browser, with Google refusing the key;
**real map** means the same with Google accepting it.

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
| A1 | Customer app: pick an address location on a map, saved with the address | tests; real map | PASS |
| A2 | Customer app: starts at the saved point; a changed area drops a stale saved point | tests; real map (saved point only) | PASS |
| A3 | Maps off, or no server: the address form works as before | tests | PASS |
| A4 | Worker positions reach the backend and nearby search uses them | backend integration tests | PASS |
| A5 | Dashboard: zone list and map show circles, outlines and MultiPolygons, selection both ways | tests; real map | PASS |
| A6 | Dashboard: draw, edit, save and retrieve a zone boundary | tests; real map | PASS |
| A7 | Dashboard: location picker in the zone form and location check | tests; real map | PASS |
| A8 | Null, invalid and stale coordinates are refused or ignored by the backend | backend integration tests | PASS |
| A9 | Dashboard loads the remote and Google's script under its Content-Security-Policy | real map | PASS |
| V1 | Real map in the browser: tiles, labels, markers, drawing, camera, under the CSP | real map | PASS |
| V2 | Real map on an Android device, and location permission by hand | real map | PASS |
| V3 | iOS build and map | - | BLOCKED |

The worker app shows no map, and none of the documentation asks for one, so none was added.

## Test results

Backend 306 passed. Dashboard 96 unit tests, 36 browser tests (1 skipped). Customer app 108 passed (2 skipped),
worker app 100 passed (2 skipped), host package 10 passed. The browser tests run with maps off. Maps module: 194 web tests, 13 dashboard-loader
integration tests and 46 Flutter tests.

## Real map in the browser (24 December 2026)

Served as in production: built dashboard and remote on `http://localhost:5173`, the maps Content-Security-Policy,
`Referrer-Policy: strict-origin-when-cross-origin`, a local backend and test database, the real browser key and Map ID.
An earlier attempt the same day was refused (`RefererNotAllowedMapError`) and later accepted with no code change.

| Checked | Result |
|---|---|
| Tiles, labels and the three seeded zone circles | drawn |
| Selecting a zone | camera fits it and the outline editor opens |
| Location picker: click, typed coordinates, click again | advanced marker placed and moved, camera followed, area lookup answered |
| New zone from the picker | saved, listed and drawn as inactive |
| Outline: four clicks, drag a corner, drag an edge midpoint, right click a corner | 4, then 5, then 4 points |
| Save outline, reload | GeoJSON in the database; the shape is drawn unselected and reopens as an editable draft |
| Console and network on the accepted-key loads | no errors, no policy violations, no failed requests |

Inactive zones are thin grey, so a small one is hard to see with the whole region in view.

Not tried by hand: "Use my location" and its permission refusal (tests only), and undo and clear buttons (tests only).
The module's own preview page on port 5174 is still refused; it is not part of the app.

The Maps module's CI now compares against `integration/milestone-4` (it compared against the outdated
`feature/maps-module-integration`) and passes. Move it to `main` after PR #6 is merged.

## Real map on Android (25 December 2026)

Debug build of the customer app with `MAPS_ENABLED=true` and an Android key from `android/local.properties`, installed
on a moto g06 power (Android 15, arm64), talking to a local test backend over `adb reverse`.

| Checked | Result |
|---|---|
| "Pick on map" from a new address | map tiles and labels drawn; no Maps authorisation failure in the log |
| Tap the map | pin placed, coordinates shown, area answered as served |
| "Use this location", then Save | the saved latitude and longitude match the pin |
| Edit, then "Adjust on map" | opens centred on the saved pin |
| "Use my current location", refused | "Location permission was not given."; pin kept |
| "Use my current location", allowed | pin moved to the device's position; not saved |

The permission was revoked afterwards. Not tried on the phone: location services off, a position wider than 500 m, and
a changed area dropping a saved point (tests only). "Pick on map" sits slightly indented from "Use my current
location": cosmetic, not changed.

## What unblocks V3

| # | Needed from the owner |
|---|---|
| V3 | A Mac, an Apple signing team and an iOS Maps key. |

The release Android key still needs the release certificate's SHA-1 before a release build.

## Found and fixed while checking

- A refused key crashed every map opened afterwards on the same page, and took the coordinate input with it.
- The dashboard's security policy blocked a `data:` request the map makes.
- `Referrer-Policy: no-referrer` would get a referrer-restricted key refused in production.
- The web picker accepted a device position kilometres wide.
- MultiPolygon boundaries were drawn as the radius circle.
- There was no way to draw a boundary on the map, and no loading state.
