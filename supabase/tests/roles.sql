-- All fixtures and sales are rolled back. Existing app and shop data are untouched.
begin;
create temporary table jm_test_users(label text,id uuid) on commit drop;
insert into jm_test_users values('admin',gen_random_uuid()),('sales1',gen_random_uuid()),('sales2',gen_random_uuid());
grant select on jm_test_users to authenticated;
insert into auth.users(id,email,raw_user_meta_data,raw_app_meta_data)
 select id,'jm-test-'||id::text||'@jewelmitra.invalid','{}','{}' from jm_test_users;
create temporary table jm_role_shop(id uuid) on commit drop;
insert into jm_role_shop values(gen_random_uuid());
insert into public.jm_shops(id,name) select id,'Role test shop' from jm_role_shop;
insert into public.jm_settings(shop_id,id,data) select id,1,(select data from public.jm_settings limit 1) from jm_role_shop;
insert into public.jm_staff(auth_id,username,full_name,role,shop_id)
 select id,'test-'||left(id::text,20),'Role test '||label,case when label='admin' then 'admin' else 'salesman' end,(select id from jm_role_shop) from jm_test_users;
select set_config('request.jwt.claim.sub',(select id::text from jm_test_users where label='admin'),true);
insert into public.jm_inventory(uid,sku,category,material,purity,gross_weight,net_weight,stone_weight,making_charge,
 quantity,location,status,created_at,updated_at)
 values('jm-role-test-ring','JM-ROLE-TEST-RING','Ring','Gold','22K',10,10,0,100,1,'Test','in_stock',1,1),
 ('jm-role-test-silver','JM-ROLE-TEST-SILVER','Anklet','Silver','925 Silver',10,10,0,100,1,'Test','in_stock',1,1);
create temporary table jm_test_results(name text,passed boolean) on commit drop;
grant select,insert on jm_test_results to authenticated;
select set_config('request.jwt.claim.sub',(select id::text from jm_test_users where label='sales1'),true);
set local role authenticated;
do $$declare sale jsonb; again jsonb; changed integer;
begin
 if jm_private.actor_role()<>'salesman' then raise exception 'Membership lookup failed'; end if;
 update public.jm_settings set data=data||'{"gold_rate":1}' where id=1;
 get diagnostics changed=row_count;
 if changed<>0 then raise exception 'Salesman changed prices'; end if;
 insert into jm_test_results values('salesman cannot change prices',true);
 begin
  update public.jm_staff set role='admin' where auth_id=auth.uid();
  raise exception 'Salesman promoted himself';
 exception when insufficient_privilege then insert into jm_test_results values('salesman cannot promote himself',true); end;
 begin
  perform public.jm_add_inventory('{"uid":"forbidden-rpc"}');
  raise exception 'Salesman used inventory creation RPC';
 exception when raise_exception then
  if sqlerrm<>'Admin access required' then raise; end if;
  insert into jm_test_results values('inventory RPC enforces admin role',true); end;
 begin
  insert into public.jm_inventory(uid,sku,category,material,purity,gross_weight,net_weight,making_charge,location,status,created_at,updated_at)
  values('jm-forbidden','JM-FORBIDDEN','Ring','Gold','22K',1,1,0,'Test','in_stock',1,1);
  raise exception 'Salesman created inventory';
 exception when insufficient_privilege then insert into jm_test_results values('salesman cannot add inventory',true); end;
 update public.jm_inventory set making_charge=1 where uid='jm-role-test-ring';
 get diagnostics changed=row_count;
 if changed<>0 then raise exception 'Salesman changed inventory'; end if;
 insert into jm_test_results values('salesman cannot change item charges',true);
 begin
  perform public.jm_create_sale('aaaaaaaa-0000-4000-8000-000000000001','Role Test','',
   '[{"product_name":"manual","product_type":"gold","weight":1,"purity":22,"making_charges":0,"stone_weight":0}]',0,null);
  raise exception 'Manual item accepted';
 exception when raise_exception then
  if sqlerrm<>'Salesmen can only bill scanned inventory items' then raise; end if;
  insert into jm_test_results values('salesman cannot bill manual items',true); end;
 begin
  perform public.jm_create_sale('aaaaaaaa-0000-4000-8000-000000000002','Role Test','',
   '[{"inventory_uid":"jm-role-test-ring"}]',1,null);
  raise exception 'Discount accepted';
 exception when raise_exception then
  if sqlerrm<>'Salesmen cannot change prices or discount' then raise; end if;
  insert into jm_test_results values('salesman cannot discount bills',true); end;
 sale=public.jm_create_sale('aaaaaaaa-0000-4000-8000-000000000003','Role Test','',
  '[{"inventory_uid":"jm-role-test-ring","weight":0.001,"making_charges":0,"current_rate":1}]',0,null);
 if (sale->>'subtotal')::numeric<>round(10*(select (data->>'gold_rate')::numeric from public.jm_settings)
  *22/24*(1+(select (data->>'default_wastage_gold')::numeric from public.jm_settings)/100)+100,2)
  then raise exception 'Client price tampering was accepted'; end if;
 insert into jm_test_results values('server calculates trusted inventory prices',true);
 if sale->>'salesman_username'<>(select username from public.jm_staff where auth_id=auth.uid()) then raise exception 'Wrong bill owner'; end if;
 if (select status from public.jm_inventory where uid='jm-role-test-ring')<>'sold' then raise exception 'Inventory not sold'; end if;
 insert into jm_test_results values('bill ownership and stock change saved together',true);
 again=public.jm_create_sale('aaaaaaaa-0000-4000-8000-000000000003','Role Test','',
  '[{"inventory_uid":"jm-role-test-ring"}]',0,null);
 if again->>'id'<>sale->>'id' then raise exception 'Retry made a second bill'; end if;
 insert into jm_test_results values('retry does not duplicate bill',true);
 begin
  perform public.jm_create_sale('aaaaaaaa-0000-4000-8000-000000000004','Role Test','',
   '[{"inventory_uid":"jm-role-test-ring"}]',0,null);
  raise exception 'Sold item billed again';
 exception when raise_exception then
  if sqlerrm not like 'Item is unavailable:%' then raise; end if;
  insert into jm_test_results values('sold item cannot be sold twice',true); end;
 begin
  perform public.jm_create_sale('aaaaaaaa-0000-4000-8000-000000000006','Role Test','',
   '[{"inventory_uid":"jm-role-test-silver"},{"inventory_uid":"jm-role-test-ring"}]',0,null);
  raise exception 'Mixed bill accepted an unavailable item';
 exception when raise_exception then
  if sqlerrm not like 'Item is unavailable:%' then raise; end if;
 end;
 if (select status from public.jm_inventory where uid='jm-role-test-silver')<>'in_stock' then raise exception 'Failed bill changed stock'; end if;
 insert into jm_test_results values('failed bill leaves all stock unchanged',true);
