-- Jewel Mitra is isolated from the project's pre-existing complaints app.
create schema if not exists jm_private;
revoke all on schema jm_private from public, anon;
grant usage on schema jm_private to authenticated, service_role;

create table public.jm_staff (
  id bigint generated always as identity primary key,
  auth_id uuid not null unique references auth.users(id),
  username text not null unique check (username ~ '^[a-z0-9][a-z0-9._-]{2,49}$'),
  full_name text not null check (length(trim(full_name)) between 1 and 100),
  role text not null check (role in ('admin','salesman')),
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);
create table public.jm_settings (
  id bigint primary key default 1 check (id=1),
  data jsonb not null,
  updated_at timestamptz not null default now()
);
insert into public.jm_settings(data) values ('{
 "shop_name":"Kamakshi Jewellers","address":"","phone":"","email":null,"gstin":null,
 "logo_path":null,"signature_path":null,"gold_rate":5500,"silver_rate":75,
 "default_tax_percent":3,"default_making_charge_gold":500,"default_making_charge_silver":50,
 "default_wastage_gold":8,"default_wastage_silver":5,"currency_symbol":"₹",
 "cgst_percent":1.5,"sgst_percent":1.5,"stone_price_per_carat":5000,
 "rates_updated_at":"2026-12-05T00:00:00Z","updated_at":null
}');
create table public.jm_inventory (
  uid text primary key, sku text not null unique,
  category text not null, material text not null check(material in ('Gold','Silver')),
  purity text not null, gross_weight numeric not null check(gross_weight>0),
  net_weight numeric not null check(net_weight>0),
  stone_weight numeric not null default 0 check(stone_weight>=0 and stone_weight<=net_weight),
  making_charge numeric not null check(making_charge>=0),
  quantity integer not null default 1 check(quantity>0), location text not null,
  status text not null check(status in ('in_stock','sold','issued')),
  photo_path text, created_at bigint not null, updated_at bigint not null
);
create index jm_inventory_status_idx on public.jm_inventory(status);
create table public.jm_inventory_transactions (
  id bigint generated always as identity primary key,
  item_uid text not null references public.jm_inventory(uid), action text not null,
  "user" text not null, timestamp bigint not null, notes text
);
create index jm_transactions_item_idx on public.jm_inventory_transactions(item_uid);
create table public.jm_customers (
  id bigint generated always as identity primary key,
  name text not null, phone text not null default '', email text, address text, gstin text,
  created_at timestamptz not null default now(), updated_at timestamptz
);
create unique index jm_customers_phone_idx on public.jm_customers(phone) where phone<>'';
create table public.jm_invoices (
  id bigint generated always as identity primary key,
  request_id uuid not null unique, invoice_number text not null unique,
  customer_id bigint not null references public.jm_customers(id),
  user_id bigint not null references public.jm_staff(id),
  created_by uuid not null references public.jm_staff(auth_id),
  salesman_name text not null, salesman_username text not null,
  invoice_date timestamptz not null default now(),
  subtotal numeric not null, discount_amount numeric not null default 0,
  discount_percent numeric not null default 0, tax_percent numeric not null,
  tax_amount numeric not null, total_amount numeric not null,
  payment_status text not null default 'pending' check(payment_status in ('pending','partial','paid','cancelled')),
  notes text, created_at timestamptz not null default now(), updated_at timestamptz
);
create index jm_invoices_creator_date_idx on public.jm_invoices(created_by,invoice_date desc);
create index jm_invoices_customer_idx on public.jm_invoices(customer_id);
create table public.jm_invoice_items (
  id bigint generated always as identity primary key,
  invoice_id bigint not null references public.jm_invoices(id), product_id bigint,
  inventory_uid text references public.jm_inventory(uid),
  item_name text not null, item_type text not null check(item_type in ('gold','silver')),
  purity text not null, weight numeric not null, current_rate numeric not null,
  making_charges numeric not null, wastage_percent numeric not null,
  stone_charges numeric, item_total numeric not null, quantity integer not null default 1
);
create index jm_invoice_items_invoice_idx on public.jm_invoice_items(invoice_id);
create table jm_private.setup (
 id integer primary key check(id=1), key_hash text not null, used boolean not null default false
);
create sequence jm_private.sku_number;

