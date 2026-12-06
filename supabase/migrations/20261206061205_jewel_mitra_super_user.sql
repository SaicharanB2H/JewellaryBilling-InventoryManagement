-- Existing records are assigned to a generated legacy shop, preserving their IDs.
create table public.jm_shops (
 id uuid primary key default gen_random_uuid(), name text not null check(length(trim(name)) between 1 and 100),
 is_active boolean not null default true, deleting boolean not null default false,
 pending_auth_ids uuid[] not null default '{}', created_at timestamptz not null default now()
);
alter table public.jm_shops enable row level security;
revoke all on public.jm_shops from anon,authenticated;
grant all on public.jm_shops to service_role;
insert into public.jm_shops(name) select coalesce(data->>'shop_name','Existing shop') from public.jm_settings where id=1;

alter table public.jm_staff drop constraint jm_staff_role_check;
alter table public.jm_staff add constraint jm_staff_role_check check(role in ('super_user','admin','salesman'));
do $$declare t text; legacy uuid; begin
 select id into legacy from public.jm_shops;
 foreach t in array array['jm_staff','jm_settings','jm_inventory','jm_inventory_transactions','jm_customers','jm_invoices','jm_invoice_items'] loop
  execute format('alter table public.%I add column shop_id uuid references public.jm_shops(id)',t);
  execute format('update public.%I set shop_id=$1',t) using legacy;
  if t<>'jm_staff' then execute format('alter table public.%I alter column shop_id set not null',t); end if;
  execute format('create index %I on public.%I(shop_id)',t||'_shop_idx',t);
 end loop;
 alter table jm_private.imports add column shop_id uuid references public.jm_shops(id);
 update jm_private.imports set shop_id=legacy;
 alter table jm_private.imports alter column shop_id set not null;
end $$;
alter table public.jm_staff add constraint jm_staff_shop_role check((role='super_user' and shop_id is null) or (role<>'super_user' and shop_id is not null));
create unique index jm_one_super_user on public.jm_staff(role) where role='super_user';
create unique index jm_one_admin_per_shop on public.jm_staff(shop_id) where role='admin';
alter table public.jm_settings drop constraint jm_settings_pkey;
alter table public.jm_settings add primary key(shop_id,id);
alter table public.jm_inventory drop constraint jm_inventory_sku_key;
alter table public.jm_inventory add unique(shop_id,sku);
drop index public.jm_customers_phone_idx;
create unique index jm_customers_phone_idx on public.jm_customers(shop_id,phone) where phone<>'';
alter table public.jm_invoices drop constraint jm_invoices_invoice_number_key;
alter table public.jm_invoices add unique(shop_id,invoice_number);

create function jm_private.actor_shop() returns uuid language sql stable security definer set search_path='' as $$
 select s.shop_id from public.jm_staff s join public.jm_shops h on h.id=s.shop_id
 where s.auth_id=(select auth.uid()) and s.is_active and h.is_active and not h.deleting
$$;
revoke all on function jm_private.actor_shop() from public,anon;
grant execute on function jm_private.actor_shop() to authenticated,service_role;
create or replace function jm_private.actor_role() returns text language sql stable security definer set search_path='' as $$
 select s.role from public.jm_staff s left join public.jm_shops h on h.id=s.shop_id
 where s.auth_id=(select auth.uid()) and s.is_active and (s.role='super_user' or (h.is_active and not h.deleting))
$$;
do $$declare t text; begin
 foreach t in array array['jm_staff','jm_settings','jm_inventory','jm_inventory_transactions','jm_customers','jm_invoices','jm_invoice_items'] loop
  execute format('alter table public.%I alter column shop_id set default jm_private.actor_shop()',t);
  if t='jm_staff' then
   execute 'create policy jm_tenant_scope on public.jm_staff as restrictive for all to authenticated using (shop_id=(select jm_private.actor_shop()) or (auth_id=(select auth.uid()) and (select jm_private.actor_role())=''super_user''))';
  else
   execute format('create policy jm_tenant_scope on public.%I as restrictive for all to authenticated using (shop_id=(select jm_private.actor_shop())) with check (shop_id=(select jm_private.actor_shop()))',t);
  end if;
 end loop;
