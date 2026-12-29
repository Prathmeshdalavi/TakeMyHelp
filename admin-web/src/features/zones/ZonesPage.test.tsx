import { QueryClient, QueryClientProvider } from "@tanstack/react-query";
import { App } from "antd";
import { fireEvent, render, screen } from "@testing-library/react";
import { MemoryRouter } from "react-router-dom";
import { beforeEach, describe, expect, it, vi } from "vitest";
import type { ZoneMapProps } from "@/features/maps/contract";

const state = vi.hoisted(() => ({ url: "", load: vi.fn(), get: vi.fn(), put: vi.fn() }));
vi.mock("@/config/env", () => ({
  env: {
    apiBaseUrl: "/api/v1",
    get mapsRemoteUrl() {
      return state.url;
    },
  },
}));
vi.mock("@/features/maps/loader", () => ({ loadMapsComponent: state.load }));
vi.mock("@/api/client", async (original) => ({
  ...(await original<typeof import("@/api/client")>()),
  api: { get: state.get, put: state.put, post: vi.fn() },
}));

import { useSession } from "@/features/auth/store";
import { ZonesPage } from "./ZonesPage";

const zone = {
  id: "z1",
  name: "Thane",
  city: "Mumbai",
  latitude: 19.2,
  longitude: 72.97,
  radiusKm: 5,
  active: true,
  boundaryStatus: "PROVISIONAL",
  drawn: true,
  boundaryGeoJson: '{"type":"Polygon","coordinates":[]}',
};

const show = () =>
  render(
    <QueryClientProvider client={new QueryClient({ defaultOptions: { queries: { retry: false } } })}>
      <App>
        <MemoryRouter>
          <ZonesPage />
        </MemoryRouter>
      </App>
    </QueryClientProvider>,
  );

beforeEach(() => {
  state.url = "";
  state.load.mockReset();
  state.get.mockReset().mockResolvedValue([zone]);
  state.put.mockReset().mockResolvedValue(null);
  useSession.setState({ me: { id: "1", role: "OPERATIONS", permissions: ["zones:read", "zones:write"] } });
});

// antd renders slowly on a busy CI machine: the default one second is not enough.
const slow = { timeout: 15_000 };

describe("ZonesPage maps", { timeout: 60_000 }, () => {
  it("without a map, edits the centre as coordinates and saves them", async () => {
    show();
    fireEvent.click(await screen.findByRole("button", { name: "Edit" }, slow));
    const latitude = screen.getAllByLabelText("Latitude").at(-1)!;
    expect(latitude).toHaveValue("19.2000");
    fireEvent.change(latitude, { target: { value: "19.3" } });
    fireEvent.click(screen.getByRole("button", { name: "Save" }));
    await vi.waitFor(
      () =>
        expect(state.put).toHaveBeenCalledWith("/admin/zones", {
          name: "Thane",
          city: "Mumbai",
          latitude: 19.3,
          longitude: 72.97,
          radiusKm: 5,
          active: true,
        }),
      slow,
    );
    expect(state.load).not.toHaveBeenCalled();
    expect(screen.getByText(/no map provider is connected/)).toBeInTheDocument();
  });

  it("gives the remote map every zone with its drawn outline", async () => {
    state.url = "/maps-remote/remoteEntry.js";
    state.load.mockImplementation(async (name: string) =>
      name === "ZoneMap"
        ? ({ zones }: ZoneMapProps) => <div>map of {zones.map((z) => `${z.name} ${z.boundaryGeoJson}`)}</div>
        : () => null,
    );
    show();
    expect(await screen.findByText(`map of Thane ${zone.boundaryGeoJson}`, {}, slow)).toBeInTheDocument();
    expect(screen.queryByText(/no map provider is connected/)).not.toBeInTheDocument();
  });

  it("draws a boundary on the map and saves what was drawn, per zone", async () => {
    state.url = "/maps-remote/remoteEntry.js";
    const square = '{"type":"Polygon","coordinates":[[[73,19],[73.1,19],[73.1,19.1],[73,19]]]}';
    const zones = [
      { ...zone, boundaryGeoJson: square },
      { ...zone, id: "z2", name: "Powai", drawn: false, boundaryGeoJson: null },
    ];
    state.get.mockImplementation(async (url: string) =>
      url === "/admin/zones"
        ? zones
        : { ...zones[url.endsWith("z2") ? 1 : 0]!, boundary: url.endsWith("z2") ? null : square },
    );
    state.load.mockImplementation(async (name: string) =>
      name === "ZoneMap"
        ? ({ selectedZoneId, boundaryDraft, onBoundaryDraftChange }: ZoneMapProps) =>
            boundaryDraft ? (
              <button
                type="button"
                onClick={() => onBoundaryDraftChange!([...boundaryDraft, { latitude: 19.05, longitude: 72.95 }])}
              >
                draw {selectedZoneId} {boundaryDraft.length}
              </button>
            ) : (
              <div>map only</div>
            )
        : () => null,
    );
    show();
    await screen.findByText("map only", {}, slow);
    const boundaryButtons = () => screen.getAllByRole("button", { name: "Boundary" });
    fireEvent.click(boundaryButtons()[0]!);
    fireEvent.click(await screen.findByRole("button", { name: "draw z1 3" }, slow));
    await screen.findByRole("button", { name: "draw z1 4" }, slow);

    // Another zone starts from its own outline, not from what was drawn for the first.
    fireEvent.click(boundaryButtons()[1]!);
    fireEvent.click(await screen.findByRole("button", { name: "draw z2 0" }, slow));
    await screen.findByRole("button", { name: "draw z2 1" }, slow);
    fireEvent.click(screen.getByRole("button", { name: "draw z2 1" }));
    fireEvent.click(await screen.findByRole("button", { name: "draw z2 2" }, slow));
    fireEvent.click(await screen.findByRole("button", { name: "draw z2 3" }, slow));
    fireEvent.click(screen.getByRole("button", { name: "Save boundary" }));
    const point = [72.95, 19.05];
    await vi.waitFor(
      () =>
        expect(state.put).toHaveBeenCalledWith("/admin/zones/z2/boundary", {
          boundary: JSON.stringify({ type: "Polygon", coordinates: [[point, point, point, point, point]] }),
        }),
      slow,
    );
  });
});
