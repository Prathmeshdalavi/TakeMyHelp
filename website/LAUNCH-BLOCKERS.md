# Public launch blockers

The website must not go public while any item here is open.

## Contact form (blocker)

**No public launch until an actual enquiry delivery has been tested successfully.**

- [ ] Receiving mailbox created and tested (`support@takemyhelp.com` is unverified and not shown anywhere)
- [ ] Email service chosen and approved; keys kept server-side only
- [ ] `email` delivery mode built (today it behaves like `off`)
- [ ] A real customer enquiry and a partner registration enquiry both arrive in the mailbox
- [ ] Rate limit or CAPTCHA at the hosting layer (the built-in limit is per process and can be bypassed)
- [ ] Privacy Policy says who receives enquiries, how long they are kept, and names any email provider

## Company and legal

- [ ] Legal entity name, CIN/LLPIN and GSTIN confirmed (placeholders today)
- [ ] Legal pages reviewed and approved (drafts today)

## Content

- [ ] Vision, mission, values and commitment text on `/about` approved (marked as draft today)
- [ ] Cancellation rules decided: the app's own documents disagree (see docs/policy-draft-reference.md)
- [ ] Every "Launch se pehle bataya jayega" answer replaced with an approved policy, or kept by choice
- [ ] Photography approved (the Home hero uses icons today)
- [ ] Logo and favicon approved (text branding and no icon today)

## Site

- [ ] Domain ownership confirmed and hosting chosen (`takemyhelp.com` showed a parked page on 16 December 2026)
- [ ] Search indexing switched on (`robots` is `noindex` in `src/app/layout.tsx`)
