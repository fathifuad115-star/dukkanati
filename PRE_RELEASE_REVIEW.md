# Pre-release review (source review + GitHub Actions evidence)

Reviewed after PR #7 was merged to `main` at `3681728787762407a2ad3edff2a5567e4fedad3c`.
No production database or Supabase settings were accessed or modified. GitHub Actions results are recorded in
`TEST_REPORT.md`; live Supabase and physical-device behavior remain unverified.

## Changes and protections in the repository

1. Partly-sent outbox groups remain visible as failed, preventing a user from re-entering a sale whose separate
   immediate payment failed.
2. Outbox flushes are serialized; a later caller waits and flushes the operations it queued.
3. RPC replay handling treats a 23505 as success only when its details match the exact expected operation ID.
   Unrelated unique violations remain failures (`remote_gateway.dart`; regression tests passed in CI).
4. Updates and void operations that match no row raise an error instead of being counted as synced.
5. `sale_items` paging falls back to `transaction_id` if ordering by `id` fails with 42703.
6. Money input parsing handles thousands separators and rejects unsupported precision.
7. Offline sign-out ends the local session. Pending outbox data remains stored by owner.
8. CI runs formatting, analysis, tests, and APK builds; release signing requires all four configured secrets.
9. The Android package ID is guarded by `tool/patch_android.py`.
10. SQL files under `docs/sql/` are proposals only; none have been applied.

## Static review findings

- The app configuration contains the intended Supabase URL and a `sb_publishable_` client key. A tracked-file search
  found no service-role or `sb_secret` key.
- SQLite cache and outbox are stored in the app database directory. Cache keys and outbox reads are owner-scoped;
  sign-out clears active in-memory state while durable per-owner outbox data remains on disk.
- The manifest is generated in CI. `tool/patch_android.py` currently does not specify a backup policy. Android's
  [documented default `allowBackup` value is `true`](https://developer.android.com/guide/topics/manifest/application-element#allowbackup); choosing exclusions or disabling backup can affect recovery of unsynced
  outbox data, so no backup setting was changed in this review.
- Share tokens are generated from 32 cryptographically secure random bytes and a SHA-256 hash is sent for storage.
  Expiry and server-side validation cannot be confirmed without the live `statement()` definition.
- Sale and immediate payment remain two ordered operations, not one server transaction. The SQL proposal in
  `docs/sql/001_sale_with_payment.sql` is not safe to apply until the live sale RPC definition and constraints are
  read and the migration is approved.

## Pending / blockers

- **Main APK build:** the post-merge run passed Format, Analyze, and Tests, but stopped at `Require signing secrets on
  main` before building. The repository has zero Actions secrets; the workflow requires `ANDROID_KEYSTORE_BASE64`,
  `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, and `ANDROID_KEY_PASSWORD`. Add them following `docs/SIGNING.md`.
  No signing values were created or inspected here.
- **Live Supabase read-only review:** RLS policies, storage policies, SECURITY DEFINER grants, exact RPC definitions and
  replay behavior, statement return shape/expiry, and auth settings need access to the actual project. Existing SQL
  and audit notes are file-derived only; no SQL was executed. Metadata-only queries are in
  `docs/SQL_SECURITY_READ_ONLY_CHECKS.md`.
- **Statement page:** `docs/statement/` is not confirmed deployed; the app still defaults to the legacy URL. Confirm
  the live RPC response and run an anonymous-browser isolation test before switching deployment.
- **Device/UI:** physical Android installation, SQLite behavior on-device, Arabic PDF shaping, and end-to-end statement
  sharing remain unverified. Browser control was unavailable in this session.

See `TEST_REPORT.md` for the exact CI run IDs and results.