end $$;
alter table jm_private.imports alter column shop_id set default jm_private.actor_shop();
-- Composite foreign keys prevent a write from linking records from other shops.
alter table public.jm_inventory add unique(shop_id,uid);
alter table public.jm_customers add unique(shop_id,id);
alter table public.jm_staff add unique(shop_id,id), add unique(shop_id,auth_id);
alter table public.jm_invoices add unique(shop_id,id);
alter table public.jm_inventory_transactions add foreign key(shop_id,item_uid) references public.jm_inventory(shop_id,uid);
alter table public.jm_invoices add foreign key(shop_id,customer_id) references public.jm_customers(shop_id,id),
 add foreign key(shop_id,user_id) references public.jm_staff(shop_id,id),
 add foreign key(shop_id,created_by) references public.jm_staff(shop_id,auth_id);
alter table public.jm_invoice_items add foreign key(shop_id,invoice_id) references public.jm_invoices(shop_id,id),
 add foreign key(shop_id,inventory_uid) references public.jm_inventory(shop_id,uid);

-- The server creates accounts, while this transaction makes shop/profile/settings atomic.
create function public.jm_provision_shop(p_name text,p_auth_id uuid,p_username text,p_full_name text) returns uuid
language plpgsql security invoker set search_path='' as $$
declare shop uuid; begin
 insert into public.jm_shops(name) values(trim(p_name)) returning id into shop;
 insert into public.jm_staff(auth_id,username,full_name,role,shop_id) values(p_auth_id,p_username,p_full_name,'admin',shop);
 insert into public.jm_settings(id,shop_id,data) values(1,shop,jsonb_build_object(
 'shop_name',trim(p_name),'address','','phone','','gold_rate',5500,'silver_rate',75,
 'default_wastage_gold',8,'default_wastage_silver',5,'cgst_percent',1.5,'sgst_percent',1.5,
 'stone_price_per_carat',5000,'default_tax_percent',3,'default_making_charge_gold',500,
 'default_making_charge_silver',50,'currency_symbol','₹'));
 return shop;
end $$;
create function public.jm_purge_shop(p_shop uuid) returns void language plpgsql security invoker set search_path='' as $$
begin
 perform id from public.jm_shops where id=p_shop for update;
 update public.jm_shops set is_active=false,deleting=true,
 pending_auth_ids=(select coalesce(array_agg(auth_id),'{}') from public.jm_staff where shop_id=p_shop)
 where id=p_shop and not deleting;
 delete from public.jm_invoice_items where shop_id=p_shop;
 delete from public.jm_invoices where shop_id=p_shop;
 delete from public.jm_inventory_transactions where shop_id=p_shop;
 delete from public.jm_inventory where shop_id=p_shop;
 delete from public.jm_customers where shop_id=p_shop;
 delete from jm_private.imports where shop_id=p_shop;
 delete from public.jm_settings where shop_id=p_shop;
 delete from public.jm_staff where shop_id=p_shop;
end $$;
revoke all on function public.jm_provision_shop(text,uuid,text,text),public.jm_purge_shop(uuid) from public,anon,authenticated;
grant execute on function public.jm_provision_shop(text,uuid,text,text),public.jm_purge_shop(uuid) to service_role;

-- Close the old bootstrap route. Super-user bootstrap has its own one-use secret.
create or replace function public.jm_setup_valid(p_key text) returns boolean language sql security invoker set search_path='' as $$ select false $$;
create table jm_private.super_setup(id integer primary key check(id=1),key_hash text not null,used boolean not null default false);
alter table jm_private.super_setup enable row level security;
grant all on jm_private.super_setup to service_role;
create policy jm_super_setup_service on jm_private.super_setup to service_role using(true) with check(true);
create function public.jm_super_setup_valid(p_key text) returns boolean language sql security invoker set search_path='' as $$
 select exists(select 1 from jm_private.super_setup where id=1 and not used and key_hash=encode(sha256(convert_to(p_key,'UTF8')),'hex'))
 and not exists(select 1 from public.jm_staff where role='super_user')
$$;
create function public.jm_finish_super_setup(p_key text,p_auth_id uuid,p_username text,p_name text) returns void
language plpgsql security invoker set search_path='' as $$ begin
 perform id from jm_private.super_setup where id=1 for update;
 if not public.jm_super_setup_valid(p_key) then raise exception 'Invalid setup code'; end if;
 insert into public.jm_staff(auth_id,username,full_name,role,shop_id) values(p_auth_id,p_username,p_name,'super_user',null);
 update jm_private.super_setup set used=true where id=1;
