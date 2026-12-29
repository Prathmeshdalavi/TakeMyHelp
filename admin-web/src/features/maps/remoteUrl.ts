export type MapsRemoteConfig =
  | { enabled: false; reason: "empty" | "invalid" }
  | { enabled: true; entry: string; sameOrigin: boolean };

/**
 * Decides whether the Maps integration is on. Empty means off. Accepted: a path on this site such as
 * /maps-remote/remoteEntry.js (preferred, behind the reverse proxy), or an https:// URL. Plain http is
 * accepted only for localhost. Anything else, including javascript: and data: URLs, is refused.
 * The Content-Security-Policy still decides which origins the browser may load from.
 */
export function resolveMapsRemote(raw: string | undefined, pageOrigin: string): MapsRemoteConfig {
  const value = (raw ?? "").trim();
  if (!value) return { enabled: false, reason: "empty" };
  if (value.startsWith("//")) return { enabled: false, reason: "invalid" };
  try {
    if (value.startsWith("/")) {
      return { enabled: true, entry: new URL(value, pageOrigin).href, sameOrigin: true };
    }
    const url = new URL(value);
    const local = url.hostname === "localhost" || url.hostname === "127.0.0.1" || url.hostname === "[::1]";
    if (url.protocol !== "https:" && !(url.protocol === "http:" && local)) {
      return { enabled: false, reason: "invalid" };
    }
    if (url.username || url.password) return { enabled: false, reason: "invalid" };
    return { enabled: true, entry: url.href, sameOrigin: url.origin === pageOrigin };
  } catch {
    return { enabled: false, reason: "invalid" };
  }
}
