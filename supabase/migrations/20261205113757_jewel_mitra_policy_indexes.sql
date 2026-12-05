create index jm_invoice_items_inventory_idx on public.jm_invoice_items(inventory_uid);
create index jm_invoices_user_idx on public.jm_invoices(user_id);
create policy jm_setup_service on jm_private.setup for all to service_role using(true) with check(true);
create policy jm_imports_service on jm_private.imports for all to service_role using(true) with check(true);
drop policy jm_inventory_admin on public.jm_inventory;
create policy jm_inventory_insert on public.jm_inventory for insert to authenticated
 with check((select jm_private.actor_role())='admin');
create policy jm_inventory_update on public.jm_inventory for update to authenticated
 using((select jm_private.actor_role())='admin') with check((select jm_private.actor_role())='admin');
create policy jm_inventory_delete on public.jm_inventory for delete to authenticated
 using((select jm_private.actor_role())='admin');
drop policy jm_customer_admin on public.jm_customers;
drop policy jm_customer_own_bill on public.jm_customers;
create policy jm_customer_read on public.jm_customers for select to authenticated
 using((select jm_private.actor_role())='admin' or exists(
 select 1 from public.jm_invoices i where i.customer_id=jm_customers.id and i.created_by=(select auth.uid())));
create policy jm_customer_insert on public.jm_customers for insert to authenticated
 with check((select jm_private.actor_role())='admin');
create policy jm_customer_update on public.jm_customers for update to authenticated
 using((select jm_private.actor_role())='admin') with check((select jm_private.actor_role())='admin');
create policy jm_customer_delete on public.jm_customers for delete to authenticated
 using((select jm_private.actor_role())='admin');
alter table public.jm_settings add constraint jm_prices_valid check (
 data ?& array['gold_rate','silver_rate','default_wastage_gold','default_wastage_silver',
 'cgst_percent','sgst_percent','stone_price_per_carat'] and
 (data->>'gold_rate')::numeric>0 and (data->>'silver_rate')::numeric>0 and
 (data->>'default_wastage_gold')::numeric between 0 and 100 and
 (data->>'default_wastage_silver')::numeric between 0 and 100 and
 (data->>'cgst_percent')::numeric between 0 and 100 and (data->>'sgst_percent')::numeric between 0 and 100 and
 (data->>'stone_price_per_carat')::numeric>=0
);

create function jm_private.add_inventory(p_item jsonb) returns jsonb
language plpgsql security definer set search_path='' as $$
declare item public.jm_inventory%rowtype; actor public.jm_staff%rowtype; now_ms bigint;
begin
 if auth.uid() is null then raise exception 'Sign in required'; end if;
 select * into actor from public.jm_staff where auth_id=auth.uid() and is_active and role='admin' for share;
 if actor.id is null then raise exception 'Admin access required'; end if;
 if length(coalesce(p_item->>'uid','')) not between 1 and 100 then raise exception 'Item request ID required'; end if;
 perform pg_advisory_xact_lock(hashtextextended('jm-stock-'||(p_item->>'uid'),0));
 select * into item from public.jm_inventory where uid=p_item->>'uid';
 if item.uid is not null then return to_jsonb(item); end if;
 now_ms=(extract(epoch from now())*1000)::bigint;
 insert into public.jm_inventory select x.* from jsonb_populate_record(null::public.jm_inventory,
 p_item||jsonb_build_object('sku',jm_private.next_sku(p_item->>'material',p_item->>'category'),
 'status','in_stock','created_at',now_ms,'updated_at',now_ms)) x returning * into item;
 insert into public.jm_inventory_transactions(item_uid,action,"user",timestamp,notes)
 values(item.uid,'created',actor.username,now_ms,'Item created: '||item.sku);
 return to_jsonb(item);
end $$;
revoke all on function jm_private.add_inventory(jsonb) from public,anon;
grant execute on function jm_private.add_inventory(jsonb) to authenticated;
create function public.jm_add_inventory(p_item jsonb) returns jsonb language sql security invoker set search_path='' as $$
 select jm_private.add_inventory(p_item)
$$;
revoke all on function public.jm_add_inventory(jsonb) from public,anon;
grant execute on function public.jm_add_inventory(jsonb) to authenticated;