end $$;
revoke all on function public.jm_super_setup_valid(text),public.jm_finish_super_setup(text,uuid,text,text) from public,anon,authenticated;
grant execute on function public.jm_super_setup_valid(text),public.jm_finish_super_setup(text,uuid,text,text) to service_role;

create or replace function jm_private.create_sale(p_request_id uuid,p_customer_name text,p_customer_phone text,
 p_lines jsonb,p_discount numeric,p_notes text) returns jsonb
language plpgsql security definer set search_path='' as $$
declare
 actor public.jm_staff%rowtype; stock public.jm_inventory%rowtype; cfg jsonb;
 inv public.jm_invoices%rowtype; line jsonb; line_uid text; lines_out jsonb='[]';
 customer bigint; v_invoice_id bigint; invoice_no text;
 nm text; metal text; purity_value numeric; weight numeric; making numeric; waste numeric;
 stone numeric; rate numeric; amount numeric; subtotal numeric=0; tax numeric; total numeric;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 select * into actor from public.jm_staff where auth_id=auth.uid() and is_active for share;
 if actor.id is null or jm_private.actor_shop() is null then raise exception 'Active shop account required'; end if;
 if p_request_id is null then raise exception 'Request ID required'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_request_id::text,0));
 select * into inv from public.jm_invoices where shop_id=actor.shop_id and request_id=p_request_id;
 if inv.id is not null then
  if inv.created_by<>auth.uid() then raise exception 'Request belongs to another user'; end if;
  return to_jsonb(inv)||jsonb_build_object('items',(select coalesce(jsonb_agg(to_jsonb(i)),'[]') from public.jm_invoice_items i where i.invoice_id=inv.id));
 end if;
 if length(trim(coalesce(p_customer_name,''))) not between 1 and 200 then raise exception 'Customer name required'; end if;
 if length(coalesce(p_customer_phone,''))>30 or length(coalesce(p_notes,''))>2000 then raise exception 'Customer details too long'; end if;
 if p_lines is null or jsonb_typeof(p_lines)<>'array' or jsonb_array_length(p_lines) not between 1 and 100 then raise exception 'Add between 1 and 100 items'; end if;
 if p_discount is null or p_discount<0 or p_discount::text in ('NaN','Infinity','-Infinity') then raise exception 'Invalid discount'; end if;
 if actor.role='salesman' and p_discount<>0 then raise exception 'Salesmen cannot change prices or discount'; end if;
 if (select count(*) from jsonb_array_elements(p_lines) x where nullif(x->>'inventory_uid','') is not null)<>
 (select count(distinct x->>'inventory_uid') from jsonb_array_elements(p_lines) x where nullif(x->>'inventory_uid','') is not null)
 then raise exception 'An item is repeated in the bill'; end if;
 -- Global lock order makes concurrent sales of the same items serialize safely.
 perform uid from public.jm_inventory where shop_id=actor.shop_id and uid in
 (select x->>'inventory_uid' from jsonb_array_elements(p_lines) x) order by uid for update;
 select data into cfg from public.jm_settings where id=1 and shop_id=actor.shop_id for share;
 for line in select value from jsonb_array_elements(p_lines) loop
  line_uid=nullif(line->>'inventory_uid','');
  if line_uid is not null then
   select * into stock from public.jm_inventory where shop_id=actor.shop_id and uid=line_uid;
   if stock.uid is null or stock.status<>'in_stock' then raise exception 'Item is unavailable: %',line_uid; end if;
   nm=stock.category||' ('||stock.sku||')'; metal=lower(stock.material);
   purity_value=substring(stock.purity from '[0-9]+[.]?[0-9]*')::numeric;
   if metal='silver' and purity_value>100 then purity_value=purity_value/10; end if;
   weight=greatest(0,stock.net_weight-stock.stone_weight);
   making=stock.making_charge; stone=stock.stone_weight;
  else
   if actor.role<>'admin' then raise exception 'Salesmen can only bill scanned inventory items'; end if;
   nm=line->>'product_name'; metal=line->>'product_type';
   purity_value=(line->>'purity')::numeric; weight=(line->>'weight')::numeric;
   making=(line->>'making_charges')::numeric; stone=(line->>'stone_weight')::numeric;
  end if;
  if metal not in ('gold','silver') or purity_value is null or purity_value<=0 or
    purity_value>(case when metal='gold' then 24 else 100 end) or weight is null or weight<0 or
    making is null or making<0 or stone is null or stone<0 or
    weight::text in ('NaN','Infinity','-Infinity') or making::text in ('NaN','Infinity','-Infinity') or
    stone::text in ('NaN','Infinity','-Infinity') or length(coalesce(nm,'')) not between 1 and 300
    then raise exception 'Invalid item details'; end if;
  rate=(cfg->>(metal||'_rate'))::numeric;
  waste=(cfg->>('default_wastage_'||metal))::numeric;
  if rate is null or rate<=0 or waste is null or waste<0 then raise exception 'Admin must set valid prices'; end if;
  amount=round(weight*rate*purity_value/(case when metal='gold' then 24 else 100 end)*(1+waste/100)
   +making+stone*5*(cfg->>'stone_price_per_carat')::numeric,2);
  if amount is null or amount<0 or amount::text in ('NaN','Infinity','-Infinity') then raise exception 'Invalid item price'; end if;
  lines_out=lines_out||jsonb_build_array(jsonb_build_object('inventory_uid',line_uid,'item_name',nm,
   'item_type',metal,'purity',purity_value::text||(case when metal='gold' then 'K' else '%' end),
   'weight',weight,'current_rate',rate,'making_charges',making,'wastage_percent',waste,
   'stone_charges',round(stone*5*(cfg->>'stone_price_per_carat')::numeric,2),'item_total',amount,'quantity',1));
  subtotal=subtotal+amount;
 end loop;
 tax=round(subtotal*((cfg->>'cgst_percent')::numeric+(cfg->>'sgst_percent')::numeric)/100,2);
 if p_discount>subtotal+tax then raise exception 'Discount exceeds bill amount'; end if;
 total=subtotal+tax-p_discount;
 if trim(coalesce(p_customer_phone,''))<>'' then
  insert into public.jm_customers(name,phone) values(trim(p_customer_name),trim(p_customer_phone))
  on conflict (shop_id,phone) where phone<>'' do update set phone=excluded.phone returning id into customer;
 else
  insert into public.jm_customers(name,phone) values(trim(p_customer_name),'') returning id into customer;
 end if;
 v_invoice_id=nextval('public.jm_invoices_id_seq');
 invoice_no='INV-'||to_char(now() at time zone 'Asia/Kolkata','YYYYMMDD')||'-'||lpad(v_invoice_id::text,5,'0');
 insert into public.jm_invoices(id,request_id,invoice_number,customer_id,user_id,created_by,salesman_name,
  salesman_username,subtotal,discount_amount,tax_percent,tax_amount,total_amount,notes)
 overriding system value values(v_invoice_id,p_request_id,invoice_no,customer,actor.id,actor.auth_id,actor.full_name,
  actor.username,subtotal,p_discount,(cfg->>'cgst_percent')::numeric+(cfg->>'sgst_percent')::numeric,tax,total,p_notes)
 returning * into inv;
 insert into public.jm_invoice_items(invoice_id,inventory_uid,item_name,item_type,purity,weight,current_rate,
 making_charges,wastage_percent,stone_charges,item_total,quantity)
 select v_invoice_id,x.inventory_uid,x.item_name,x.item_type,x.purity,x.weight,x.current_rate,x.making_charges,
 x.wastage_percent,x.stone_charges,x.item_total,x.quantity from jsonb_to_recordset(lines_out) as x(
 inventory_uid text,item_name text,item_type text,purity text,weight numeric,current_rate numeric,
 making_charges numeric,wastage_percent numeric,stone_charges numeric,item_total numeric,quantity integer);
 update public.jm_inventory set status='sold',updated_at=(extract(epoch from now())*1000)::bigint
 where shop_id=actor.shop_id and uid in(select value->>'inventory_uid' from jsonb_array_elements(lines_out));
 insert into public.jm_inventory_transactions(item_uid,action,"user",timestamp,notes)
 select value->>'inventory_uid','sold',actor.username,(extract(epoch from now())*1000)::bigint,
 'Sold in invoice '||invoice_no from jsonb_array_elements(lines_out) where value->>'inventory_uid' is not null;
 return to_jsonb(inv)||jsonb_build_object('items',(select jsonb_agg(to_jsonb(i)) from public.jm_invoice_items i where i.invoice_id=v_invoice_id));
