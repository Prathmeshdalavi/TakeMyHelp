import { describe, expect, it } from "vitest";
import { outlineFromText, textFromOutline } from "./boundary";


describe("outlines drawn on the map", () => {
  const corners = [
    { latitude: 19, longitude: 73 },
    { latitude: 19, longitude: 73.1 },
    { latitude: 19.1, longitude: 73.1 },
  ];

  it("round-trips a ring through longitude-first GeoJSON, at any number of corners", () => {
    for (const n of [0, 1, 2, 3]) expect(outlineFromText(textFromOutline(corners.slice(0, n)))).toEqual(corners.slice(0, n));
    expect(textFromOutline(corners)).toBe(
      '{"type":"Polygon","coordinates":[[[73,19],[73.1,19],[73.1,19.1],[73,19]]]}',
    );
  });

  it("leaves holes, several parts and unreadable text to the text editor", () => {
    expect(outlineFromText('{"type":"Polygon","coordinates":[[[1,1]],[[2,2]]]}')).toBeNull();
    expect(outlineFromText('{"type":"MultiPolygon","coordinates":[]}')).toBeNull();
    expect(outlineFromText('{"type":"Polygon","coordinates":[[["a","b"]]]}')).toBeNull();
    expect(outlineFromText("{")).toBeNull();
  });
});
