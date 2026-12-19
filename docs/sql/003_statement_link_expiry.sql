-- Unlocks: expiring statement links.
alter table public.customers add column if not exists token_expires_at timestamptz;
-- REQUIRED SECOND STEP (not written here): amend public.statement(p_token) to return nothing when
-- token_expires_at is not null and < now(). Read the live definition with pg_get_functiondef first;
-- do not rewrite it from memory. Then re-run the anonymous-browser isolation test.
-- ROLLBACK: alter table public.customers drop column token_expires_at;
