# Takemyhelp website

Next.js, TypeScript, Tailwind. Node 22.12 or newer. See [LAUNCH-BLOCKERS.md](LAUNCH-BLOCKERS.md).

```bash
npm ci
npm run dev        # contact form off: "Contact form is not available yet."
npm test
npm run typecheck
npm run build
```

To try the form locally, copy `.env.example` to `.env.local` and set `CONTACT_DELIVERY=local`.
Nothing is sent or stored in that mode, and production builds ignore it.
