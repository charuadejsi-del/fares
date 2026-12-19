-- MY DTF NEXUS Ancien only. Review and test before deployment.
-- Preserve existing profile IDs and the auth-user cascade; guests have no auth user.
alter table public.dtf_profiles add column is_guest boolean not null default false;
alter table public.dtf_profiles add column auth_user_id uuid generated always as (case when is_guest then null::uuid else id end) stored;
alter table public.dtf_profiles add constraint dtf_profiles_auth_user_id_fkey foreign key(auth_user_id) references auth.users(id) on delete cascade;
alter table public.dtf_profiles add constraint dtf_profiles_guest_client_check check(not is_guest or role='client');
alter table public.dtf_profiles drop constraint dtf_profiles_id_fkey;
alter policy "dtf profil inscription" on public.dtf_profiles with check (id=auth.uid() and role='client' and not is_guest);
create function mydtf_finance_private.guard_guest_profile() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_op='UPDATE' then
  if new.id is distinct from old.id or new.is_guest is distinct from old.is_guest then raise exception 'Identité du profil immuable'; end if;
 elsif new.is_guest and exists(select 1 from auth.users where id=new.id) then raise exception 'Identité déjà utilisée';
 end if;
 return new;
end $$;
revoke all on function mydtf_finance_private.guard_guest_profile() from public,anon,authenticated;
create trigger dtf_guard_guest_profile before insert or update on public.dtf_profiles for each row execute function mydtf_finance_private.guard_guest_profile();
create or replace function public.dtf_my_role() returns public.dtf_role language sql stable security definer set search_path='' as $$
 select role from public.dtf_profiles where id=auth.uid() and active and not is_guest
$$;
create function public.dtf_nexus_counter_guest(p_id uuid,p_name text,p_phone text) returns uuid language plpgsql security definer set search_path='' as $$
declare n text:=trim(coalesce(p_name,'')); t text:=regexp_replace(coalesce(p_phone,''),'[[:space:]().-]','','g'); c public.dtf_profiles;
begin
 perform mydtf_finance_private.guard(true);
 if t ~ '^(\\+213|00213|213)[567][0-9]{8}$' then t:='0'||right(t,9); end if;
 if p_id is null or length(n) not between 2 and 120 or t !~ '^0[567][0-9]{8}$' then raise exception 'Vérifiez le nom et le téléphone';end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('guest:'||p_id::text,0));
 select * into c from public.dtf_profiles where id=p_id;
 if found then
  if c.is_guest and c.active and c.full_name=n and c.phone=t then return c.id;end if;
  raise exception 'Identifiant déjà utilisé';
 end if;
 insert into public.dtf_profiles(id,role,full_name,phone,is_guest) values(p_id,'client',n,t,true);
 return p_id;
end $$;
alter table mydtf_finance_private.counter_requests add column delivery_payload jsonb;
create function public.dtf_nexus_counter_fulfillment(p_request uuid,p_client uuid,p_length_cm numeric,p_note text,p_images jsonb,p_delivery jsonb) returns uuid language plpgsql security definer set search_path='' as $$
declare e mydtf_finance_private.counter_requests; c public.dtf_profiles; o uuid; m text:=p_delivery->>'mode'; carrier_id text; rate public.dtf_ship_rates; commune_name text:=trim(coalesce(p_delivery->>'commune','')); address_text text:=trim(coalesce(p_delivery->>'address','')); recipient text:=trim(coalesce(p_delivery->>'name','')); tel text:=regexp_replace(coalesce(p_delivery->>'phone',''),'[[:space:]().-]','','g'); wc integer; fee numeric;
begin
 perform mydtf_finance_private.guard(true);
 if p_request is null or p_client is null or jsonb_typeof(p_delivery) is distinct from 'object' or m is null or m not in ('pickup','home','stopdesk') then raise exception 'Informations invalides'; end if;
 if p_images is not null and jsonb_typeof(p_images) is distinct from 'array' then raise exception 'Images invalides';end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('counter:'||p_request::text,0));
 select * into e from mydtf_finance_private.counter_requests where id=p_request;
 if found then
  if e.actor=auth.uid() and e.client_id=p_client and e.length_cm=p_length_cm and e.note=trim(coalesce(p_note,'')) and e.image_manifest is not distinct from p_images and e.delivery_payload=p_delivery then return e.order_id;end if;
  raise exception 'Identifiant de commande déjà utilisé';
 end if;
 select * into c from public.dtf_profiles where id=p_client and active and role='client';
 if not found then raise exception 'Client invalide';end if;
 if m<>'pickup' then
  if tel ~ '^(\\+213|00213|213)[567][0-9]{8}$' then tel:='0'||right(tel,9);end if;
  if length(recipient) not between 2 and 120 or tel !~ '^0[567][0-9]{8}$' or length(commune_name) not between 1 and 120 or length(address_text)>250 or (m='home' and address_text='') or coalesce(p_delivery->>'wilaya_code','') !~ '^[0-9]{1,2}$' then raise exception 'Adresse de livraison invalide';end if;
  wc:=(p_delivery->>'wilaya_code')::integer;
  select default_carrier into carrier_id from public.dtf_ship_config where id=1;
  if carrier_id is null or carrier_id is distinct from p_delivery->>'carrier' then raise exception 'Transporteur modifié, actualisez les tarifs';end if;
  select * into rate from public.dtf_ship_rates where carrier=carrier_id and wilaya_code=wc;
  if not found then raise exception 'Tarif de livraison indisponible';end if;
  if not exists(select 1 from public.dtf_ship_communes where carrier=carrier_id and wilaya_code=wc and name=commune_name and (m='home' or has_desk)) then raise exception 'Commune ou bureau indisponible';end if;
  fee:=case when m='home' then rate.home else rate.desk end;
  if fee is null or fee<0 then raise exception 'Tarif de livraison indisponible';end if;
 end if;
 if p_images is null then o:=public.dtf_nexus_counter_create_v2(p_request,p_client,p_length_cm,p_note);
 else o:=public.dtf_nexus_counter_images(p_request,p_client,p_length_cm,p_note,p_images);end if;
 if m<>'pickup' then
  update public.dtf_orders set delivery_mode=m::public.dtf_delivery_mode,delivery_fee=fee,ship_name=recipient,ship_phone=tel,ship_wilaya=rate.name,ship_wilaya_code=wc,ship_commune=commune_name,ship_address=nullif(address_text,''),carrier=carrier_id where id=o;
 end if;
 update mydtf_finance_private.counter_requests set delivery_payload=p_delivery where id=p_request;
 return o;
end $$;
revoke all on function public.dtf_nexus_counter_guest(uuid,text,text),public.dtf_nexus_counter_fulfillment(uuid,uuid,numeric,text,jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.dtf_nexus_counter_guest(uuid,text,text),public.dtf_nexus_counter_fulfillment(uuid,uuid,numeric,text,jsonb,jsonb) to authenticated;
notify pgrst,'reload schema';
