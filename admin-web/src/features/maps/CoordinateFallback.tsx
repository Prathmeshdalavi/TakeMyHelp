import { InputNumber, Space, Typography } from "antd";
import type { LatLng } from "./contract";

interface Props {
  value: LatLng | null;
  onChange: (value: LatLng) => void;
  disabled?: boolean;
}

/** The plain latitude and longitude inputs the dashboard has always used. Shown whenever the map is off or down. */
export function CoordinateFallback({ value, onChange, disabled }: Props) {
  const set = (part: Partial<LatLng>) => onChange({ latitude: value?.latitude ?? 0, longitude: value?.longitude ?? 0, ...part });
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
          value={value?.latitude ?? null}
          onChange={(v) => v !== null && set({ latitude: v })}
        />
        <InputNumber
          aria-label="Longitude"
          placeholder="Longitude"
          min={-180}
          max={180}
          step={0.0001}
          disabled={disabled}
          value={value?.longitude ?? null}
          onChange={(v) => v !== null && set({ longitude: v })}
        />
      </Space>
      <Typography.Text type="secondary">Enter the coordinates by hand.</Typography.Text>
    </Space>
  );
}
