# Test report

## Latest verified CI

- **PR #7**, commit `29d23463ea642049a2276c070cd0481eba1543cd`, run [51319376748](https://github.com/fathifuad115-star/dukkanati/actions/runs/51319376748): Format, Flutter Analyze, Flutter Tests, and APK job **PASS**. Release job **SKIPPED** because this was not a version-tag build.
- **Post-merge `main`**, commit `3681728787762407a2ad3edff2a5567e4fedad3c`, run [51323554831](https://github.com/fathifuad115-star/dukkanati/actions/runs/51323554831): verify **PASS**. APK job **FAIL** at `Require signing secrets on main`, before APK build. The repository currently has no Actions secrets; the workflow requires all four `ANDROID_*` signing secrets. Release job **SKIPPED**.
- Flutter and Dart are unavailable in the local workstation PATH; results above came from GitHub Actions.

## Automated test coverage

The `flutter test --reporter expanded` step passed in the PR run. The test directory includes:

- `calculations_test.dart`, `money_format_test.dart`, and `statement_test.dart`
- `repository_test.dart`, `single_flight_test.dart`, `sync_scope_test.dart`, and `remote_gateway_error_test.dart`
- `reports_login_test.dart`, `initial_data_screen_test.dart`, `launch_test.dart`, `preferences_test.dart`, and `theme_test.dart`

The successful suite verifies the committed tests only. It does not verify live Supabase behavior or device-only behavior.

## Not verified by CI

- Real Supabase login with the owner account, live RLS/storage policies, RPC behavior, and statement-link isolation/expiry.
- APK installation and SQLite behavior on a physical Android device.
- Visual Arabic PDF shaping and statement page behavior against the production RPC.
- A production release-signed APK. Main’s APK job is currently gated by missing signing secrets; the PR APK job is not evidence of production signing.
