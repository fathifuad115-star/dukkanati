# Test report
**Nothing has been executed.** The authoring environment had no Flutter/Dart SDK and no network.

| Suite (test/) | Contents | Executed? |
|---|---|---|
| money_format_test.dart | Money, parsing Arabic digits, formatting, WhatsApp numbers, error classification; NEW: thousands separators ("1,500"), exact parsing, >2 decimals rejected | NO |
| calculations_test.dart | balances, revenue vs cash vs profit separation, COGS, cash rule, period filter | NO |
| statement_test.dart | statement balances, token randomness, hash = DB transform, message templates | NO |
| repository_test.dart | outbox: offline keeps pending, failure blocks group, rejection discards, retry, idempotent enqueue, owner scoping, cache; NEW: partly-sent group kept as failed, concurrent flush sends once, op queued mid-flush is sent, auth expiry keeps queue | NO |
| reports_login_test.dart | all reports build, login validation widget tests | NO |

Not covered by any test (needs real environment): real Supabase login with the owner account, RLS behavior, RPC calls,
statement-link isolation in an anonymous browser, PDF Arabic shaping, APK install, sqflite on device.
Expected results will be recorded here only after the CI run (copy the log summary).
