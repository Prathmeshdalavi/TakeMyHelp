import { describe, expect, it, vi } from "vitest";
import { ApiError } from "@/api/client";
import { MAPS_CONTRACT_VERSION } from "./contract";
import { createMapsContext, createMapsHostApi } from "./hostApi";

describe("createMapsHostApi", () => {
  it("passes an allowed read to the host's client", async () => {
    const get = vi.fn().mockResolvedValue({ serviceable: true });
    const api = createMapsHostApi(get as never);
    await expect(api.get("/zones/check", { latitude: 19, longitude: 73 })).resolves.toEqual({ serviceable: true });
    expect(get).toHaveBeenCalledWith("/zones/check", { latitude: 19, longitude: 73 });
  });

  it.each(["/admin/payments", "/auth/admin/refresh", "/admin/zones/../admins", "http://evil.test/x"])(
    "refuses %s without calling the backend",
    async (path) => {
      const get = vi.fn();
      const api = createMapsHostApi(get as never);
      await expect(api.get(path as never)).rejects.toMatchObject({ status: 403, code: "PATH_NOT_ALLOWED" });
      expect(get).not.toHaveBeenCalled();
    },
  );

  it("turns backend errors into plain objects and leaks nothing else", async () => {
    const get = vi.fn().mockRejectedValue(new ApiError("Your role does not allow this.", 403, "FORBIDDEN"));
    const api = createMapsHostApi(get as never);
    await expect(api.get("/admin/zones")).rejects.toEqual({ status: 403, code: "FORBIDDEN", message: "Your role does not allow this." });
  });

  it("reports unknown failures generically", async () => {
    const api = createMapsHostApi(vi.fn().mockRejectedValue(new Error("secret internals")) as never);
    await expect(api.get("/admin/zones")).rejects.toEqual({ status: 0, code: "UNKNOWN", message: "The request could not be completed." });
  });

  it("offers the remote no way to read a token", () => {
    const api = createMapsHostApi(vi.fn() as never);
    expect(Object.keys(api)).toEqual(["get"]);
    const context = createMapsContext("OPERATIONS", ["zones.read"]);
    expect(context).toEqual({ contractVersion: MAPS_CONTRACT_VERSION, role: "OPERATIONS", permissions: ["zones.read"], locale: "en-IN" });
    expect(JSON.stringify(context).toLowerCase()).not.toContain("token");
  });
});
