-- Unlocks: suppliers, purchase invoices, paid/remaining, supplier balances. Additive tables only.
create table if not exists public.suppliers (
  id uuid primary key, owner uuid not null default auth.uid() references auth.users(id),
  name text not null, phone text, archived boolean not null default false, created_at timestamptz not null default now());
create table if not exists public.purchase_invoices (
  id uuid primary key, owner uuid not null default auth.uid() references auth.users(id),
  supplier_id uuid references public.suppliers(id), total numeric(12,2) not null check (total >= 0),
  paid numeric(12,2) not null default 0 check (paid >= 0), check (paid <= total), occurred_at timestamptz not null default now(),
  note text, created_at timestamptz not null default now());
alter table public.suppliers enable row level security;
alter table public.purchase_invoices enable row level security;
create policy suppliers_owner on public.suppliers for all using (owner = auth.uid()) with check (owner = auth.uid());
create policy purchase_invoices_owner on public.purchase_invoices for all using (owner = auth.uid()) with check (owner = auth.uid());
-- Linking invoice lines to inventory_movements needs an RPC like record_stock_purchase (not drafted here).
-- ROLLBACK DESTROYS DATA: dropping these tables deletes every supplier and invoice entered since. Export first; prefer
--   leaving the tables in place and hiding the feature.
--   drop table public.purchase_invoices; drop table public.suppliers;
