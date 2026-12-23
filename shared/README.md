# Shared resources

Language-neutral contracts that the backend, mobile app and admin web must agree
on. Code lives in each app; these files are the reference they are kept in sync with.

- `contracts/` JSON: roles, booking statuses, error codes.
- `env/variables.md` every environment variable, who reads it, where it is set.

When you change a contract, update the backend enum, the Flutter enum and the
admin TypeScript type in the same pull request.

## Maps contract

`docs/maps-api-contract.md` is the agreement with the independently deployed Maps Module. Its TypeScript form is
`admin-web/src/features/maps/contract.ts`, its Dart form `mobile/packages/takemyhelp_maps_host`. Change all three
in the same pull request and raise the contract version when an older module would break.