end $$;
reset role;
select set_config('request.jwt.claim.sub',(select id::text from jm_test_users where label='sales2'),true);
set local role authenticated;
do $$begin
 if exists(select 1 from public.jm_invoices where request_id='aaaaaaaa-0000-4000-8000-000000000003') then raise exception 'Other salesman bill exposed'; end if;
 if exists(select 1 from public.jm_invoice_items) then raise exception 'Other salesman bill items exposed'; end if;
 insert into jm_test_results values('salesman cannot see another salesman bill',true);
 begin
  perform public.jm_next_sku('Gold','Ring');
  raise exception 'Salesman generated inventory SKU';
 exception when raise_exception then
  if sqlerrm<>'Admin access required' then raise; end if;
  insert into jm_test_results values('SKU generation requires admin',true); end;
end $$;
reset role;
update public.jm_staff set is_active=false where auth_id=(select id from jm_test_users where label='sales2');
set local role authenticated;
do $$begin
 if exists(select 1 from public.jm_inventory) then raise exception 'Disabled user still reads inventory'; end if;
 begin
  perform public.jm_create_sale('aaaaaaaa-0000-4000-8000-000000000005','Role Test','',
   '[{"inventory_uid":"jm-role-test-silver"}]',0,null);
  raise exception 'Disabled user created bill';
 exception when raise_exception then
  if sqlerrm<>'Active shop account required' then raise; end if;
 end;
 insert into jm_test_results values('disabled account loses access with existing JWT',true);
end $$;
reset role;
select set_config('request.jwt.claim.sub',(select id::text from jm_test_users where label='admin'),true);
set local role authenticated;
do $$declare imported jsonb; repeated jsonb; created jsonb; retried jsonb;
begin
 if not exists(select 1 from public.jm_invoices where request_id='aaaaaaaa-0000-4000-8000-000000000003') then raise exception 'Admin cannot review bill'; end if;
 insert into jm_test_results values('admin can review salesman bills',true);
 imported=public.jm_import_legacy('bbbbbbbb-0000-4000-8000-000000000001','[]',
 '[{"id":99,"name":"Legacy test","phone":"","created_at":"2025-01-01T00:00:00Z"}]',
 '[{"id":77,"invoice_number":"JM-ROLE-LEGACY-TEST","customer_id":99,"invoice_date":"2025-01-01T00:00:00Z",
 "subtotal":100,"discount_amount":0,"discount_percent":0,"tax_percent":0,"tax_amount":0,"total_amount":100,
 "payment_status":"pending","created_at":"2025-01-01T00:00:00Z","items":[{"item_name":"Legacy ring",
 "item_type":"gold","purity":"22K","weight":1,"current_rate":100,"making_charges":0,"wastage_percent":0,
 "stone_charges":0,"item_total":100,"quantity":1}]}]',
 '[{"item_uid":"deleted-old-item","action":"deleted","user":"admin","timestamp":1}]',null);
 repeated=public.jm_import_legacy('bbbbbbbb-0000-4000-8000-000000000001','[]','[]','[]','[]',null);
 if imported<>repeated or (imported->>'skipped_transactions')::int<>1 or (select count(*) from public.jm_invoices where invoice_number='JM-ROLE-LEGACY-TEST')<>1
 then raise exception 'Legacy import is not idempotent'; end if;
 insert into jm_test_results values('legacy import preserves bills and does not duplicate retries',true);
 created=public.jm_add_inventory('{"uid":"jm-role-add-test","category":"Ring","material":"Gold","purity":"22K",
 "gross_weight":1,"net_weight":1,"stone_weight":0,"making_charge":10,"quantity":1,"location":"Test"}');
 retried=public.jm_add_inventory('{"uid":"jm-role-add-test","net_weight":50}');
 if created<>retried or (select count(*) from public.jm_inventory_transactions where item_uid='jm-role-add-test')<>1
 then raise exception 'Inventory retry created or changed an item'; end if;
 insert into jm_test_results values('inventory creation and audit are atomic and retry-safe',true);
end $$;
reset role;
select jsonb_agg(to_jsonb(r)) as role_tests from jm_test_results r;
do $$begin
 if (select count(*) from jm_test_results where passed)<>18 then raise exception 'Not all 18 role tests passed'; end if;
end $$;
rollback;
select 'All 18 database role tests passed; test data rolled back' as verification;
