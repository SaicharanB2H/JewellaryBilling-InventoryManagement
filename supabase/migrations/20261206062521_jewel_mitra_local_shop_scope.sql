alter table public.jm_staff add column legacy_shop boolean not null default false;
update public.jm_staff set legacy_shop=true where shop_id=(select id from public.jm_shops order by created_at limit 1);
