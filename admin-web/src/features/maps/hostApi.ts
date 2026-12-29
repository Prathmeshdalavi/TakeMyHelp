import { api, ApiError } from "@/api/client";
import { MAPS_CONTRACT_VERSION, MAPS_READABLE_PATHS, type MapsApiError, type MapsHostApi, type MapsHostContext, type MapsQuery } from "./contract";

const allowed: readonly string[] = MAPS_READABLE_PATHS;

function describe(error: unknown): MapsApiError {
  if (error instanceof ApiError) return { status: error.status, code: error.code, message: error.message };
  return { status: 0, code: "UNKNOWN", message: "The request could not be completed." };
}

/**
 * What the remote can ask of the backend. The host's client adds the bearer token itself, so the token
 * never crosses this boundary, and only the listed read-only paths work.
 */
export function createMapsHostApi(get: typeof api.get = api.get): MapsHostApi {
  return {
    async get<T>(path: string, query?: MapsQuery): Promise<T> {
      if (!allowed.includes(path)) {
        throw { status: 403, code: "PATH_NOT_ALLOWED", message: "The map may not read that." } satisfies MapsApiError;
      }
      try {
        return await get<T>(path, query);
      } catch (error) {
        throw describe(error);
      }
    },
  };
}

export function createMapsContext(role: string | null, permissions: readonly string[]): MapsHostContext {
  return { contractVersion: MAPS_CONTRACT_VERSION, role, permissions: [...permissions], locale: "en-IN" };
}
