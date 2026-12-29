// The headers the production server sends (nginx.conf.template must match; a test checks it). The
// preview server sends them too, so the browser tests run under the same Content Security Policy.

/**
 * What the Google Maps JavaScript API needs, per Google's CSP guide. Nothing here is allowed unless the
 * Maps integration is switched on at deploy time (see docs/maps-integration-setup.md).
 */
export const GOOGLE_MAPS_CSP = {
  // 'wasm-unsafe-eval' lets the map compile its WebAssembly (without it there are no labels). It does not allow eval().
  script: ["https://maps.googleapis.com", "'wasm-unsafe-eval'"],
  // www.gstatic.com serves data the map fetches to draw itself (without it the map stays blank).
  // data: the map fetches a tiny inline image to test what the browser supports.
  connect: ["https://maps.googleapis.com", "https://www.gstatic.com", "data:"],
  img: ["https://maps.gstatic.com", "https://maps.googleapis.com", "https://*.ggpht.com"],
  style: ["https://fonts.googleapis.com"],
  font: ["https://fonts.gstatic.com"],
  worker: ["blob:"],
} as const;

export interface CspExtras {
  /** One https origin to load the Maps Remote from, only when it is not served through /maps-remote/. */
  mapsRemoteOrigin?: string;
  googleMaps?: boolean;
}

/** The default policy has no extra origins: the dashboard, its API and the Maps Remote (same path) are 'self'. */
export function contentSecurityPolicy(extras: CspExtras = {}): string {
  const remote = extras.mapsRemoteOrigin ? [extras.mapsRemoteOrigin] : [];
  const g = extras.googleMaps ? GOOGLE_MAPS_CSP : { script: [], connect: [], img: [], style: [], font: [], worker: [] };
  const list = (...parts: readonly (readonly string[])[]) => parts.flat().map((origin) => ` ${origin}`).join("");
  return (
    `default-src 'self'; script-src 'self'${list(remote, g.script)}; style-src 'self' 'unsafe-inline'${list(g.style)}; ` +
    `img-src 'self' data: blob:${list(g.img)}; connect-src 'self'${list(remote, g.connect)}; ` +
    `${g.font.length ? `font-src 'self'${list(g.font)}; ` : ""}${g.worker.length ? `worker-src 'self'${list(g.worker)}; ` : ""}` +
    "object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'"
  );
}

export const SECURITY_HEADERS = {
  "X-Content-Type-Options": "nosniff",
  "X-Frame-Options": "DENY",
  "Referrer-Policy": "no-referrer",
  "Content-Security-Policy": contentSecurityPolicy(),
};
