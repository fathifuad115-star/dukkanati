# Supabase security checks (read only)

These queries inspect PostgreSQL metadata only. They do not read customer, sales, payment, or inventory rows and do
not change schema or data. Run them in the Supabase SQL Editor with a read-only role if available. Save the output
without customer data or credentials. Compare the results with the function signatures and tables actually used by
the app; do not apply a migration based on assumptions.

## RLS enabled on public tables

```sql
select n.nspname as schema_name,
       c.relname as table_name,
       c.relrowsecurity as rls_enabled,
       c.relforcerowsecurity as rls_forced
from pg_class c
join pg_namespace n on n.oid = c.relnamespace
where n.nspname in ('public', 'storage')
  and c.relkind in ('r', 'p')
order by n.nspname, c.relname;
```

## Policies, including storage object policies

```sql
select schemaname, tablename, policyname, roles, cmd, qual, with_check
from pg_policies
where schemaname in ('public', 'storage')
order by schemaname, tablename, policyname;
```

Review every data table and `storage.objects`. For owner tables, verify both row visibility and write checks are
constrained to the authenticated owner. A client-side `.eq('owner', ...)` filter is not a substitute for RLS.

## RPC signatures, security-definer status, and execute grants

```sql
select n.nspname as schema_name,
       p.proname as function_name,
       pg_get_function_identity_arguments(p.oid) as arguments,
       p.prosecdef as security_definer,
       has_function_privilege('anon', p.oid, 'EXECUTE') as anon_can_execute,
       has_function_privilege('authenticated', p.oid, 'EXECUTE') as authenticated_can_execute,
       coalesce(p.proconfig, array[]::text[]) as function_settings
from pg_proc p
join pg_namespace n on n.oid = p.pronamespace
where n.nspname = 'public'
  and p.proname in ('statement', 'create_customer_sale', 'create_customer_debt',
                    'record_stock_purchase', 'create_customer_sale_paid')
order by p.proname, pg_get_function_identity_arguments(p.oid);
```

For every `SECURITY DEFINER` function, inspect its exact body and verify ownership checks, `search_path`, replay
behavior, and intended roles before proposing any change. Discover the exact `statement` signature above, then inspect
that definition with `pg_get_functiondef` using the returned identity arguments. Do not assume a signature.

## Relevant deployed columns

```sql
select table_schema, table_name, column_name, data_type, is_nullable
from information_schema.columns
where table_schema = 'public'
  and table_name in ('customers', 'transactions', 'products', 'inventory_movements', 'sale_items',
                     'expenses', 'transfers', 'store_settings')
order by table_name, ordinal_position;
```

These results are metadata only. Confirm the live schema before drafting or approving SQL changes. Never paste tokens,
customer details, phone numbers, or financial rows into an issue or public PR.
