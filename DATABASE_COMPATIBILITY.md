# DATABASE COMPATIBILITY

Status key: **FILE-DERIVED** = read from legacy SQL, not confirmed on the live project. **UNVERIFIED** = unknown.

- Supabase project: existing one (URL in `lib/core/config`, publishable key only; supplied via `--dart-define`). No new project. No service-role key anywhere.
- Tables/functions/RLS: see LEGACY_PROJECT_AUDIT.md — all FILE-DERIVED.
- Auth: email+password against existing accounts; no account creation, no password reset by the app. UNVERIFIED against the real owner account.
- Decision: v1 uses only existing tables and RPCs (`create_customer_sale`, `create_customer_debt`, `record_stock_purchase`, `statement`). No migration is applied.
- Features that need new schema (proposals only, NOT applied, require owner approval and a read-only check first): cash/partial-payment sales with payment method, suppliers and purchase invoices, SKU/barcode columns, audit log, statement-link expiry, roles.
- Gateway assumptions made explicit in code: `sale_items` may lack an `id` column (paging falls back to `transaction_id` on SQLSTATE 42703); updates that match no row now raise an error instead of counting as synced; RPC replays with a duplicate id (23505) count as applied. Whether the three RPCs themselves short-circuit on a repeated id is UNVERIFIED (legacy SQL is not in this repository).
- RPC parameter names (`p_transaction_id`, `p_customer_id`, `p_items`, `p_additional_amount`, `p_description`, `p_occurred_at`, `p_movement_id`, `p_product_id`, `p_quantity`, `p_unit_cost`, `p_note`) are carried over from the legacy app and could not be re-checked against the live database.
- Required first step when access exists: run read-only queries on `information_schema` and `pg_policies` to confirm the above.
