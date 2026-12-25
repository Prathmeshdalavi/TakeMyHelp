import { readFileSync } from "node:fs";
import { describe, expect, it } from "vitest";
import { contentSecurityPolicy, GOOGLE_MAPS_CSP, SECURITY_HEADERS } from "../security-headers";

const nginx = readFileSync("nginx.conf.template", "utf8");

/** What the Dockerfile sets when a deployment changes nothing. */
const defaults: Record<string, string> = { CSP_REFERRER_POLICY: "no-referrer" };

/** What the nginx image does at start: fills ${NAME} from the environment. Unset names become empty. */
function filled(template: string, vars: Record<string, string> = {}): string {
  return template.replace(/\$\{(CSP_[A-Z_]+)\}/g, (_, name: string) => vars[name] ?? defaults[name] ?? "");
}

describe("production server", () => {
  it.each(Object.entries(SECURITY_HEADERS))("sends %s as the tests assume", (name, value) => {
    const sent = name === "Content-Security-Policy" ? `add_header ${name} "${value}" always;` : `add_header ${name} ${value} always;`;
    expect(filled(nginx)).toContain(sent);
  });

  it("starts with the referrer policy the tests assume", () => {
    expect(readFileSync("Dockerfile", "utf8")).toContain(`CSP_REFERRER_POLICY="${defaults.CSP_REFERRER_POLICY}"`);
  });

  it("forwards the API on the same origin", () => {
    expect(nginx).toMatch(/location \/api\/ \{\s*proxy_pass \$\{API_UPSTREAM\};/);
  });

  // Without both, a backend that trusts forwarded headers refuses the dashboard as another origin.
  it("tells the backend the host and port the browser used", () => {
    expect(nginx).toContain("proxy_set_header Host $http_host;");
    expect(nginx).toContain("proxy_set_header X-Forwarded-Port $forwarded_port;");
  });

  it("keeps the security headers on every location", () => {
    // A location with its own add_header would drop the ones declared above it.
    // Server-level directives are indented by two spaces, anything inside a location by more.
    const declared = nginx.split("\n").filter((line) => line.trim().startsWith("add_header "));
    expect(declared).toHaveLength(Object.keys(SECURITY_HEADERS).length);
    for (const line of declared) expect(line.startsWith("  add_header ")).toBe(true);
    // The optional Maps Remote proxy must not break that rule either.
    expect(readFileSync("maps-remote.conf.example", "utf8")).not.toMatch(/^\s*add_header /m);
  });
});

describe("Content-Security-Policy and the Maps integration", () => {
  const withGoogle = {
    CSP_SCRIPT_EXTRA: ` ${GOOGLE_MAPS_CSP.script.join(" ")}`,
    CSP_STYLE_EXTRA: ` ${GOOGLE_MAPS_CSP.style.join(" ")}`,
    CSP_IMG_EXTRA: ` ${GOOGLE_MAPS_CSP.img.join(" ")}`,
    CSP_CONNECT_EXTRA: ` ${GOOGLE_MAPS_CSP.connect.join(" ")}`,
    CSP_FONT_DIRECTIVE: `font-src 'self' ${GOOGLE_MAPS_CSP.font.join(" ")}; `,
    CSP_WORKER_DIRECTIVE: `worker-src 'self' ${GOOGLE_MAPS_CSP.worker.join(" ")}; `,
  };

  it("is unchanged when the integration is off: only this site", () => {
    expect(SECURITY_HEADERS["Content-Security-Policy"]).toBe(
      "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; " +
        "connect-src 'self'; object-src 'none'; base-uri 'self'; form-action 'self'; frame-ancestors 'none'",
    );
    expect(SECURITY_HEADERS["Content-Security-Policy"]).not.toContain("google");
  });

  it("adds only the documented Google Maps origins when switched on, and nginx agrees", () => {
    const policy = contentSecurityPolicy({ googleMaps: true });
    expect(filled(nginx, withGoogle)).toContain(`add_header Content-Security-Policy "${policy}" always;`);
    expect(policy).toContain("script-src 'self' https://maps.googleapis.com 'wasm-unsafe-eval';");
    expect(policy).toContain("connect-src 'self' https://maps.googleapis.com https://www.gstatic.com data:;");
    expect(policy).not.toMatch(/\*(?!\.ggpht)/); // no wildcard origins except Google's own image host
    expect(policy).not.toContain("'unsafe-eval'");
    expect(policy).toContain("frame-ancestors 'none'");
  });

  it("can name one separate origin for the remote, in scripts and connections only", () => {
    const policy = contentSecurityPolicy({ mapsRemoteOrigin: "https://maps.example.test" });
    expect(policy).toContain("script-src 'self' https://maps.example.test;");
    expect(policy).toContain("connect-src 'self' https://maps.example.test;");
    expect(policy).toContain("img-src 'self' data: blob:;");
  });
});