end $$;

create or replace function jm_private.import_legacy(p_source uuid,p_inventory jsonb,p_customers jsonb,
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
 if actor.id is null or jm_private.actor_shop() is null then raise exception 'Admin access required'; end if;
 p_source=md5(actor.shop_id::text||':'||p_source::text)::uuid;
 if p_source is null then raise exception 'Import source required'; end if;
 perform pg_advisory_xact_lock(hashtextextended('jm-import',0));
 select i.summary into saved from jm_private.imports i where shop_id=actor.shop_id and source=p_source;
 if saved is not null then return saved; end if;
 settings_allowed=not exists(select 1 from public.jm_invoices where shop_id=actor.shop_id) and not exists(select 1 from public.jm_inventory where shop_id=actor.shop_id);
 insert into public.jm_inventory select x.* from jsonb_populate_recordset(null::public.jm_inventory,(select coalesce(jsonb_agg(v||jsonb_build_object('shop_id',actor.shop_id,'uid',actor.shop_id::text||':'||(v->>'uid'))),'[]') from jsonb_array_elements(p_inventory) v)) x
 on conflict(uid) do nothing;
 get diagnostics new_inventory=row_count;
 for row in select value from jsonb_array_elements(p_customers) loop
  old_id=row->>'id';
  if trim(coalesce(row->>'phone',''))<>'' then
   insert into public.jm_customers(name,phone,email,address,gstin,created_at)
   values(row->>'name',trim(row->>'phone'),row->>'email',row->>'address',row->>'gstin',(row->>'created_at')::timestamptz)
   on conflict(shop_id,phone) where phone<>'' do update set phone=excluded.phone returning id into customer;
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
 select actor.shop_id::text||':'||x.item_uid,x.action,x."user",x.timestamp,x.notes from jsonb_to_recordset(p_transactions)
 as x(item_uid text,action text,"user" text,timestamp bigint,notes text)
 where exists(select 1 from public.jm_inventory i where i.shop_id=actor.shop_id and i.uid=actor.shop_id::text||':'||x.item_uid);
 if p_settings is not null and p_settings<>'null'::jsonb then
  if not settings_allowed then raise exception 'Cloud data already exists. Turn off importing saved prices and try again.'; end if;
  update public.jm_settings set data=data||(p_settings-'id'),updated_at=now() where id=1 and shop_id=actor.shop_id;
 end if;
 perform setval('jm_private.sku_number',greatest((select last_value from jm_private.sku_number),
  coalesce((select max(substring(sku from '([0-9]+)$')::bigint) from public.jm_inventory),1)),true);
 summary=jsonb_build_object('inventory',new_inventory,'customers',customer_count,'bills',bill_count,'skipped_transactions',(select count(*) from jsonb_array_elements(p_transactions) t where not exists(select 1 from public.jm_inventory i where i.shop_id=actor.shop_id and i.uid=actor.shop_id::text||':'||(t->>'item_uid'))));
 insert into jm_private.imports(source,imported_by,summary) values(p_source,actor.auth_id,summary);
 return summary;
end $$;

create or replace function jm_private.add_inventory(p_item jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare item public.jm_inventory%rowtype; actor public.jm_staff%rowtype; now_ms bigint;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 select * into actor from public.jm_staff where auth_id=auth.uid() and is_active and role='admin' for share;
 if actor.id is null or jm_private.actor_shop() is null then raise exception 'Admin access required'; end if;
 if length(coalesce(p_item->>'uid','')) not between 1 and 100 then raise exception 'Item request ID required'; end if;
 perform pg_advisory_xact_lock(hashtextextended('jm-stock-'||(p_item->>'uid'),0));
 select * into item from public.jm_inventory where shop_id=actor.shop_id and uid=p_item->>'uid';
 if item.uid is not null then return to_jsonb(item); end if;
 now_ms=(extract(epoch from now())*1000)::bigint;
 insert into public.jm_inventory select x.* from jsonb_populate_record(null::public.jm_inventory,
 p_item||jsonb_build_object('shop_id',actor.shop_id,'sku',jm_private.next_sku(p_item->>'material',p_item->>'category'),
 'status','in_stock','created_at',now_ms,'updated_at',now_ms)) x returning * into item;
 insert into public.jm_inventory_transactions(item_uid,action,"user",timestamp,notes)
 values(item.uid,'created',actor.username,now_ms,'Item created: '||item.sku);
 return to_jsonb(item);
end $$;