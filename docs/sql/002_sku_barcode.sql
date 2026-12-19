-- Unlocks: SKU + barcode fields and barcode scanning in POS.
alter table public.products add column if not exists sku text, add column if not exists barcode text;
create unique index if not exists products_owner_barcode_uq on public.products(owner, barcode) where barcode is not null;
create unique index if not exists products_owner_sku_uq on public.products(owner, sku) where sku is not null;
-- ROLLBACK: drop index products_owner_barcode_uq, products_owner_sku_uq; alter table public.products drop column sku, drop column barcode;
-- NOTE: the app must store NULL (never an empty string) for a missing barcode/SKU, or the unique indexes will reject the second blank product.
-- NOTE: creating a unique index fails if duplicates already exist; columns are new so this is safe on first run.
