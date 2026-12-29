import { CoordinateFallback } from "./CoordinateFallback";
import type { LatLng } from "./contract";
import { MapsRemote } from "./MapsRemote";

interface Props {
  value: LatLng | null;
  onChange: (value: LatLng | null) => void;
  disabled?: boolean;
}

/** A location input: the map picker when the Maps Remote is on and healthy, otherwise plain coordinates. */
export function LocationField({ value, onChange, disabled }: Props) {
  return (
    <MapsRemote
      name="LocationPicker"
      props={{ value, onChange, disabled }}
      fallback={<CoordinateFallback value={value} onChange={onChange} disabled={disabled} />}
    />
  );
}
