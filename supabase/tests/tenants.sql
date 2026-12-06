begin;
create temp table jm_tenant_test(label text,id uuid,shop uuid);
grant select on jm_tenant_test to authenticated;
insert into jm_tenant_test values('admin1',gen_random_uuid(),gen_random_uuid()),('admin2',gen_random_uuid(),gen_random_uuid());
insert into jm_tenant_test select 'sales1',gen_random_uuid(),shop from jm_tenant_test where label='admin1';
insert into auth.users(id,email,raw_user_meta_data,raw_app_meta_data) select id,'tenant-test-'||id||'@jewelmitra.invalid','{}','{}' from jm_tenant_test;
insert into public.jm_shops(id,name) select shop,label from jm_tenant_test where label like 'admin%';
insert into public.jm_staff(auth_id,shop_id,username,full_name,role) select id,shop,'test-'||left(id::text,20),label,case when label like 'admin%' then 'admin' else 'salesman' end from jm_tenant_test;
insert into public.jm_settings(shop_id,id,data) select shop,1,(select data from public.jm_settings limit 1) from jm_tenant_test where label like 'admin%';
create temp table jm_tenant_results(name text,passed boolean);
grant select,insert on jm_tenant_results to authenticated;
select set_config('request.jwt.claim.sub',(select id::text from jm_tenant_test where label='admin1'),true);
set local role authenticated;
do $$declare r jsonb; begin
 if (select count(*) from public.jm_staff)<>2 then raise exception 'Cross-shop staff visibility'; end if;
 if (select count(*) from public.jm_settings)<>1 then raise exception 'Cross-shop settings visibility'; end if;
 insert into public.jm_customers(name,phone) values('Shop one','tenant-same-phone');
 r=public.jm_add_inventory('{"uid":"tenant-test-stock-1","category":"Ring","material":"Gold","purity":"22K","gross_weight":10,"net_weight":10,"stone_weight":0,"making_charge":100,"quantity":1,"location":"Test"}');
 if (r->>'shop_id')::uuid<>jm_private.actor_shop() then raise exception 'Wrong inventory owner'; end if;
 begin
  perform public.jm_provision_shop('Forbidden',auth.uid(),'forbidden','Forbidden');
  raise exception 'Admin can provision shops';
 exception when insufficient_privilege then null; end;
 insert into jm_tenant_results values('admin sees only own shop, creates scoped stock, cannot provision shops',true);
end $$;
reset role;
select set_config('request.jwt.claim.sub',(select id::text from jm_tenant_test where label='admin2'),true);
set local role authenticated;
do $$declare r jsonb; n int; begin
 if exists(select 1 from public.jm_inventory where uid='tenant-test-stock-1') then raise exception 'Cross-shop stock visible'; end if;
 insert into public.jm_customers(name,phone) values('Shop two','tenant-same-phone');
 update public.jm_inventory set location='Tampered' where uid='tenant-test-stock-1';
 get diagnostics n=row_count;
 if n<>0 then raise exception 'Cross-shop update'; end if;
 begin
  perform public.jm_create_sale(gen_random_uuid(),'Foreign stock','', '[{"inventory_uid":"tenant-test-stock-1"}]',0,null);
  raise exception 'Cross-shop stock billed';
 exception when raise_exception then if sqlerrm not like 'Item is unavailable:%' then raise; end if; end;
 begin
  perform public.jm_add_inventory('{"uid":"tenant-test-stock-1","category":"Ring","material":"Gold","purity":"22K","gross_weight":10,"net_weight":10,"stone_weight":0,"making_charge":100,"quantity":1,"location":"Test"}');
  raise exception 'Foreign stock returned by retry';
 exception when unique_violation then null; end;
 insert into jm_tenant_results values('cross-shop reads, writes, billing and RPC retries denied; customer phones independent',true);
end $$;
reset role;
select set_config('request.jwt.claim.sub',(select id::text from jm_tenant_test where label='sales1'),true);
set local role authenticated;
do $$declare r jsonb; begin
 r=public.jm_create_sale(gen_random_uuid(),'Own stock','', '[{"inventory_uid":"tenant-test-stock-1"}]',0,null);
 if (r->>'shop_id')::uuid<>jm_private.actor_shop() then raise exception 'Wrong bill shop'; end if;
 insert into jm_tenant_results values('salesman bills own shop inventory',true);
end $$;
reset role;
update public.jm_shops set is_active=false where id=(select shop from jm_tenant_test where label='admin1');
set local role authenticated;
do $$begin
 if jm_private.actor_role() is not null or jm_private.actor_shop() is not null then raise exception 'Paused salesman still authorized'; end if;
 if exists(select 1 from public.jm_invoices) or exists(select 1 from public.jm_inventory) then raise exception 'Paused session sees data'; end if;
 begin
  perform public.jm_create_sale(gen_random_uuid(),'Paused','', '[{"inventory_uid":"tenant-test-stock-1"}]',0,null);
  raise exception 'Paused salesman billed';
 exception when raise_exception then if sqlerrm<>'Active shop account required' then raise; end if; end;
 insert into jm_tenant_results values('pause blocks existing salesman token and billing',true);
end $$;
reset role;
select set_config('request.jwt.claim.sub',(select id::text from jm_tenant_test where label='admin1'),true);
set local role authenticated;
do $$begin
 if jm_private.actor_role() is not null then raise exception 'Paused admin still authorized'; end if;
 begin
  perform public.jm_add_inventory('{"uid":"paused"}');
  raise exception 'Paused admin created stock';
 exception when raise_exception then if sqlerrm<>'Admin access required' then raise; end if; end;
 insert into jm_tenant_results values('pause blocks existing admin token and inventory RPC',true);
end $$;
reset role;
update public.jm_shops set is_active=true where id=(select shop from jm_tenant_test where label='admin1');
set local role authenticated;
do $$begin
 if jm_private.actor_role()<>'admin' or not exists(select 1 from public.jm_invoices) then raise exception 'Resume failed'; end if;
 insert into jm_tenant_results values('resume restores accounts and retained data',true);
end $$;
reset role;
select public.jm_purge_shop((select shop from jm_tenant_test where label='admin1'));
select public.jm_purge_shop((select shop from jm_tenant_test where label='admin1'));
do $$declare s uuid; begin
 select shop into s from jm_tenant_test where label='admin1';
 if exists(select 1 from public.jm_staff where shop_id=s) or exists(select 1 from public.jm_inventory where shop_id=s) or exists(select 1 from public.jm_invoices where shop_id=s) or exists(select 1 from public.jm_customers where shop_id=s) or exists(select 1 from public.jm_settings where shop_id=s) then raise exception 'Delete left shop data'; end if;
 if (select cardinality(pending_auth_ids) from public.jm_shops where id=s)<>2 then raise exception 'Retry lost auth cleanup queue'; end if;
 if not exists(select 1 from public.jm_customers where phone='tenant-same-phone') then raise exception 'Delete affected another shop'; end if;
 insert into jm_tenant_results values('delete removes only target data and retains retryable account cleanup',true);
end $$;
select * from jm_tenant_results;
rollback;
