# Worker location and job-offer push: setup and release

Status on 2026-12-24. Code and automated tests are done; the items below still need a person, an account or a device.
The server side is on `feature/location-intelligence`; the worker app changes are on the branch holding this file.

## Turning push on (blocked: needs Firebase)

1. Create a Firebase project and add the worker app (`com.takemyhelp.worker`, Android and iOS).
2. Server: download a service account key, keep it outside the repository, and set
   `providers.push=fcm` and `providers.fcm.credentials-file=<path>`.
3. App: build with `--dart-define` values `FIREBASE_API_KEY`, `FIREBASE_APP_ID`, `FIREBASE_PROJECT_ID` and
   `FIREBASE_SENDER_ID`. Without them the app builds and works, with no push.
4. iOS only: create an APNs key in the Apple developer account, upload it to Firebase, and in Xcode add the
   Push Notifications capability.

The offer text in Hindi and Marathi needs a native speaker's review.

## Android check on a real phone

Use a phone with the app pointed at a test backend. Record each result.

1. Sign in, go online, accept the disclosure, allow location and notifications.
2. The persistent location notification is shown.
3. Lock the screen for 10 minutes. `experts.location_at` keeps moving about every 15 seconds.
4. Minimise the app, then walk 200 m or more. The stored position follows.
5. With push configured, book a visit: the offer arrives locked, minimised and in the foreground. Tapping opens it.
6. Tap an offer after it expired: the app says it is no longer available.
7. Go offline: the notification disappears and `location_at` stops moving. Repeat for sign out and for
   revoking the permission.
8. Deny notifications and go online: note what the worker is told and whether updates continue.
9. Note the battery used over one hour online.

## Results on a real phone: 2026-12-24

moto g06 power, Android 15, debug build, test backend on the development computer reached over USB.

| Check | Result |
|---|---|
| Disclosure, permission prompts, persistent notification | Passed |
| App minimised for 2 minutes | Passed, updates continued |
| Screen locked for 5 minutes | Passed, gaps averaged 14.7 s, longest 15.7 s |
| Go offline | Passed, GPS request released and notification removed |
| Sign out | Passed, same, and the server session was revoked |
| Permission revoked while online | Updates stopped; the server still showed the worker online |
| Permission refused on reopening | "Location is blocked" shown; the home card still said Online |

Not checked: walking or any movement, battery use, Doze (the phone was charging over USB), notifications
refused, push, and anything on iOS.

### Follow-up fix: blocked location and card wording (2026-12-24)

Both findings are fixed in code and automated tests, and were re-checked on a phone on 25 December 2026.

- Server (`feature/location-intelligence`): a new offer, and a place in the customer's instant-helper list, now
  need a position newer than `allocation.location-fresh-seconds` (60 s). This also covers a closed or killed
  app, which cannot report anything. The worker's `online` flag is not changed by the server.
- Worker app: when permission is refused or removed, it goes offline and says why. It does not do this during
  a visit, and retries if the server cannot be reached. Going online again asks again.
- Location switched off, no fix or a rough fix: the worker stays online, the card says
  "Not getting job requests", and offers resume by themselves once a usable position arrives.
- The card now says "Your location is shared while you are online, if your phone allows it".
- Tests: backend 294 passed; worker app analyze clean, 98 passed, 2 skipped; both apps' live tests passed.

The customer's nearby list uses the shorter of `platform.nearby.fresh-for` and `allocation.location-fresh-seconds`,
so it drops a silent worker when new offers stop (fixed 25 December 2026). Still true: an administrator can assign a
visit by hand to an online worker with no current position.

Re-checked on the phone on 25 December 2026 and passed: see the 2D device checklist in
[development-roadmap.md](development-roadmap.md).

## iOS check (blocked: needs a Mac, Xcode and an iPhone)

Build and sign the worker app, then repeat the Android list. Also confirm the blue location indicator appears
while the app is in the background, and that updates continue with the screen locked.

## Before store release

- The website privacy policy (`website/src/app/privacy/page.tsx`) is an empty draft. It must be written and
  legally reviewed. It has to say: the worker app collects precise location in the background only while the
  worker is online or on a visit; why (offers, arrival check, customer's view of who is nearby); that customers
  see a first name, rating and rounded distance, never coordinates; that history is deleted after 30 days
  (`locationRetention`). If live tracking is ever switched on, it also has to say that the customer of the current
  booking can see the exact position of a worker who agreed to it (see
  [maps-integration-setup.md](maps-integration-setup.md)). The policy also says that the latest position is kept
  until it is replaced or the account is erased; and that Google Firebase delivers notifications.
- Google Play: declare the `location` foreground service type with a demonstration video, and fill in Data
  Safety (precise location, device identifiers, app functionality). `ACCESS_BACKGROUND_LOCATION` is not requested.
- App Store: background location justification and privacy labels.

## Known limits

- A worker whose fixes are all wider than 50 m, for example deep indoors, gets no new offers.
- Arrival distance is checked only when a position under 60 seconds old is known. A worker with location off
  can still mark arrival.
- Push delivery is at least once. The same offer replaces its own notification on the phone.
- `FcmPush` sends one request at a time inside the outbox round. Revisit before large volumes.
- JSON request bodies have no explicit size limit beyond the server's parser limits.
