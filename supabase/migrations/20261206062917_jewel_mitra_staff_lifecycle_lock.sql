create function public.jm_create_salesman(p_actor_id bigint,p_auth_id uuid,p_username text,p_name text) returns void
language plpgsql security invoker set search_path='' as $$
declare shop uuid; begin
 select shop_id into shop from public.jm_staff where id=p_actor_id and role='admin' and is_active;
 -- Serialize provisioning with pause/purge before creating the membership.
 perform id from public.jm_shops where id=shop and is_active and not deleting for update;
 if not found or not exists(select 1 from public.jm_staff where id=p_actor_id and shop_id=shop and role='admin' and is_active)
 then raise exception 'Active shop admin required'; end if;
 insert into public.jm_staff(auth_id,username,full_name,role,shop_id) values(p_auth_id,p_username,p_name,'salesman',shop);
end $$;
revoke all on function public.jm_create_salesman(bigint,uuid,text,text) from public,anon,authenticated;
grant execute on function public.jm_create_salesman(bigint,uuid,text,text) to service_role;
