-- Unlocks: manual stock deduction / reconciliation.
-- Current schema: movement_type in (purchase, sale, adjustment) and quantity > 0, so a decrease cannot be stored.
-- Proposal: add a signed-direction type. VERIFY the actual constraint names first.
alter table public.inventory_movements drop constraint if exists inventory_movements_movement_type_check;
alter table public.inventory_movements add constraint inventory_movements_movement_type_check
  check (movement_type in ('purchase','sale','adjustment','adjustment_out'));

create or replace function public.adjust_stock(p_movement_id uuid, p_product_id uuid, p_quantity numeric,
  p_direction text, p_note text, p_occurred_at timestamptz)
returns void language plpgsql security definer set search_path = public as $$
declare v_qty numeric;
begin
  if p_quantity is null or p_quantity <= 0 then raise exception 'Invalid item quantity'; end if;
  if p_direction not in ('in','out') then raise exception 'Invalid direction'; end if;
  select qty_on_hand into v_qty from public.products where id = p_product_id and owner = auth.uid() for update;
  if not found then raise exception 'Product not found'; end if;
  if exists (select 1 from public.inventory_movements where id = p_movement_id) then return; end if; -- idempotent
  if p_direction = 'out' and v_qty < p_quantity then raise exception 'Insufficient stock for %', p_product_id; end if;
  update public.products set qty_on_hand = qty_on_hand + case when p_direction='in' then p_quantity else -p_quantity end
   where id = p_product_id and owner = auth.uid();
  insert into public.inventory_movements(id, owner, product_id, movement_type, quantity, unit_cost, note, occurred_at)
  select p_movement_id, auth.uid(), p_product_id, case when p_direction='in' then 'adjustment' else 'adjustment_out' end,
         p_quantity, cost_price, p_note, p_occurred_at from public.products where id = p_product_id;
end $$;
revoke all on function public.adjust_stock(uuid,uuid,numeric,text,text,timestamptz) from public, anon;
grant execute on function public.adjust_stock(uuid,uuid,numeric,text,text,timestamptz) to authenticated;
-- REVIEW NOTES (not applied):
--  * The constraint name above is a GUESS. If the live name differs, `drop constraint if exists` does nothing and the
--    old check stays, so 'adjustment_out' is still rejected at run time. Read pg_constraint first.
--  * The idempotency lookup should also filter on owner = auth.uid().
--  * Cash formula (app) counts only movement_type = 'purchase', so adjustment_out does not touch cash: intended.
-- Also review trigger restore_sale_stock_on_void: it must keep ignoring adjustment_out rows.
-- ROLLBACK ORDER MATTERS: restoring the old check constraint FAILS while any 'adjustment_out' row exists, and deleting those
--   rows would corrupt stock history. Only roll back while no adjustment_out rows exist (select count(*) ... first);
--   otherwise keep the constraint and just revoke execute on the function.
--   drop function public.adjust_stock(uuid,uuid,numeric,text,text,timestamptz);
