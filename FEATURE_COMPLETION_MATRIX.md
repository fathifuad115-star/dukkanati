# Feature completion matrix
Statuses: NOT STARTED · IN PROGRESS · IMPLEMENTED (code written, never compiled/run) · TESTED · VERIFIED · BLOCKED (needs DB migration)
No feature is TESTED or VERIFIED yet.

| Area | Feature | Status | Note |
|---|---|---|---|
| Auth | Email/password login, session restore, logout, validation | IMPLEMENTED | owner-account login UNVERIFIED |
| Auth | Password recovery | IMPLEMENTED | sends email; completing it depends on Supabase redirect settings (unverified) |
| Dashboard | Metrics, periods, chart, recent lists | IMPLEMENTED | formulas in domain/calculations.dart |
| Customers | List/search/filter, add, edit, archive, details, balances, history | IMPLEMENTED | |
| Statements | PDF statement, secure link create/copy/revoke/renew | IMPLEMENTED | anonymous-browser isolation test NOT done; link page still the legacy RASEED default (replacement prepared in docs/statement, see docs/STATEMENT_PAGE.md, not deployed); Arabic PDF unverified (numbers/money now forced LTR in PDF cells, unverified visually) |
| Statements | Link expiry | BLOCKED | docs/sql/003 |
| Messaging | WhatsApp/SMS prepared messages, copy | IMPLEMENTED | no automatic sending (by design) |
| Products | CRUD-ish (add/edit/archive), margin, categories, grid/list, image upload, stock history | IMPLEMENTED | |
| Products | SKU, barcode | BLOCKED | docs/sql/002 |
| Inventory | Stock purchase (RPC), movements, valuation, low stock | IMPLEMENTED | |
| Inventory | Manual deduction, reconciliation | BLOCKED | docs/sql/004 |
| POS | Customer credit sale (RPC), cart, stock check | IMPLEMENTED | |
| POS | Payment at sale | IMPLEMENTED (LIMITED) | NOT atomic: 2 separate operations; UI labels this and advises sale first, then payment from the customer page. Atomic version BLOCKED (docs/sql/001, not approved/applied) |
| POS | Discounts, walk-in cash sale, payment methods, barcode scan | BLOCKED | docs/sql/001, 002 |
| POS | Invoice PDF/receipt share/print | IMPLEMENTED | from customer history (no invoice numbers in DB: short id shown) |
| Purchases | Stock purchase with unit cost | IMPLEMENTED | |
| Purchases | Suppliers, invoices, paid/remaining | BLOCKED | docs/sql/005 |
| Debts/Payments | Manual debt (RPC), payments, void with reason | IMPLEMENTED | corrections = void + re-enter (DB forbids edits) |
| Expenses | Add/edit/categories/filters/report | IMPLEMENTED | no delete (history kept) |
| Transfers | Incoming transfers + void | IMPLEMENTED | source/destination transfers BLOCKED (schema) |
| Reports | 10 reports + PDF/print/share | IMPLEMENTED | |
| Offline | SQLite cache, outbox, retry, sync center, idempotency | IMPLEMENTED | auto-sync on resume/45 s timer/manual; flush is serialized; partially-synced groups are kept (not discarded); duplicate-id replay of RPCs treated as applied; KNOWN LIMITATION (by design, no overlay): balances/stock always show last server-confirmed values; pending operations are NOT included. The banner and Sync Center say so explicitly |
| Security | RLS-based, no privileged keys in app | IMPLEMENTED | RLS state UNVERIFIED on live DB |
| Audit log | | BLOCKED | docs/sql/006 |
| Roles | | BLOCKED | docs/sql/007 (design only) |
| Android | Branding, icon, APK build via CI | IN PROGRESS | never built; package id guarded (com.dukkanati.dukkanati); tag builds refuse debug signing |
