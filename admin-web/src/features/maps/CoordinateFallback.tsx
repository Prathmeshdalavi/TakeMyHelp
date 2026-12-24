import { InputNumber, Space, Typography } from "antd";
import { useEffect, useRef, useState } from "react";
import type { LatLng } from "./contract";

interface Props {
  value: LatLng | null;
  onChange: (value: LatLng | null) => void;
  disabled?: boolean;
}

/** The plain latitude and longitude inputs the dashboard has always used. Shown whenever the map is off or down. */
export function CoordinateFallback({ value, onChange, disabled }: Props) {
  // Holds a half-entered location: a point is reported only when both numbers are there, never with a made-up zero.
  const [draft, setDraft] = useState({ latitude: value?.latitude ?? null, longitude: value?.longitude ?? null });
  // Set while the parent's value is null because of us, so the number that was not cleared stays on screen.
  const reportedIncomplete = useRef(false);
  useEffect(() => {
    const ours = reportedIncomplete.current && !value;
    reportedIncomplete.current = false;
    if (!ours) setDraft({ latitude: value?.latitude ?? null, longitude: value?.longitude ?? null });
  }, [value?.latitude, value?.longitude]);
  const set = (part: Partial<typeof draft>) => {
    const next = { ...draft, ...part };
    setDraft(next);
    if (next.latitude !== null && next.longitude !== null) {
      onChange({ latitude: next.latitude, longitude: next.longitude });
    } else if (draft.latitude !== null && draft.longitude !== null) {
      // The location was complete and no longer is: the parent must not keep the old one.
      reportedIncomplete.current = true;
      onChange(null);
    }
  };
  return (
    <Space direction="vertical" size={4}>
      <Space wrap>
        <InputNumber
          aria-label="Latitude"
          placeholder="Latitude"
          min={-90}
          max={90}
          step={0.0001}
          disabled={disabled}
          value={draft.latitude}
          onChange={(v) => set({ latitude: v })}
        />
        <InputNumber
          aria-label="Longitude"
          placeholder="Longitude"
          min={-180}
          max={180}
          step={0.0001}
          disabled={disabled}
          value={draft.longitude}
          onChange={(v) => set({ longitude: v })}
        />
      </Space>
      <Typography.Text type="secondary">Enter the coordinates by hand.</Typography.Text>
    </Space>
  );
}
