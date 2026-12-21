# takemyhelp_maps_host

The host half of the Maps contract (see `docs/maps-api-contract.md`). It is what a Flutter app hands to the
independently developed Maps package: a read-only, allow-listed way to ask the backend for data, plus a
little context. It contains **no access token and no Google key**, and it cannot read either: the app
builds it around its own authenticated `Backend`, which adds the token itself.

This package is part of this repository. The Maps package itself is not: it lives in the Maps Module
repository and is added to an app as a Git dependency (staging, production) or a local path (development).
See `docs/maps-integration-setup.md`.

Run its tests with `dart test` from this folder.
