# Maps integration: setup

Everything is off by default. With no settings the dashboard and the apps behave exactly as before.

## 1. Admin dashboard (React host)

| Setting | Where | Meaning |
|---|---|---|
| `VITE_MAPS_REMOTE_URL` | `admin-web/.env.local`, or the Docker build arg | Where `remoteEntry.js` is loaded from. Empty = off. |
| `CSP_*_EXTRA`, `CSP_FONT_DIRECTIVE`, `CSP_WORKER_DIRECTIVE` | Container environment | Extra Content-Security-Policy parts. Empty by default. |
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
CSP_CONNECT_EXTRA=" https://maps.googleapis.com https://www.gstatic.com"
CSP_FONT_DIRECTIVE="font-src 'self' https://fonts.gstatic.com; "
CSP_WORKER_DIRECTIVE="worker-src 'self' blob:; "
```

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

The apps already contain the host side: `mobile/packages/takemyhelp_maps_host` (path dependency) and
`lib/core/maps/` in each app, with `MAPS_ENABLED` in `env/*.json` (`"false"`). Reusing the existing `Backend`,
they hand the Maps package a read-only `MapsHostApi`; no token and no Google key are passed.

Adding the Maps package, when it exists:

```yaml
# staging and production: pinned to a tag or commit, never a branch
  takemyhelp_maps:
    git:
      url: https://github.com/<owner>/<maps-repository>.git
      path: flutter/takemyhelp_maps
      ref: v0.1.0
```

```yaml
# local development, with the Maps repository checked out next to this one
  takemyhelp_maps:
    path: ../../../takemyhelp-map/flutter/takemyhelp_maps
```

Commit `pubspec.lock` after `flutter pub get`; CI uses `--enforce-lockfile`. Then set `"MAPS_ENABLED": "true"`
in the env file for that environment and use `mapsHostApiProvider` where the package asks for its host.
The Google key for the mobile SDKs is configured inside the Maps package's own platform setup, restricted to
the app id, never in `env/*.json`.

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
