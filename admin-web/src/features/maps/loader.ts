import { getInstance, init, loadRemote, registerRemotes } from "@module-federation/runtime";
import { MAPS_CONTRACT_VERSION, type MapsComponentName, type MapsManifest, type MapsRemoteExports } from "./contract";

const HOST_NAME = "takemyhelp_admin";
const REMOTE_NAME = "maps";
const TIMEOUT_MS = 10_000;

export class MapsRemoteError extends Error {
  constructor(
    message: string,
    readonly kind: "unavailable" | "timeout" | "incompatible",
  ) {
    super(message);
    this.name = "MapsRemoteError";
  }
}

let registeredEntry: string | null = null;

function register(entry: string) {
  if (registeredEntry === entry) return;
  if (!getInstance()) init({ name: HOST_NAME, remotes: [] });
  registerRemotes([{ name: REMOTE_NAME, entry, type: "module" }], { force: true });
  registeredEntry = entry;
}

function withTimeout<T>(work: Promise<T>, ms: number): Promise<T> {
  let timer: ReturnType<typeof setTimeout>;
  const late = new Promise<never>((_, reject) => {
    timer = setTimeout(() => reject(new MapsRemoteError("The map took too long to load.", "timeout")), ms);
  });
  return Promise.race([work, late]).finally(() => clearTimeout(timer));
}

type Loaded<T> = { default?: T } & Partial<T>;

async function expose<T>(name: string): Promise<T | null> {
  const module = await loadRemote<Loaded<T>>(`${REMOTE_NAME}/${name}`);
  if (!module) return null;
  return (module.default ?? (module as unknown as T)) as T;
}

/**
 * Loads one component from the Maps Remote after checking that it speaks this contract version.
 * Every failure is a MapsRemoteError, so the caller can show the fallback.
 */
export async function loadMapsComponent<K extends MapsComponentName>(
  name: K,
  entry: string,
  timeoutMs = TIMEOUT_MS,
): Promise<MapsRemoteExports[K]> {
  try {
    return await withTimeout(
      (async () => {
        register(entry);
        const manifest = await expose<MapsManifest>("manifest");
        if (!manifest || manifest.contractVersion !== MAPS_CONTRACT_VERSION) {
          throw new MapsRemoteError(
            `The map module uses contract ${manifest?.contractVersion ?? "unknown"}, this dashboard needs ${MAPS_CONTRACT_VERSION}.`,
            "incompatible",
          );
        }
        const component = await expose<MapsRemoteExports[K]>(name);
        if (!component) throw new MapsRemoteError(`The map module has no ${name}.`, "unavailable");
        return component;
      })(),
      timeoutMs,
    );
  } catch (error) {
    if (error instanceof MapsRemoteError) throw error;
    throw new MapsRemoteError("The map module could not be loaded.", "unavailable");
  }
}
