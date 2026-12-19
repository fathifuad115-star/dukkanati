# Statement page (RASEED dependency)

**Problem:** `Config.statementBaseUrl` defaults to the legacy RASEED/DDF GitHub Pages site. Customer
statement links therefore depend on a repository that DUKKANATI does not own or control.

**What is isolated:** the dependency is one constant (`STATEMENT_BASE_URL`) and nothing else; token
generation/hash/URL building live in `lib/domain/statement.dart` and are covered by tests.

**Prepared replacement:** `docs/statement/index.html` — a static page that calls the existing public RPC
`statement(p_token)` with the publishable key. It renders the response *generically* because the RPC's return
shape is not in this repository (not invented). It has NOT been run against the live database.

**To switch (needs the owner, not done here):**
1. Verify the return shape read-only: `select pg_get_functiondef('public.statement(text)'::regprocedure);`
   (confirm the exact signature first) and replace `render()` with a proper layout.
2. Publish `docs/statement/` over HTTPS (GitHub Pages) and test with a real token and with an invalid one.
3. Build with `--dart-define=STATEMENT_BASE_URL=https://<host>/<path>/`.
Until then the legacy default stays so existing links keep working.
