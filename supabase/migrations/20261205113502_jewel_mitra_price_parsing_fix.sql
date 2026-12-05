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

alter table public.jm_inventory drop constraint jm_inventory_status_check;
alter table public.jm_inventory add constraint jm_inventory_status_check check(status in ('in_stock','sold','issued','returned'));
