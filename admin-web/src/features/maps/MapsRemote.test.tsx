import { act, fireEvent, render, screen, waitFor } from "@testing-library/react";
import { Form, type FormInstance } from "antd";
import { useState } from "react";
import { beforeEach, describe, expect, it, vi } from "vitest";
import type { LatLng } from "./contract";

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

describe("CoordinateFallback", () => {
  const latitude = () => screen.getByLabelText("Latitude");
  const longitude = () => screen.getByLabelText("Longitude");
  const type = (input: HTMLElement, text: string) => fireEvent.change(input, { target: { value: text } });

  it("reports nothing until both coordinates are entered", () => {
    const onChange = vi.fn();
    render(<LocationField value={null} onChange={onChange} />);
    type(latitude(), "19.03");
    expect(onChange).not.toHaveBeenCalled();
    type(longitude(), "73.03");
    expect(onChange).toHaveBeenCalledExactlyOnceWith({ latitude: 19.03, longitude: 73.03 });
  });

  it("does not report coordinates outside the valid range", () => {
    const onChange = vi.fn();
    render(<LocationField value={{ latitude: 19, longitude: 73 }} onChange={onChange} />);
    type(latitude(), "91");
    type(longitude(), "181");
    expect(onChange).not.toHaveBeenCalled();
  });

  it("follows the current value, and empties when it is reset", () => {
    const { rerender } = render(<LocationField value={{ latitude: 19, longitude: 73 }} onChange={vi.fn()} />);
    rerender(<LocationField value={{ latitude: 18.5, longitude: 73.85 }} onChange={vi.fn()} />);
    expect(latitude()).toHaveValue("18.5000");
    rerender(<LocationField value={null} onChange={vi.fn()} />);
    expect(latitude()).toHaveValue("");
    expect(longitude()).toHaveValue("");
  });

  it.each([
    ["only latitude", "19.03", ""],
    ["only longitude", "", "73.03"],
    ["both coordinates", "19.03", "73.03"],
  ])("is emptied by a form reset after entering %s", (_name, lat, lon) => {
    let form!: FormInstance;
    function Host() {
      [form] = Form.useForm();
      return (
        <Form form={form}>
          <Form.Item name="location">
            {/* Form.Item supplies value and onChange. */}
            <LocationField {...({} as { value: null; onChange: () => void })} />
          </Form.Item>
        </Form>
      );
    }
    render(<Host />);
    if (lat) type(latitude(), lat);
    if (lon) type(longitude(), lon);
    expect(form.getFieldValue("location")).toEqual(lat && lon ? { latitude: 19.03, longitude: 73.03 } : undefined);
    act(() => form.resetFields());
    expect(latitude()).toHaveValue("");
    expect(longitude()).toHaveValue("");
    expect(form.getFieldValue("location")).toBeUndefined();
  });

  it.each([
    [90, 180],
    [-90, -180],
  ])("reports the boundary coordinates %d, %d", (lat, lon) => {
    const onChange = vi.fn();
    render(<LocationField value={null} onChange={onChange} />);
    type(latitude(), String(lat));
    type(longitude(), String(lon));
    expect(onChange).toHaveBeenCalledExactlyOnceWith({ latitude: lat, longitude: lon });
  });

  const blur = (input: HTMLElement) => fireEvent.blur(input);
  const point = { latitude: 19, longitude: 73 };

  function Controlled({ seen }: { seen: (value: LatLng | null) => void }) {
    const [value, setValue] = useState<LatLng | null>(point);
    return <LocationField value={value} onChange={(next) => { seen(next); setValue(next); }} />;
  }

  it.each([
    ["latitude", latitude, longitude, "73.0000"],
    ["longitude", longitude, latitude, "19.0000"],
  ] as const)("reports null when the %s is cleared, and keeps the other number", (name, cleared, kept, shown) => {
    const seen = vi.fn();
    render(<Controlled seen={seen} />);
    type(cleared(), "");
    expect(seen).toHaveBeenCalledExactlyOnceWith(null);
    blur(cleared());
    expect(cleared()).toHaveValue("");
    expect(kept()).toHaveValue(shown);
    type(cleared(), "18");
    expect(seen).toHaveBeenLastCalledWith({ ...point, [name]: 18 });
  });

  it.each([
    ["latitude", latitude],
    ["longitude", longitude],
  ] as const)("cannot save the old location after the %s is cleared", async (_name, cleared) => {
    const onFinish = vi.fn();
    let form!: FormInstance;
    function Host() {
      [form] = Form.useForm();
      return (
        <Form form={form} initialValues={{ location: point }} onFinish={onFinish}>
          <Form.Item name="location">
            <LocationField {...({} as { value: null; onChange: () => void })} />
          </Form.Item>
        </Form>
      );
    }
    render(<Host />);
    type(cleared(), "");
    act(() => form.submit());
    await waitFor(() => expect(onFinish).toHaveBeenCalledExactlyOnceWith({ location: null }));
  });

  it("takes an external value after a clear", () => {
    const { rerender } = render(<LocationField value={point} onChange={vi.fn()} />);
    type(latitude(), "");
    rerender(<LocationField value={null} onChange={vi.fn()} />);
    rerender(<LocationField value={{ latitude: 18.5, longitude: 73.85 }} onChange={vi.fn()} />);
    expect(latitude()).toHaveValue("18.5000");
    expect(longitude()).toHaveValue("73.8500");
  });

  it("never reports text that is not a number, and limits an out-of-range number on leaving the field", () => {
    const onChange = vi.fn();
    render(<LocationField value={null} onChange={onChange} />);
    type(longitude(), "73");
    type(latitude(), "abc");
    blur(latitude());
    expect(onChange).not.toHaveBeenCalled();
    type(latitude(), "91");
    expect(onChange).not.toHaveBeenCalled();
    blur(latitude());
    expect(onChange).toHaveBeenLastCalledWith({ latitude: 90, longitude: 73 });
  });
});
