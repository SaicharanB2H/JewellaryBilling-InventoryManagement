-- Replace single-column relationships with the composite tenant relationships.
-- Keeping both would make PostgREST bill/item embeds ambiguous.
alter table public.jm_inventory_transactions drop constraint jm_inventory_transactions_item_uid_fkey;
alter table public.jm_invoices drop constraint jm_invoices_customer_id_fkey,
 drop constraint jm_invoices_user_id_fkey, drop constraint jm_invoices_created_by_fkey;
alter table public.jm_invoice_items drop constraint jm_invoice_items_invoice_id_fkey,
 drop constraint jm_invoice_items_inventory_uid_fkey;

