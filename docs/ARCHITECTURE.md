# Architecture
```
lib/
  core/         config, money (int cents), format, errors, theme (brand tokens), shared widgets, launch (WhatsApp/SMS), pdf actions
  domain/       models (immutable), calculations (balances, metrics), statement + token, reports, message templates   (pure Dart)
  data/         ports.dart (LocalPort/RemotePort), local_store (sqflite outbox+cache), remote_gateway (Supabase), repository (offline-first)
  application/  app_controller (ChangeNotifier: auth, snapshot, actions)
  features/     auth, home, dashboard, customers, products, inventory, sales(POS), expenses, transfers, reports, settings
  pdf/          Arabic RTL PDFs (statement, invoice, reports)
```
- **Writes**: UI → controller builds `OutboxEntry` (id = idempotency key) → repository enqueues in SQLite → flush sends via existing RPC/table → on success the entry is removed and data re-pulled.
- **States shown to the user**: saved locally/waiting (pending) · synced (entry gone, "last sync" time) · failed/blocked (Sync Center, retry or discard).
- **Interactive rejection**: if the server refuses an operation the user just submitted (e.g. insufficient stock) and NOTHING of its group reached the server, the group is discarded and the reason shown. If part of the group was already confirmed (sale saved, payment refused), the rest stays in the queue as `failed` and the user is told not to re-enter it.
- **Flush** is serialized: a second caller waits for the running flush, then flushes what it queued. RPC replays that hit the id primary key (23505) count as already applied.
- **Not implemented**: an optimistic overlay of queued operations. Screens show ONLY server-confirmed values; the banner and Sync Center state that pending operations are not included, so unsynced and confirmed numbers are never mixed.
- **Business logic stays on the server**: sales, debts and stock purchases call `create_customer_sale`, `create_customer_debt`, `record_stock_purchase`. Payments/voids/expenses/transfers use the legacy tables directly (as the legacy app does); the DB trigger forbids editing amounts, so corrections are void + re-enter.
- Deviation from brief: no Riverpod/go_router/get_it — a small `ChangeNotifier` + `InheritedNotifier` and plain `Navigator` were chosen to avoid unverifiable package versions offline. Layering (domain/data/application/UI) and ports make swapping straightforward.
