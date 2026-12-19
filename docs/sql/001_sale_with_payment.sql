-- Unlocks: atomic "sale + immediate payment" and payment method. (Impact: additive, 1 nullable column + 1 function.)
alter table public.transactions add column if not exists payment_method text
  check (payment_method is null or payment_method in ('cash','card','transfer','other'));

create or replace function public.create_customer_sale_paid(
  p_transaction_id uuid, p_customer_id uuid, p_items jsonb,
  p_description text, p_occurred_at timestamptz,
  p_payment_id uuid, p_paid_amount numeric, p_payment_method text)
returns void language plpgsql security definer set search_path = public as $$
begin
  -- Existing function: validates ownership, stock, prices; runs in THIS transaction.
  perform public.create_customer_sale(p_transaction_id, p_customer_id, p_items, p_description, p_occurred_at);
  if p_paid_amount is not null and p_paid_amount > 0 then
    insert into public.transactions(id, owner, customer_id, type, amount, description, occurred_at, payment_method)
    values (p_payment_id, auth.uid(), p_customer_id, 'payment', p_paid_amount, 'دفعة عند البيع', p_occurred_at, p_payment_method)
    on conflict (id) do nothing;
  end if;
end $$;
revoke all on function public.create_customer_sale_paid(uuid,uuid,jsonb,text,timestamptz,uuid,numeric,text) from public, anon;
grant execute on function public.create_customer_sale_paid(uuid,uuid,jsonb,text,timestamptz,uuid,numeric,text) to authenticated;
-- REVIEW NOTES (not applied):
--  * SECURITY DEFINER functions are executable by PUBLIC by default; the revoke/grant above closes that.
--  * p_paid_amount is not checked against the sale total: an overpayment would silently create a credit.
--    Add the check only after reading the live create_customer_sale definition (total is computed there).
--  * Replay safety: the payment insert is idempotent (on conflict (id) do nothing); the sale part is idempotent
--    ONLY if the live create_customer_sale short-circuits on a repeated p_transaction_id. Verify first.
-- ROLLBACK (safe: only removes the function and an empty-by-default column; check no rows use payment_method first):
--   drop function public.create_customer_sale_paid(uuid,uuid,jsonb,text,timestamptz,uuid,numeric,text);
--           alter table public.transactions drop column payment_method;
-- VERIFY FIRST: exact signature/argument order of create_customer_sale in the live DB.
