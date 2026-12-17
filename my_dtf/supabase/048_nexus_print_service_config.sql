-- NEXUS ancien : catalogue de configuration des services hors DTF historique.
create table public.dtf_print_service_config (
 id uuid primary key default gen_random_uuid(),
 name text not null check (length(btrim(name)) between 1 and 80),
 price_per_meter numeric(12,2) check (price_per_meter>0),
 min_order_amount numeric(12,2) check (min_order_amount>=0),
 film_width_cm numeric(6,2) check (film_width_cm>0 and film_width_cm<=300),
 gap_cm numeric(5,2) not null default 0.30 check (gap_cm>=0 and gap_cm<=10),
 allow_rotation boolean not null default true,
 machine_id uuid references public.dtf_machines(id) on delete set null,
 created_at timestamptz not null default now()
);
create unique index dtf_print_service_config_name on public.dtf_print_service_config(lower(btrim(name)));
alter table public.dtf_print_service_config enable row level security;
revoke all on public.dtf_print_service_config from public,anon,authenticated;
grant select,insert,update on public.dtf_print_service_config to authenticated;
create policy nexus_service_admin_select on public.dtf_print_service_config for select to authenticated
using (auth.uid() is not null and public.dtf_my_role()::text='admin' and exists(select 1 from public.dtf_profiles p where p.id=auth.uid() and p.active and p.role='admin'));
create policy nexus_service_admin_insert on public.dtf_print_service_config for insert to authenticated
with check (auth.uid() is not null and public.dtf_my_role()::text='admin' and exists(select 1 from public.dtf_profiles p where p.id=auth.uid() and p.active and p.role='admin'));
create policy nexus_service_admin_update on public.dtf_print_service_config for update to authenticated
using (auth.uid() is not null and public.dtf_my_role()::text='admin' and exists(select 1 from public.dtf_profiles p where p.id=auth.uid() and p.active and p.role='admin'))
with check (auth.uid() is not null and public.dtf_my_role()::text='admin' and exists(select 1 from public.dtf_profiles p where p.id=auth.uid() and p.active and p.role='admin'));
insert into public.dtf_print_service_config(name) values('UV DTF');
notify pgrst,'reload schema';
