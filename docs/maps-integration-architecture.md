# Maps integration: architecture

The Maps Module is a separate product in its own repository. It is built and deployed on its own, and this
repository only prepares places to plug it in. Nothing of the module's source lives here.

## Who owns what

| Main application (this repository) | Maps Module (its own repository) |
|---|---|
| Authentication, customer and worker accounts | Map rendering |
| Bookings, services, pricing | Location picker |
| Payments and wallet | Places search and autocomplete |
| Worker management, dispatch, nearby-worker search | Geocoding |
| Service zones as data (`service_zones`, PostGIS) | Routes and directions |
| All business rules and the database | Zone visualisation, markers and overlays |
| The backend API and its authentication | Map interaction callbacks (picked, selected, moved) |

The module never decides anything about a booking, a payment or an account. It reports what the user did
on the map through callbacks, and the host decides what that means.

## Three clients, two integration styles

```
 Admin dashboard (React 18, Vite)         Customer app (Flutter)      Worker app (Flutter)
   host of a Module Federation remote       Git/path Dart package       Git/path Dart package
        |                                        |                            |
        |  typed props: host api + context       |  MapsHostApi (Dart)        |
        v                                        v                            v
   Maps Remote (React)                      Maps Flutter package        Maps Flutter package
        \________________ reads only through the host's own client _______/
                                         |
                              Spring Boot backend /api/v1  (unchanged, same authentication)
```

- **React.** The dashboard is a Module Federation *host* (`@module-federation/vite`). The remote is
  registered at run time from `VITE_MAPS_REMOTE_URL`, so building the dashboard never needs the remote.
  `react` and `react-dom` are shared as singletons (host is React 18.3.1). `react-router-dom` is not
  shared: the remote has no demonstrated need for the host's router, and sharing it would couple them.
- **Flutter.** No Module Federation. The apps depend on a normal Dart package: a Git dependency pinned to
  a tag or commit in staging and production, a local path in development. The host-side contract lives in
  `mobile/packages/takemyhelp_maps_host` (pure Dart).

## Security boundary

1. **The remote never gets the bearer token.** A federated remote runs inside the dashboard's JavaScript
   context, so it could read anything the host shares. The host therefore shares no token, store or axios
   instance, only `MapsHostApi`, whose `get` calls the host's own client. The Flutter apps do the same with
   their existing `Backend` (which adds and refreshes the token itself).
2. **Read-only and allow-listed.** The host API can only GET the paths listed in `docs/maps-api-contract.md`.
   Anything else is refused before a request is made. Writes (saving a zone, an address, a booking) stay in
   the host's own screens.
3. **No Google keys cross the boundary.** The server key stays on the backend. A browser or mobile key is
   restricted by referrer or app and belongs to the Maps Module's own configuration, never to a `VITE_*`
   value of this repository or a Flutter `--dart-define` of the apps.
4. **Content-Security-Policy.** By default it names only this site. Serving the remote through the
   same-origin `/maps-remote/` proxy needs no change. The Google Maps origins and a separate remote origin
   are added only through explicit deploy settings, in both `security-headers.ts` and
   `nginx.conf.template` (a test keeps them identical).
5. **The remote URL is validated.** Empty is off; a path on this site or `https://` is accepted; `http://`
   only for localhost; `javascript:`, `data:`, protocol-relative and credentialed URLs are refused.

## When the remote is missing

The dashboard never depends on it. `MapsRemote` shows the existing coordinate inputs when the URL is empty,
while loading, and when loading fails (network error, 10 second timeout, wrong contract version, missing
export) or the remote crashes while rendering. A short notice explains that the map is unavailable. The Flutter
apps keep their current address and location screens when `MAPS_ENABLED` is `false` or the package is absent.

## Where the maps appear

- Dashboard, Cities and zones: `ZoneMap` (saved zones, and drawing the selected zone's outline) and, through
  `LocationField`, `LocationPicker` (zone centre and location check). Without the remote: coordinates and GeoJSON.
- Customer app, address form: **Pick on map**. Without Maps: the phone's location, or a typed address.
- Worker app: no map. It only sends its position while online.

No change to authentication, the database or backend APIs was needed for the maps.
