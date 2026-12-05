create table jm_private.imports (
 source uuid primary key, imported_by uuid not null, summary jsonb not null, created_at timestamptz not null default now()
);
alter table jm_private.imports enable row level security;
grant all on jm_private.imports to service_role;

create function jm_private.import_legacy(p_source uuid,p_inventory jsonb,p_customers jsonb,
 p_invoices jsonb,p_transactions jsonb,p_settings jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
 actor public.jm_staff%rowtype; saved jsonb; row jsonb; item jsonb;
 mapping jsonb='{}'; customer bigint; v_invoice_id bigint; old_id text;
 new_inventory integer; customer_count integer=0; bill_count integer=0;
 settings_allowed boolean; summary jsonb;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 select * into actor from public.jm_staff where auth_id=auth.uid() and is_active and role='admin' for share;
 if actor.id is null then raise exception 'Admin access required'; end if;
 if p_source is null then raise exception 'Import source required'; end if;
 perform pg_advisory_xact_lock(hashtextextended('jm-import',0));
 select i.summary into saved from jm_private.imports i where source=p_source;
 if saved is not null then return saved; end if;
 settings_allowed=not exists(select 1 from public.jm_invoices) and not exists(select 1 from public.jm_inventory);
 insert into public.jm_inventory select x.* from jsonb_populate_recordset(null::public.jm_inventory,p_inventory) x
 on conflict(uid) do nothing;
 get diagnostics new_inventory=row_count;
 for row in select value from jsonb_array_elements(p_customers) loop
  old_id=row->>'id';
  if trim(coalesce(row->>'phone',''))<>'' then
   insert into public.jm_customers(name,phone,email,address,gstin,created_at)
   values(row->>'name',trim(row->>'phone'),row->>'email',row->>'address',row->>'gstin',(row->>'created_at')::timestamptz)
   on conflict(phone) where phone<>'' do update set phone=excluded.phone returning id into customer;
  else
   insert into public.jm_customers(name,phone,email,address,gstin,created_at)
   values(row->>'name','',row->>'email',row->>'address',row->>'gstin',(row->>'created_at')::timestamptz) returning id into customer;
  end if;
  mapping=jsonb_set(mapping,array[old_id],to_jsonb(customer));
  customer_count=customer_count+1;
 end loop;
 for row in select value from jsonb_array_elements(p_invoices) loop
  customer=(mapping->>(row->>'customer_id'))::bigint;
  if customer is null then raise exception 'An old bill has no matching customer'; end if;
  v_invoice_id=nextval('public.jm_invoices_id_seq');
  insert into public.jm_invoices(id,request_id,invoice_number,customer_id,user_id,created_by,salesman_name,
   salesman_username,invoice_date,subtotal,discount_amount,discount_percent,tax_percent,tax_amount,total_amount,
   payment_status,notes,created_at,updated_at) overriding system value
  values(v_invoice_id,md5(p_source::text||':'||(row->>'id'))::uuid,row->>'invoice_number',customer,actor.id,actor.auth_id,
   'Imported history','legacy',(row->>'invoice_date')::timestamptz,(row->>'subtotal')::numeric,
   (row->>'discount_amount')::numeric,(row->>'discount_percent')::numeric,(row->>'tax_percent')::numeric,
   (row->>'tax_amount')::numeric,(row->>'total_amount')::numeric,row->>'payment_status',row->>'notes',
   (row->>'created_at')::timestamptz,(row->>'updated_at')::timestamptz);
  for item in select value from jsonb_array_elements(row->'items') loop
   insert into public.jm_invoice_items(invoice_id,product_id,item_name,item_type,purity,weight,current_rate,
    making_charges,wastage_percent,stone_charges,item_total,quantity)
   values(v_invoice_id,(item->>'product_id')::bigint,item->>'item_name',item->>'item_type',item->>'purity',
    (item->>'weight')::numeric,(item->>'current_rate')::numeric,(item->>'making_charges')::numeric,
    (item->>'wastage_percent')::numeric,(item->>'stone_charges')::numeric,(item->>'item_total')::numeric,
    (item->>'quantity')::integer);
  end loop;
  bill_count=bill_count+1;
 end loop;
 insert into public.jm_inventory_transactions(item_uid,action,"user",timestamp,notes)
 select x.item_uid,x.action,x."user",x.timestamp,x.notes from jsonb_to_recordset(p_transactions)
 as x(item_uid text,action text,"user" text,timestamp bigint,notes text);
 if p_settings is not null and p_settings<>'null'::jsonb then
  if not settings_allowed then raise exception 'Cloud data already exists. Turn off importing saved prices and try again.'; end if;
  update public.jm_settings set data=data||(p_settings-'id'),updated_at=now() where id=1;
 end if;
 perform setval('jm_private.sku_number',greatest((select last_value from jm_private.sku_number),
  coalesce((select max(substring(sku from '([0-9]+)$')::bigint) from public.jm_inventory),1)),true);
 summary=jsonb_build_object('inventory',new_inventory,'customers',customer_count,'bills',bill_count);
 insert into jm_private.imports(source,imported_by,summary) values(p_source,actor.auth_id,summary);
 return summary;
end $$;
revoke all on function jm_private.import_legacy(uuid,jsonb,jsonb,jsonb,jsonb,jsonb) from public,anon;
grant execute on function jm_private.import_legacy(uuid,jsonb,jsonb,jsonb,jsonb,jsonb) to authenticated;
create function public.jm_import_legacy(p_source uuid,p_inventory jsonb,p_customers jsonb,p_invoices jsonb,
 p_transactions jsonb,p_settings jsonb default null) returns jsonb language sql security invoker set search_path='' as $$
 select jm_private.import_legacy(p_source,p_inventory,p_customers,p_invoices,p_transactions,p_settings)
$$;
revoke all on function public.jm_import_legacy(uuid,jsonb,jsonb,jsonb,jsonb,jsonb) from public,anon;
grant execute on function public.jm_import_legacy(uuid,jsonb,jsonb,jsonb,jsonb,jsonb) to authenticated;

create or replace function jm_private.next_sku(p_material text,p_category text) returns text
language plpgsql security definer set search_path='' as $$
declare number_text text;
begin
 if auth.uid() is null or jm_private.actor_role() is distinct from 'admin' then raise exception 'Admin access required'; end if;
 number_text=nextval('jm_private.sku_number')::text;
 return (case when p_material='Gold' then 'G' else 'S' end)||'-'||upper(left(p_category,3))||'-'||
 repeat('0',greatest(0,4-length(number_text)))||number_text;
end $$;
