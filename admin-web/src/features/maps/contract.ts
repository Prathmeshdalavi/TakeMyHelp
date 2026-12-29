/**
 * The agreement between this dashboard (the host) and the independently deployed Maps Remote.
 * Mirrors docs/maps-api-contract.md; change both together and raise MAPS_CONTRACT_VERSION when a change
 * would break an older remote. The remote must expose "./manifest", "./LocationPicker" and "./ZoneMap".
 *
 * Boundary rules: the remote never receives the bearer token or any Google key. It reaches the backend
 * only through MapsHostApi, which the host implements with its own authenticated client.
 */
import type { ComponentType } from "react";

export const MAPS_CONTRACT_VERSION = 1;

export interface LatLng {
  latitude: number;
  longitude: number;
}

/** A service zone as the host has it. boundaryGeoJson is a GeoJSON Polygon or MultiPolygon string, longitude first. */
export interface ZoneShape extends LatLng {
  id: string;
  name: string;
  radiusKm: number;
  active: boolean;
  boundaryGeoJson?: string | null;
}

/** Everything about the signed-in user the remote may know. No token, no phone, no email. */
export interface MapsHostContext {
  contractVersion: number;
  role: string | null;
  permissions: readonly string[];
  locale: string;
}

/** Backend paths a remote may read. Read-only: changes always go through the host's own screens. */
export const MAPS_READABLE_PATHS = ["/admin/zones", "/admin/zones/lookup", "/zones/check"] as const;
export type MapsReadablePath = (typeof MAPS_READABLE_PATHS)[number];

export type MapsQuery = Record<string, string | number | boolean>;

export interface MapsHostApi {
  /** GET through the host's authenticated client. Resolves with the response data, rejects with MapsApiError. */
  get<T>(path: MapsReadablePath, query?: MapsQuery): Promise<T>;
}

export interface MapsApiError {
  status: number;
  code: string;
  message: string;
}

export interface MapsHostProps {
  host: MapsHostApi;
  context: MapsHostContext;
  /** Non-fatal problems inside the remote (a failed search, a denied location). The host decides what to show. */
  onError?: (error: MapsApiError) => void;
}

export interface LocationPickerProps extends MapsHostProps {
  value: LatLng | null;
  onChange: (value: LatLng | null) => void;
  disabled?: boolean;
}

export interface ZoneMapProps extends MapsHostProps {
  zones: readonly ZoneShape[];
  selectedZoneId?: string | null;
  onSelectZone?: (zoneId: string | null) => void;
  /**
   * Draws the selected zone's outline on the map: the corners in order, not repeating the first. Both
   * are optional and were added within version 1: a remote that does not know them stays read-only.
   * The host holds the draft and saves it; the remote never writes.
   */
  boundaryDraft?: readonly LatLng[] | null;
  onBoundaryDraftChange?: (path: LatLng[]) => void;
}

export interface MapsComponentProps {
  LocationPicker: LocationPickerProps;
  ZoneMap: ZoneMapProps;
}
export type MapsComponentName = keyof MapsComponentProps;

export interface MapsManifest {
  contractVersion: number;
}

export type MapsRemoteExports = { [K in MapsComponentName]: ComponentType<MapsComponentProps[K]> };
