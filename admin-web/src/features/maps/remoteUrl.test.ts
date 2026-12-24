import { describe, expect, it } from "vitest";
import { resolveMapsRemote } from "./remoteUrl";

const page = "https://admin.example.test";

describe("resolveMapsRemote", () => {
  it.each(["", "   ", undefined])("is off when empty (%j)", (raw) => {
    expect(resolveMapsRemote(raw, page)).toEqual({ enabled: false, reason: "empty" });
  });

  it("accepts a path on this site, the preferred reverse-proxy setup", () => {
    expect(resolveMapsRemote("/maps-remote/remoteEntry.js", page)).toEqual({
      enabled: true,
      entry: "https://admin.example.test/maps-remote/remoteEntry.js",
      sameOrigin: true,
    });
  });

  it("accepts an https origin and says it is a different one", () => {
    expect(resolveMapsRemote("https://maps.example.test/remoteEntry.js", page)).toEqual({
      enabled: true,
      entry: "https://maps.example.test/remoteEntry.js",
      sameOrigin: false,
    });
  });

  it("allows plain http only for localhost", () => {
    expect(resolveMapsRemote("http://localhost:5174/remoteEntry.js", page).enabled).toBe(true);
    expect(resolveMapsRemote("http://maps.example.test/remoteEntry.js", page)).toEqual({ enabled: false, reason: "invalid" });
  });

  it.each([
    "javascript:alert(1)",
    "data:text/javascript,1",
    "//evil.example.test/x.js",
    "https://user:pass@maps.example.test/x.js",
    "not a url",
    "ftp://maps.example.test/x.js",
  ])("refuses %s", (raw) => {
    expect(resolveMapsRemote(raw, page)).toEqual({ enabled: false, reason: "invalid" });
  });
});
