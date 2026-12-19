# LEGACY PROJECT AUDIT — RASEED / DDF (reference only)

Source: `DDF-main.zip`. Evidence = static reading of SQL and Dart files. No live database inspection was performed.

## Architecture
- `daftari/`: PWA (vanilla JS, layered domain/application/infrastructure) + SQL files.
- `mobile/`: Flutter app (Android/Windows), layered, offline-first (sqflite local DB + outbox sync), supabase_flutter, pdf/printing, share_plus.
- CI: `.github/workflows/mobile.yml` generates the Android shell at build time (no `android/` folder committed).

## Database (from SQL files — NOT yet verified against the live project)
| Table | Key columns / rules |
|---|---|
| customers | id, owner(auth.uid), name, phone, opening_balance, token_hash (unique), share_token (plain, owner-only RLS), deleted |
| transactions | id, owner, customer_id, type IN (debt,payment), amount>0, description, occurred_at, voided, void_reason. Trigger `freeze_tx`: amount/type/customer immutable, un-void forbidden |
| products | id, owner, name, category, unit, image_url, qty_on_hand>=0, reorder_level, cost_price, sale_price, active |
| inventory_movements | id, product_id, type IN (purchase,sale,adjustment), quantity>0, unit_cost, source_transaction_id |
| sale_items | transaction_id, product snapshot (name, quantity, unit_price, unit_cost) |
| expenses | id, title, category, amount>0, incurred_at |
| transfers | id, sender_name, sender_phone, amount>0, note, voided. Incoming money only; counted as cash |
| store_settings | owner PK, store_name, opening_cash (ignored by app), background_url, brand_color |
| storage bucket | `shop-assets` (public, 5 MB, jpeg/png/webp, owner-folder upload policy) |

Functions (SECURITY DEFINER): `statement(token)` (anon-callable), `create_customer_sale`, `create_customer_debt`, `record_stock_purchase`, trigger `restore_sale_stock_on_void`.
RLS: owner = auth.uid() on every table; movements and sale_items are read-only to clients.

## Authentication
`supabase.auth.signInWithPassword(email, password)`; session via supabase_flutter persistence. No sign-up in the app. Password recovery is not implemented in legacy.

## Business rules
- Balance = opening_balance + debts − payments (non-voided).
- Cash = payments + incoming transfers − purchase movements (qty × unit_cost) − expenses. Opening cash deliberately excluded.
- Inventory valued at weighted-average cost. Sales snapshot price and cost. Void restores stock once. Idempotency via client-generated UUIDs.

## Reusable
Money type (integer-minor-unit style), ledger calculator, outbox sync design, RPC contracts, PDF report approach.

## Gaps vs. the DUKKANATI brief (not in the legacy model)
No suppliers, no purchase invoices, no payment methods, no cash/partial-payment sale, no invoice numbers, no cost-of-goods in dashboard (data exists in sale_items.unit_cost), no barcode/SKU columns, no audit log table, no roles, no link expiry/revocation timestamps, no adjustment movements that decrease stock (adjustment is treated as additive in the void trigger).

## Known risks
1. Statement link tokens have no expiry; revocation/renewal only by replacing token_hash (needs verification of how legacy does it).
2. `share_token` stored plaintext on customers (owner-only RLS, acceptable but note).
3. `statement()` exposes opening_balance and customer id; the id is a UUID, not sequential.
4. `freeze_tx` does not lock `occurred_at`/`description`.
5. Adjustment movements cannot represent stock decreases (quantity>0, type has no 'deduction').
6. Legacy login error text conflates wrong password and unknown account.

## Needs verification (requires live read-only access)
Actual deployed schema and which migrations were applied, RLS state, whether other tables exist, auth settings (email confirmation), owner account behaviour. **Not done: no credentials or network in this session.**
