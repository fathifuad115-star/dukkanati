# SQL proposals — NOT APPLIED

Nothing here has been run. They were written from the legacy SQL files only, without
access to the live database. Before approving any of them:
1. Run read-only checks against the live project (`information_schema.columns`, `pg_policies`, `pg_get_functiondef`).
2. Take a verified backup (Supabase dashboard → Database → Backups).
3. Apply to a copy/branch first. Each file has a ROLLBACK section.

The app already works WITHOUT any of these; the matching features show as "BLOCKED / PENDING DATABASE MIGRATION".
