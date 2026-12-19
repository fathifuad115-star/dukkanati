-- Unlocks: audit trail for financial changes (append-only).
create table if not exists public.audit_log (
  id bigint generated always as identity primary key, owner uuid not null, table_name text not null,
  row_id text, action text not null, old_row jsonb, new_row jsonb, at timestamptz not null default now(), actor uuid default auth.uid());
alter table public.audit_log enable row level security;
create policy audit_log_read on public.audit_log for select using (owner = auth.uid());
create or replace function public.audit_row() returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into public.audit_log(owner, table_name, row_id, action, old_row, new_row)
  values (coalesce(new.owner, old.owner), tg_table_name, coalesce(new.id, old.id)::text, tg_op,
          case when tg_op='INSERT' then null else to_jsonb(old) end, case when tg_op='DELETE' then null else to_jsonb(new) end);
  return coalesce(new, old);
end $$;
drop trigger if exists audit_transactions on public.transactions;
create trigger audit_transactions after insert or update or delete on public.transactions for each row execute function public.audit_row();
drop trigger if exists audit_expenses on public.expenses;
create trigger audit_expenses after insert or update or delete on public.expenses for each row execute function public.audit_row();
-- NOTE: the function is SECURITY DEFINER; run `revoke all on function public.audit_row() from public, anon, authenticated;`
--   (triggers do not need EXECUTE rights). Row-level audit adds write cost to every transaction insert.
-- ROLLBACK (triggers first; dropping the table DELETES the audit history, export it first):
--   drop trigger audit_transactions on public.transactions; drop trigger audit_expenses on public.expenses;
--           drop function public.audit_row(); drop table public.audit_log;

revoke all on function public.audit_row() from public, anon, authenticated;
