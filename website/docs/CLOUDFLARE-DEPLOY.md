# Deploying the website on Cloudflare

The site is a Next.js app that runs as a Cloudflare Worker through the OpenNext adapter
(`@opennextjs/cloudflare`). The setup lives in `wrangler.jsonc` and `open-next.config.ts`.

## Cloudflare project settings (Workers & Pages, connected to GitHub)

| Setting | Value |
|---|---|
| Repository | `Prathmeshdalavi/helper-app` |
| Production branch | `feature/website` until the website is merged, then `main` |
| Root directory (Path) | `/website` |
| Build command | `npx @opennextjs/cloudflare build` |
| Deploy command | `npx @opennextjs/cloudflare deploy` |
| Variable | `NODE_VERSION` = `22` |
| Preview builds | off |

The Worker name in `wrangler.jsonc` (`takemyhelp`) must match the Cloudflare project name.
The Cloudflare GitHub app must have access to the `helper-app` repository.

## Safe defaults in production

- The contact form stays off: `CONTACT_DELIVERY` is not set, and "local" never applies to a production build.
- The site is `noindex` until launch (see `LAUNCH-BLOCKERS.md`).
- No secrets are needed in the frontend or in this project's variables.

## Checking a build locally

```powershell
npm run preview    # builds for Workers and serves it locally with wrangler
```

`npm run deploy` builds and deploys from a machine that is signed in to Cloudflare; the normal route is a push.
