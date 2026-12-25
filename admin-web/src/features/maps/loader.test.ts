import { beforeEach, describe, expect, it, vi } from "vitest";

const runtime = vi.hoisted(() => ({
  getInstance: vi.fn(),
  init: vi.fn(),
  registerRemotes: vi.fn(),
  loadRemote: vi.fn(),
}));
vi.mock("@module-federation/runtime", () => runtime);

import { MAPS_CONTRACT_VERSION } from "./contract";
import { loadMapsComponent, MapsRemoteError } from "./loader";

const Picker = () => null;
const entry = "https://admin.example.test/maps-remote/remoteEntry.js";

beforeEach(() => {
  vi.clearAllMocks();
  runtime.getInstance.mockReturnValue({});
});

function remote(parts: Record<string, unknown>) {
  runtime.loadRemote.mockImplementation(async (id: string) => parts[id.replace("maps/", "")] ?? null);
}

describe("loadMapsComponent", () => {
  it("registers the remote once and returns the component", async () => {
    remote({ manifest: { contractVersion: MAPS_CONTRACT_VERSION }, LocationPicker: { default: Picker } });
    await expect(loadMapsComponent("LocationPicker", entry)).resolves.toBe(Picker);
    await loadMapsComponent("LocationPicker", entry);
    expect(runtime.registerRemotes).toHaveBeenCalledTimes(1);
    expect(runtime.registerRemotes).toHaveBeenCalledWith([{ name: "maps", entry, type: "module" }], { force: true });
  });

  it("refuses a remote on another contract version", async () => {
    remote({ manifest: { default: { contractVersion: MAPS_CONTRACT_VERSION + 1 } }, LocationPicker: Picker });
    await expect(loadMapsComponent("LocationPicker", entry)).rejects.toMatchObject({ kind: "incompatible" });
  });

  it("reports a missing component", async () => {
    remote({ manifest: { contractVersion: MAPS_CONTRACT_VERSION } });
    await expect(loadMapsComponent("ZoneMap", entry)).rejects.toMatchObject({ kind: "unavailable" });
  });

  it("wraps network failures", async () => {
    runtime.loadRemote.mockRejectedValue(new TypeError("Failed to fetch dynamically imported module"));
    const error = await loadMapsComponent("LocationPicker", "https://down.example.test/remoteEntry.js").catch((e) => e);
    expect(error).toBeInstanceOf(MapsRemoteError);
    expect(error.kind).toBe("unavailable");
  });

  it("gives up when the remote hangs", async () => {
    runtime.loadRemote.mockReturnValue(new Promise(() => undefined));
    await expect(loadMapsComponent("LocationPicker", "https://slow.example.test/remoteEntry.js", 20)).rejects.toMatchObject({ kind: "timeout" });
  });
});