-- A live membership lookup prevents a disabled user's existing JWT retaining access.
create function jm_private.actor_role() returns text language sql stable security definer
set search_path='' as $$
 select role from public.jm_staff where auth_id=(select auth.uid()) and is_active
$$;
revoke all on function jm_private.actor_role() from public,anon;
grant execute on function jm_private.actor_role() to authenticated;

alter table public.jm_staff enable row level security;
alter table public.jm_settings enable row level security;
alter table public.jm_inventory enable row level security;
alter table public.jm_inventory_transactions enable row level security;
alter table public.jm_customers enable row level security;
alter table public.jm_invoices enable row level security;
alter table public.jm_invoice_items enable row level security;
alter table jm_private.setup enable row level security;

revoke all on public.jm_staff, public.jm_settings, public.jm_inventory,
 public.jm_inventory_transactions, public.jm_customers,public.jm_invoices,public.jm_invoice_items
 from anon,authenticated;
grant select on public.jm_staff,public.jm_settings,public.jm_inventory,
 public.jm_inventory_transactions,public.jm_customers,public.jm_invoices,public.jm_invoice_items to authenticated;
grant insert,update,delete on public.jm_inventory,public.jm_inventory_transactions,public.jm_customers to authenticated;
grant update on public.jm_settings to authenticated;
grant update(payment_status,updated_at) on public.jm_invoices to authenticated;
grant usage,select on sequence public.jm_inventory_transactions_id_seq,public.jm_customers_id_seq to authenticated;
grant all on all tables in schema jm_private to service_role;
grant all on public.jm_staff,public.jm_settings,public.jm_inventory,public.jm_inventory_transactions,
 public.jm_customers,public.jm_invoices,public.jm_invoice_items to service_role;
grant usage,select on all sequences in schema public to service_role;

create policy jm_staff_read on public.jm_staff for select to authenticated
 using ((select jm_private.actor_role())='admin' or (auth_id=(select auth.uid()) and is_active));
create policy jm_inventory_read on public.jm_inventory for select to authenticated
 using ((select jm_private.actor_role()) in ('admin','salesman'));
create policy jm_inventory_admin on public.jm_inventory for all to authenticated
 using ((select jm_private.actor_role())='admin') with check ((select jm_private.actor_role())='admin');
create policy jm_settings_read on public.jm_settings for select to authenticated
 using ((select jm_private.actor_role()) in ('admin','salesman'));
create policy jm_settings_admin on public.jm_settings for update to authenticated
 using ((select jm_private.actor_role())='admin') with check ((select jm_private.actor_role())='admin');
create policy jm_transactions_admin on public.jm_inventory_transactions for all to authenticated
 using ((select jm_private.actor_role())='admin') with check ((select jm_private.actor_role())='admin');
create policy jm_invoice_read on public.jm_invoices for select to authenticated
 using ((select jm_private.actor_role())='admin' or
 ((select jm_private.actor_role())='salesman' and created_by=(select auth.uid())));
create policy jm_invoice_update on public.jm_invoices for update to authenticated
 using ((select jm_private.actor_role())='admin') with check ((select jm_private.actor_role())='admin');
create policy jm_invoice_items_read on public.jm_invoice_items for select to authenticated
 using (exists(select 1 from public.jm_invoices i where i.id=invoice_id));
create policy jm_customer_admin on public.jm_customers for all to authenticated
 using ((select jm_private.actor_role())='admin') with check ((select jm_private.actor_role())='admin');
create policy jm_customer_own_bill on public.jm_customers for select to authenticated
 using (exists(select 1 from public.jm_invoices i where i.customer_id=jm_customers.id and i.created_by=(select auth.uid())));

create function jm_private.next_sku(p_material text,p_category text) returns text
language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or jm_private.actor_role()<>'admin' then raise exception 'Admin access required'; end if;
 return (case when p_material='Gold' then 'G' else 'S' end)||'-'||upper(left(p_category,3))||'-'||
 lpad(nextval('jm_private.sku_number')::text,4,'0');
