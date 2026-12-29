# Maps integration: setup

Everything is off by default. With no settings the dashboard and the apps behave exactly as before.

**Live helper tracking is integrated but switched off**, and must stay off until product and legal approve it. See
[section 0](#0-live-helper-tracking) below.

## 0. Live helper tracking

The customer app shows the `takemyhelp_tracking` screen of the `TakeMyHelp-Map` repository for a booking whose
expert is on the way. While the feature is on, sharing is a condition of working: a worker is told what customers see
and has to agree before going online. The server refuses to put them online otherwise. There is no switch in the app;
they stop sharing by going offline.

A position reaches a customer only while **all** of these hold. The server checks them on every request:

- the feature flag `live-tracking=on` is set in `app.feature-flags` (off unless on);
- the worker has agreed to the current wording, and has not withdrawn;
- the booking is `ASSIGNED`, belongs to that customer, and starts within `visit.tracking-before` (60 minutes);
- the worker is online, and neither has blocked the other;
- the position was sent for this booking, after it was assigned and agreed to, less than 5 minutes ago.

| Call | Who | What |
|---|---|---|
| `GET /bookings/{id}/tracking` | The booking's customer | Status, home, first name, rating, `sharing`, `position` with its age |
| `GET`, `PUT`, `DELETE /experts/me/location-sharing` | The worker | Read, agree (with the version shown), withdraw |

Someone already online when the feature is switched on, or when the wording changes, stays online and unseen. The app
asks them on their next trip, and the server the next time they go online. `DELETE` hides a worker at once and makes
them agree again before they can go online; no screen uses it.

Agreements and withdrawals are kept in `location_sharing_consents` (V22) and appear in the worker's data export.

**Before switching it on:**

- [ ] Product and legal approve showing a worker's position to customers, and the wording in
      `mobile/worker_app/lib/features/jobs/data/customer_sharing.dart`. It is a draft, in English only. When it
      changes, change its version there and in `TrackingService`: every worker is then asked again.
- [ ] Legal confirms that sharing may be a condition of work, and how a worker withdraws: the app has no button for it.
- [ ] The privacy policy covers it (see [location-and-push-release.md](location-and-push-release.md)).
- [ ] The customer app is built with `MAPS_ENABLED` and a restricted key (section 2).
- [ ] A real booking has been followed on two phones, Android and iOS. This has not been done.

The customer's screen has no route, arrival time or "on the way" status yet.

## 1. Admin dashboard (React host)

| Setting | Where | Meaning |
|---|---|---|
| `VITE_MAPS_REMOTE_URL` | `admin-web/.env.local`, or the Docker build arg | Where `remoteEntry.js` is loaded from. Empty = off. |
| `CSP_*_EXTRA`, `CSP_FONT_DIRECTIVE`, `CSP_WORKER_DIRECTIVE` | Container environment | Extra Content-Security-Policy parts. Empty by default. |
| `CSP_REFERRER_POLICY` | Container environment | `no-referrer` by default; change it only for Google Maps (below). |
| `/etc/nginx/maps-remote.d/*.conf` | Mounted file | Optional reverse proxy for `/maps-remote/`. |

### Preferred: same origin through the reverse proxy

1. Copy `admin-web/maps-remote.conf.example` to `maps-remote.conf` and point `proxy_pass` at the Maps Remote.
2. Mount it at `/etc/nginx/maps-remote.d/maps-remote.conf` in the admin-web container.
3. Build the image with `--build-arg VITE_MAPS_REMOTE_URL=/maps-remote/remoteEntry.js`.

The remote is then same-origin, so `script-src 'self'` already allows it, and no CORS is needed.

### Google Maps in the browser

When the remote draws Google maps, the dashboard's policy must allow Google's documented origins. Set these on
the container (values are exactly what `GOOGLE_MAPS_CSP` in `admin-web/security-headers.ts` lists, each
starting with a space, the two directives ending in `; `):

```
CSP_SCRIPT_EXTRA=" https://maps.googleapis.com 'wasm-unsafe-eval'"
CSP_STYLE_EXTRA=" https://fonts.googleapis.com"
CSP_IMG_EXTRA=" https://maps.gstatic.com https://maps.googleapis.com https://*.ggpht.com"
CSP_CONNECT_EXTRA=" https://maps.googleapis.com https://www.gstatic.com data:"
CSP_FONT_DIRECTIVE="font-src 'self' https://fonts.gstatic.com; "
CSP_WORKER_DIRECTIVE="worker-src 'self' blob:; "
CSP_REFERRER_POLICY="strict-origin-when-cross-origin"
```

`CSP_REFERRER_POLICY` is needed because the browser key is restricted by referrer: under the default
`no-referrer` the browser tells Google nothing about the page and the key is refused. With this value only the
dashboard's origin is sent to other sites, never the path. The key's referrer list must contain that origin
(`https://<dashboard>/*`, and `http://localhost:5173/*` on a development key for `npm run dev`).

`'wasm-unsafe-eval'` lets Google Maps compile WebAssembly and nothing else: `eval()` stays blocked. Without it the map
has no labels. Without `https://www.gstatic.com` in `connect-src` the map stays blank.

Verify the list against the real remote before production: open the dashboard with the remote on and check the
browser console for blocked requests. Add only what is blocked and required. A different origin for the remote
itself is the one extra `https://` origin in `CSP_SCRIPT_EXTRA` and `CSP_CONNECT_EXTRA` (and `mapsRemoteOrigin`
in `contentSecurityPolicy()`); the production domain is not decided yet.

### Run it locally

Dashboard (this repository), backend on port 8080:

```powershell
cd D:\TakeMyHelp\admin-web
npm ci
npm run dev
```

With the Maps Remote started from its own repository on port 5174 (see that repository's README):

```powershell
cd D:\TakeMyHelp\admin-web
$env:VITE_MAPS_REMOTE_URL = "http://localhost:5174/remoteEntry.js"
npm run dev
```

Checks: `npm run typecheck`, `npm run lint`, `npm test`, `npm run build`.

## 2. Flutter apps (customer and worker)

Both apps contain the host side: `mobile/packages/takemyhelp_maps_host` (path dependency) and `lib/core/maps/`,
which hands the Maps package a read-only `MapsHostApi` built on the existing `Backend`; no token and no Google key
are passed.

The **customer app** depends on the Maps package (`takemyhelp_maps`, a Git dependency pinned to a commit in
`pubspec.yaml`). With `MAPS_ENABLED` `"true"`, the address form offers **Pick on map**; otherwise, and without a
server, the form is as before. The **worker app** shows
the worker and the customer's home on a Google map on the job screen, with `MAPS_ENABLED` `"true"`; otherwise it shows
a picture. It uses `google_maps_flutter` directly, in the colours of the Maps repository's tracking screen.

The line between them follows the road, when the backend has `GOOGLE_MAPS_SERVER_KEY` with the **Routes API** enabled.
Without a road the app says so; it never draws a straight line. `GET /experts/me/jobs/{id}/route` answers only to the
assigned expert, only until they arrive, and only from a position less than 2 minutes old. Google is sent two points
and nothing about the people. The server takes the way with the shortest time in live traffic
(`TRAFFIC_AWARE_OPTIMAL`), and asks again without traffic if Google cannot answer that; the app then says
"Without traffic".

The app works out arrival, distance left and progress itself at each position. It asks for a new road:

| When | At most every |
|---|---|
| Two exact positions in a row off the road by 60 m, at least 75 m from where the last route was asked for | 20 seconds, then 60, then 3 minutes while no new road is reached |
| 1 km since the last answer | 90 seconds |
| For new traffic | 3 minutes |
| After a failure | 60 seconds |

It asks nothing while the map is not on screen or the signal is lost. The server allows 60 calls an
hour per expert and `GOOGLE_ROUTES_DAILY_LIMIT` a day (1000) for all together; asking again without traffic counts as a
second call. It answers a repeat within 15 seconds from memory, and stops for 15 minutes when Google refuses the key.
Requests
with traffic are billed at the Compute Routes **Pro** rate: check the price and set a daily quota.

To try a local change of the module, point the dependency at a checkout for the duration:

```yaml
dependency_overrides:
  takemyhelp_maps:
    path: D:/Takemyhelp-Map/flutter/takemyhelp_maps
```

### The Maps key

The same in both apps, each in its own folder.

Never in `env/*.json` or Git.

- Android: `MAPS_ANDROID_KEY=...` in `android/local.properties`, or the `MAPS_ANDROID_KEY` environment variable.
  A build with `MAPS_ENABLED=true` and no key stops.
- iOS: `MAPS_IOS_KEY=...` in `ios/Flutter/Secrets.xcconfig`. A build with `MAPS_ENABLED=true` and no key stops
  (`ios/check_maps_key.sh`). The app has not been run on an iPhone.

A refused key cannot be detected by the app: the map stays blank. Before releasing, install the signed release
build on a phone and confirm that street names are drawn.

```powershell
cd D:\TakeMyHelp\mobile\customer_app
flutter pub get
flutter run --dart-define-from-file=env/dev.json
```

Host package tests: `cd D:\TakeMyHelp\mobile\packages\takemyhelp_maps_host; dart test`.

## 3. Backend

No change is needed to run with the integration off. The endpoints the module may read are listed in
`docs/maps-api-contract.md`. For a remote on a separate origin that calls the API itself (not the recommended
setup) `CORS_ALLOWED_ORIGINS` would have to include it; the host-API design avoids that.

## 4. Google Maps APIs, keys and production checklist

Status on 24 December 2026: **this repository holds no Google key.** The calls are made by the Maps module, inside the
dashboard (remote) and the customer app (package). Nothing below has been checked in a Google Cloud project.

### APIs

| API | Used by | Needed |
|---|---|---|
| Maps JavaScript API | Maps Remote inside the admin dashboard | When the remote is switched on |
| Maps SDK for Android / iOS | Maps package inside the Flutter apps | When the package is added |
| Places, Geocoding | Maps module, if it searches for addresses | Confirm from the module; do not enable in advance |
| Routes | Backend: the road on the worker's job map (`GoogleRoutes`) | For the road line; dispatch still estimates |
| Directions, Distance Matrix | Nothing | No |

### One key per platform

| Key | Where it is configured | Application restriction | API restriction |
|---|---|---|---|
| Web | Maps module build or runtime settings | HTTP referrers: the dashboard origin only | Maps JavaScript API, plus Places if used |
| Android | Maps package platform settings | `com.takemyhelp.customer` and `com.takemyhelp.worker` with the release SHA-1 | Maps SDK for Android |
| iOS | Maps package platform settings | Bundle id `com.takemyhelp.customer` / `.worker` | Maps SDK for iOS |
| Server | `GOOGLE_MAPS_SERVER_KEY` in the server's secret store | Server IP addresses | Only the server APIs in use |

Use separate development and production keys. A browser or app key can be read by anyone who has the page or the app,
so its restrictions, not its hiding place, are what protect it. Never put a key in `env/*.json`, `.env.example`,
a source file or a build log.

### Before production (needs the project owner)

1. Choose or create the production Google Cloud project and link billing.
2. Enable only the APIs marked as needed above.
3. Create the keys with the restrictions above, and a Map ID if the module uses vector styling or advanced markers.
4. Set a daily quota per API and a budget alert.
5. Create the Android release keystore ([release-signing.md](release-signing.md)); its SHA-1 goes into the key restriction.
6. Replace the placeholder `API_BASE_URL` in `mobile/*/env/prod.json`, and decide the dashboard's production domain.

### Troubleshooting

| Symptom | Likely cause |
|---|---|
| "The map is unavailable right now." | The remote URL is wrong or down, or its contract version differs |
| Blank map in the browser | `connect-src` is missing `https://www.gstatic.com`, or the key is refused |
| Map without labels | `'wasm-unsafe-eval'` is missing from `script-src` |
| Grey map on a phone | Key restriction does not match the app id and signing SHA-1 |
| "Google rejected the map key" (`RefererNotAllowedMapError` in the console) | The dashboard's address is not in the key's referrer list, or `CSP_REFERRER_POLICY` is still `no-referrer` |
| App shows "You're offline" over USB | `adb reverse tcp:8080 tcp:8080` has dropped; run it again |
