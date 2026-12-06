-- No public bootstrap API is needed: the owner account was provisioned with a locally generated password hash.
drop function public.jm_finish_super_setup(text,uuid,text,text);
drop function public.jm_super_setup_valid(text);
drop table jm_private.super_setup;
create policy jm_shops_service on public.jm_shops for all to service_role using(true) with check(true);
