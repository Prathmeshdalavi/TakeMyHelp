import type { LatLng } from "@/features/maps/contract";

/** A quick shape check before sending; the server validates the geometry itself. */
export function boundaryProblem(text: string): string | null {
  if (!text.trim()) return null;
  try {
    const value = JSON.parse(text) as { type?: string; coordinates?: unknown };
    if (value.type !== "Polygon" && value.type !== "MultiPolygon") return "Use a GeoJSON Polygon or MultiPolygon";
    return Array.isArray(value.coordinates) ? null : "The coordinates are missing";
  } catch {
    return "This is not valid JSON";
  }
}

/**
 * The corners of an outline that can be drawn on the map: nothing yet, or one ring without holes.
 * Null for anything else (holes, several parts, unreadable text), which is edited as text only.
 */
export function outlineFromText(text: string): LatLng[] | null {
  if (!text.trim()) return [];
  try {
    const value = JSON.parse(text) as { type?: string; coordinates?: number[][][] };
    if (value.type !== "Polygon" || value.coordinates?.length !== 1) return null;
    const corners = value.coordinates[0]!.map(([longitude, latitude]) => ({ latitude: latitude!, longitude: longitude! }));
    if (!corners.every((c) => Number.isFinite(c.latitude) && Number.isFinite(c.longitude))) return null;
    const first = corners[0];
    const last = corners.at(-1);
    const closed = corners.length > 1 && first!.latitude === last!.latitude && first!.longitude === last!.longitude;
    return closed ? corners.slice(0, -1) : corners;
  } catch {
    return null;
  }
}

/** A closed GeoJSON Polygon, longitude first. Empty text, which means "use the radius", for no corners. */
export function textFromOutline(corners: readonly LatLng[]): string {
  if (corners.length === 0) return "";
  const ring = [...corners, corners[0]!].map((c) => [c.longitude, c.latitude]);
  return JSON.stringify({ type: "Polygon", coordinates: [ring] });
}
