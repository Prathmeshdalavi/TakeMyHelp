import { Alert, Spin } from "antd";
import { Component, useEffect, useMemo, useState, type ComponentType, type ReactNode } from "react";
import { env } from "@/config/env";
import { useSession } from "@/features/auth/store";
import type { MapsComponentName, MapsComponentProps, MapsRemoteExports } from "./contract";
import { createMapsContext, createMapsHostApi } from "./hostApi";
import { loadMapsComponent } from "./loader";
import { resolveMapsRemote } from "./remoteUrl";

type Status = "disabled" | "loading" | "ready" | "failed";

class Crash extends Component<{ onCrash: () => void; children: ReactNode }, { crashed: boolean }> {
  state = { crashed: false };
  static getDerivedStateFromError() {
    return { crashed: true };
  }
  componentDidCatch() {
    this.props.onCrash();
  }
  render() {
    return this.state.crashed ? null : this.props.children;
  }
}

interface Props<K extends MapsComponentName> {
  name: K;
  /** Everything except what the host supplies itself (host, context). */
  props: Omit<MapsComponentProps[K], "host" | "context">;
  /** Shown when the integration is off, while it is unavailable, and next to the notice. */
  fallback: ReactNode;
}

/**
 * Shows a component from the Maps Remote, or the fallback. Off when VITE_MAPS_REMOTE_URL is empty.
 * A remote that is slow, missing, on another contract version, or that crashes only costs the map:
 * the fallback stays usable.
 */
export function MapsRemote<K extends MapsComponentName>({ name, props, fallback }: Props<K>) {
  const config = useMemo(() => resolveMapsRemote(env.mapsRemoteUrl, window.location.origin), []);
  const me = useSession((s) => s.me);
  const [status, setStatus] = useState<Status>(config.enabled ? "loading" : "disabled");
  const [Remote, setRemote] = useState<ComponentType<MapsComponentProps[K]> | null>(null);
  const host = useMemo(() => createMapsHostApi(), []);
  const context = useMemo(() => createMapsContext(me?.role ?? null, me?.permissions ?? []), [me]);

  useEffect(() => {
    if (!config.enabled) return;
    let current = true;
    setStatus("loading");
    loadMapsComponent(name, config.entry)
      .then((component) => {
        if (!current) return;
        // A function in state would be called as an updater, so it is wrapped.
        setRemote(() => component as MapsRemoteExports[K] as ComponentType<MapsComponentProps[K]>);
        setStatus("ready");
      })
      .catch(() => current && setStatus("failed"));
    return () => {
      current = false;
    };
  }, [config, name]);

  if (status === "disabled") return <>{fallback}</>;
  if (status === "loading") return <Spin tip="Loading map…">{fallback}</Spin>;
  if (status === "failed" || !Remote) {
    return (
      <>
        <Alert type="warning" showIcon style={{ marginBottom: 8 }} message="The map is unavailable right now." description={name === "ZoneMap" ? "Zones are still listed and edited on this page." : "You can still enter the location by hand."} />
        {fallback}
      </>
    );
  }
  const all = { ...props, host, context } as unknown as MapsComponentProps[K];
  return (
    <Crash onCrash={() => setStatus("failed")}>
      <Remote {...all} />
    </Crash>
  );
}
