import { render, screen, waitFor } from "@testing-library/react";
import { beforeEach, describe, expect, it, vi } from "vitest";

const state = vi.hoisted(() => ({ url: "", load: vi.fn() }));
vi.mock("@/config/env", () => ({
  env: {
    apiBaseUrl: "/api/v1",
    get mapsRemoteUrl() {
      return state.url;
    },
  },
}));
vi.mock("./loader", () => ({ loadMapsComponent: state.load }));

import { useSession } from "@/features/auth/store";
import { LocationField } from "./LocationField";
import { MapsRemote } from "./MapsRemote";

beforeEach(() => {
  state.url = "";
  state.load.mockReset();
  useSession.setState({ me: { id: "1", role: "OPERATIONS", permissions: ["zones.read"] } });
});

const fallback = <div>plain coordinates</div>;

describe("MapsRemote", () => {
  it("shows only the fallback, and loads nothing, while the URL is empty", () => {
    render(<MapsRemote name="LocationPicker" props={{ value: null, onChange: vi.fn() }} fallback={fallback} />);
    expect(screen.getByText("plain coordinates")).toBeInTheDocument();
    expect(state.load).not.toHaveBeenCalled();
  });

  it("renders the remote with the host api and context, and no token", async () => {
    state.url = "/maps-remote/remoteEntry.js";
    useSession.setState({ token: "SECRET-TOKEN" });
    const seen = vi.fn();
    state.load.mockResolvedValue((props: Record<string, unknown>) => {
      seen(props);
      return <div>remote map</div>;
    });
    render(<MapsRemote name="LocationPicker" props={{ value: null, onChange: vi.fn() }} fallback={fallback} />);
    expect(await screen.findByText("remote map")).toBeInTheDocument();
    const props = seen.mock.calls[0][0] as { host: object; context: { role: string } };
    expect(props.context.role).toBe("OPERATIONS");
    expect(Object.keys(props.host)).toEqual(["get"]);
    expect(JSON.stringify(props.context)).not.toContain("SECRET-TOKEN");
  });

  it("keeps the fallback usable and explains when the remote cannot load", async () => {
    state.url = "/maps-remote/remoteEntry.js";
    state.load.mockRejectedValue(new Error("down"));
    render(<MapsRemote name="LocationPicker" props={{ value: null, onChange: vi.fn() }} fallback={fallback} />);
    expect(await screen.findByText("The map is unavailable right now.")).toBeInTheDocument();
    expect(screen.getByText("plain coordinates")).toBeInTheDocument();
  });

  it("falls back when the remote crashes while rendering", async () => {
    state.url = "/maps-remote/remoteEntry.js";
    state.load.mockResolvedValue(() => {
      throw new Error("boom");
    });
    const quiet = vi.spyOn(console, "error").mockImplementation(() => undefined);
    render(<MapsRemote name="LocationPicker" props={{ value: null, onChange: vi.fn() }} fallback={fallback} />);
    await waitFor(() => expect(screen.getByText("The map is unavailable right now.")).toBeInTheDocument());
    expect(screen.getByText("plain coordinates")).toBeInTheDocument();
    quiet.mockRestore();
  });
});

describe("LocationField", () => {
  it("is the coordinate form while the map is off", () => {
    render(<LocationField value={{ latitude: 19.03, longitude: 73.03 }} onChange={vi.fn()} />);
    expect(screen.getByLabelText("Latitude")).toHaveValue("19.0300");
    expect(screen.getByLabelText("Longitude")).toHaveValue("73.0300");
  });
});