end $$;
revoke all on function jm_private.next_sku(text,text) from public,anon;
grant execute on function jm_private.next_sku(text,text) to authenticated;
create function public.jm_next_sku(p_material text,p_category text) returns text
language sql security invoker set search_path='' as $$ select jm_private.next_sku(p_material,p_category) $$;
revoke all on function public.jm_next_sku(text,text) from public,anon;
grant execute on function public.jm_next_sku(text,text) to authenticated;

-- The only salesman write path. Prices and stock updates come from trusted rows,
-- and saving the invoice and selling the inventory happen in one transaction.
create function jm_private.create_sale(p_request_id uuid,p_customer_name text,p_customer_phone text,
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
 if actor.id is null then raise exception 'Active shop account required'; end if;
 if p_request_id is null then raise exception 'Request ID required'; end if;
 perform pg_advisory_xact_lock(hashtextextended(p_request_id::text,0));
 select * into inv from public.jm_invoices where request_id=p_request_id;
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
 perform uid from public.jm_inventory where uid in
 (select x->>'inventory_uid' from jsonb_array_elements(p_lines) x) order by uid for update;
 select data into cfg from public.jm_settings where id=1 for share;
 for line in select value from jsonb_array_elements(p_lines) loop
  line_uid=nullif(line->>'inventory_uid','');
  if line_uid is not null then
   select * into stock from public.jm_inventory where uid=line_uid;
   if stock.uid is null or stock.status<>'in_stock' then raise exception 'Item is unavailable: %',line_uid; end if;
   nm=stock.category||' ('||stock.sku||')'; metal=lower(stock.material);
   purity_value=substring(stock.purity from '[0-9]+([.][0-9]+)?')::numeric;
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
  on conflict (phone) where phone<>'' do update set phone=excluded.phone returning id into customer;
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
 where uid in(select value->>'inventory_uid' from jsonb_array_elements(lines_out));
 insert into public.jm_inventory_transactions(item_uid,action,"user",timestamp,notes)
 select value->>'inventory_uid','sold',actor.username,(extract(epoch from now())*1000)::bigint,
 'Sold in invoice '||invoice_no from jsonb_array_elements(lines_out) where value->>'inventory_uid' is not null;
 return to_jsonb(inv)||jsonb_build_object('items',(select jsonb_agg(to_jsonb(i)) from public.jm_invoice_items i where i.invoice_id=v_invoice_id));
end $$;
revoke all on function jm_private.create_sale(uuid,text,text,jsonb,numeric,text) from public,anon;
grant execute on function jm_private.create_sale(uuid,text,text,jsonb,numeric,text) to authenticated;
create function public.jm_create_sale(p_request_id uuid,p_customer_name text,p_customer_phone text,
 p_lines jsonb,p_discount numeric default 0,p_notes text default null) returns jsonb
language sql security invoker set search_path='' as $$
 select jm_private.create_sale(p_request_id,p_customer_name,p_customer_phone,p_lines,p_discount,p_notes)
$$;
revoke all on function public.jm_create_sale(uuid,text,text,jsonb,numeric,text) from public,anon;
grant execute on function public.jm_create_sale(uuid,text,text,jsonb,numeric,text) to authenticated;

-- Setup functions are only callable by the Edge Function's server credential.
create function public.jm_setup_valid(p_key text) returns boolean language sql security invoker set search_path='' as $$
 select exists(select 1 from jm_private.setup where id=1 and not used and
 key_hash=encode(sha256(convert_to(p_key,'UTF8')),'hex')) and not exists(select 1 from public.jm_staff where role='admin')
$$;
create function public.jm_finish_setup(p_key text,p_auth_id uuid,p_username text,p_name text) returns void
language plpgsql security invoker set search_path='' as $$
begin
 perform id from jm_private.setup where id=1 for update;
 if not public.jm_setup_valid(p_key) then raise exception 'Setup code invalid or already used'; end if;
 insert into public.jm_staff(auth_id,username,full_name,role) values(p_auth_id,p_username,p_name,'admin');
 update jm_private.setup set used=true where id=1;
end $$;
revoke all on function public.jm_setup_valid(text),public.jm_finish_setup(text,uuid,text,text) from public,anon,authenticated;
grant execute on function public.jm_setup_valid(text),public.jm_finish_setup(text,uuid,text,text) to service_role;
