# Pre-release review (static, no Flutter/Dart SDK, no network)

**Nothing was compiled, analyzed or run in this review.** `flutter analyze`, `flutter test` and the APK build have
not been executed by anyone; the first CI run is the first real check. No database was touched.

## Fixed in code
1. **Lost/misreported sale (critical).** A sale + payment-at-sale group where the sale reached the server and the
   payment was then refused was reported as "rejected, nothing saved" and the whole group was dropped. The user would
   re-enter it and create a duplicate sale. Now a partly-sent group is kept as `failed` in the Sync Center and the user
   is told not to re-enter it (`repository.dart`, `app_controller.dart`).
2. **Concurrent flush** (45 s timer vs. a user save) silently returned "nothing done", leaving the new operation queued
   until the next tick. Flushes are now serialized and the later caller flushes what it queued.
3. **Replay after a crash** (server committed, app killed before the local delete): RPCs answering with a duplicate id
   (23505) are now treated as already applied, not as a failure (`remote_gateway.dart`).
4. **Silent no-op updates:** void/update/share-token updates matching no row (wrong id, RLS) counted as synced. They
   now raise an error.
5. **Pull robustness:** `sale_items` paging falls back to `transaction_id` if it has no `id` column (the audit does not prove one).
6. **Money input:** "1,500" was parsed as 1.5; now 1500. Parsing is exact (no float), more than 2 decimals is rejected.
7. **Sign-out offline** now still ends the local session. Added PGRST303 to auth-expiry detection.
8. **PDF RTL:** numbers/money/dates/Latin text are laid out LTR inside RTL cells so "-5.00 ₪" keeps its sign position.
9. **CI:** format check is mandatory (+ manual "Format code" workflow); least-privilege permissions; concurrency and
   timeouts; release job split out with write access; tag builds fail without signing secrets.
10. **Android:** package id (`com.dukkanati.dukkanati`) asserted in `tool/patch_android.py`. INTERNET permission and
    `<queries>` were already patched; no other permissions are requested. Tag builds now validate all four signing secrets, not merely the presence of a generated properties file.
11. **SQL proposals (still NOT applied):** added revoke/grant for SECURITY DEFINER functions, `paid <= total` check,
    idempotent trigger creation, and honest rollback warnings (005, 006 drop data; 004 rollback fails once
    `adjustment_out` rows exist).
12. **RASEED statement page:** replacement page prepared in `docs/statement/` (generic renderer, not run). Default URL unchanged.
13. New regression tests for items 1-3, 6 (not executed).

## Reviewed, no change needed
Balance, cash, COGS, revenue/profit separation and statement running balance are consistent with the documented
legacy rules; voided entries are excluded everywhere; Arabic locale gives RTL at app level; the launcher icon is
1024x1024 PNG (flutter_launcher_icons runs in CI).

## Pending / blockers (need you or production access)
- **First CI run:** `dart format` has never been run. Run the "Format code" workflow once (or `dart format .`) before/after
  the first push, otherwise the mandatory format step fails.
- **Dart SDK constraint `>=3.12.0`** and all dependency versions are copied from the legacy pubspec, unverified. If `pub get`
  fails, lower the SDK bound. Commit `pubspec.lock` after the first successful `pub get`.
- **Read-only checks on the live DB** (never performed): RLS policies, exact RPC signatures, whether the RPCs short-circuit
  on a repeated id, `sale_items` columns, `statement()` return shape, auth settings.
- **UPDATE:** the UI now states that balances/stock are server-confirmed only and exclude pending operations; payment-at-sale is labelled non-atomic with a safe alternative.
- **No optimistic overlay:** offline-queued sales/payments do not change balances or stock on screen until synced. Showing
  them needs a design decision (it touches the snapshot/calculation layer), so it was left alone.
- **Discarding a partial group:** the Sync Center now warns that deleting the remaining queued operations does not undo
  any earlier operation already accepted by the server (for example, a sale whose separate payment failed).
- **Partial payment-at-sale is two operations**, not atomic, until `docs/sql/001` is approved and applied.
- **Statement page:** deploy `docs/statement/` and set `STATEMENT_BASE_URL`; verify the RPC shape and run the anonymous-browser isolation test.
- **Signing:** run the keystore workflow, add the four secrets; back them up.
- **Publishable key and project URL are committed as defaults** (publishable by design, not a secret). Confirm RLS before making the repo public.
- Arabic PDF shaping and the LTR change need a visual check on a real generated PDF.
