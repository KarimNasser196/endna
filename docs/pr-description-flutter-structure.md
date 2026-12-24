# PR: Establish Endna Flutter project structure

## Summary

- Create one Flutter codebase with customer and restaurant Android flavors and a Flutter Web admin entrypoint.
- Apply the project engineering rules from `CLAUDE.md`.
- Structure features as `presentation → domain → data`.
- Use Cubit/Bloc, use cases, `get_it`, `ApiResult<T>`, and typed `Failure` classes.
- Add demo data sources behind repository interfaces so Supabase can replace them without rewriting screens.
- Add customer ordering and wallet-payment flows.
- Add restaurant order/payment-review and commission-wallet flows.
- Add responsive Flutter Web admin dashboard shell.
- Add Supabase and Firebase initialization guards without hardcoded secrets.
- Add domain/data/widget tests.

## Architecture notes

- Cubits depend only on use cases.
- Domain layer has no Flutter imports.
- Money is stored as integer piasters.
- Order status and payment status are separate enums.
- Commission is calculated from food subtotal, excluding delivery fee.
- Demo order creation is idempotent by key.
- No Freezed or build_runner.

## Verification

- `dart format lib test`
- `flutter analyze` — no issues
- `flutter test` — all tests passed
- `flutter build web --release -t lib/main_admin.dart` — passed

## Follow-ups

- Create Supabase and Firebase projects under the owner's accounts.
- Add Schema SQL, RLS, and RPC functions.
- Replace demo data sources with Supabase implementations.
- Configure FlutterFire/FCM for both Android flavors.
- Test restaurant notifications on physical Android devices.
