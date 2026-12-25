# Maps API contract

Version 1 (`MAPS_CONTRACT_VERSION` in `admin-web/src/features/maps/contract.ts`, `mapsContractVersion` in
`mobile/packages/takemyhelp_maps_host`). Change both together and raise the number when an older remote would
break. A remote on another version is refused and the host shows its fallback.

## React remote (Module Federation)

The remote is named `maps` and exposes:

| Expose | Contents |
|---|---|
| `./manifest` | `{ contractVersion: number }` |
| `./LocationPicker` | default export, a React component taking `LocationPickerProps` |
| `./ZoneMap` | default export, a React component taking `ZoneMapProps` |

It must share `react` and `react-dom` as singletons compatible with `^18.3.1`.

```ts
interface MapsHostProps {
  host: MapsHostApi;            // see below
  context: MapsHostContext;     // { contractVersion, role, permissions, locale }
  onError?: (e: { status: number; code: string; message: string }) => void;
}
interface LocationPickerProps extends MapsHostProps {
  value: { latitude: number; longitude: number } | null;
  onChange: (value: { latitude: number; longitude: number } | null) => void;   // a picked point, or null (see below)
  disabled?: boolean;
}
interface ZoneMapProps extends MapsHostProps {
  zones: ReadonlyArray<{ id: string; name: string; latitude: number; longitude: number; radiusKm: number;
                         active: boolean; boundaryGeoJson?: string | null }>;   // GeoJSON Polygon or MultiPolygon, longitude first
  selectedZoneId?: string | null;
  onSelectZone?: (zoneId: string | null) => void;
  boundaryDraft?: readonly LatLng[] | null;               // optional: corners being drawn, not closed
  onBoundaryDraftChange?: (path: LatLng[]) => void;       // optional: given together with boundaryDraft
}
```

`onChange(null)` means there is no complete location any more, and the host must drop the previous one. The dashboard's
own coordinate inputs send it when a latitude or longitude is cleared. A remote need not ever send it, so the contract
stays at version 1: a remote that only reports points keeps working.

Coordinates are WGS 84 degrees (SRID 4326), latitude first in objects, longitude first in GeoJSON.

## Host API (both platforms)

```ts
interface MapsHostApi { get<T>(path: ReadablePath, query?: Record<string, string|number|boolean>): Promise<T>; }
```

`get` resolves with the response `data` (the `{success,data,error}` envelope is already removed) and rejects with
`{ status, code, message }`. It carries the signed-in user's authority and nothing else: no token is exposed.

Readable paths (anything else is refused with `PATH_NOT_ALLOWED`, status 403, before any request):

| App | Paths |
|---|---|
| Admin dashboard | `/admin/zones`, `/admin/zones/lookup`, `/zones/check` |
| Customer app | `/zones/check`, `/customers/me/nearby-experts` |
| Worker app | `/zones/check` |

`/customers/me/nearby-experts?latitude&longitude&radiusKm` returns, at most, `{ radiusKm, serviceable,
experts: [{ expertId, firstName, rating, distanceMeters }] }`: default radius 3 km, maximum 5 km, no coordinates. Distances are
rounded up to 100 m.

## Host context

`{ contractVersion, role, permissions, locale }`. Never a token, phone, email, name or id of the user.

## Flutter

The Maps package receives `MapsHostApi` from `takemyhelp_maps_host`:

```dart
abstract interface class MapsHostApi {
  Future<Object?> get(String path, {Map<String, Object>? query});   // throws MapsApiException(status, code, message)
}
```

Same allow-list, same rules. The apps build it around their existing `Backend` (`lib/core/maps/maps_host.dart`),
so token storage and refresh stay in the app. The package must not read secure storage and must not receive a
Dio instance.

## What the remote must not do

- Call `/api` itself, read cookies, `localStorage`, `sessionStorage` or the host's stores.
- Ask for, log or forward any credential. Google keys come from the Maps Module's own configuration, restricted
  by referrer (web) or app id (mobile).
- Write business data. It reports choices through callbacks and the host saves them.
