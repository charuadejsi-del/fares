-- MY DTF NEXUS Ancien only (Supabase pxifieuohgthtqkwasug). Never apply to the debieb Graphic project.
-- Review and test with rollback before deployment. Requires 041 and 049.

-- 1. Counter ready files (PDF, AI, PNG, TIFF, PSD) up to 500 MB.
--    The project-wide Storage upload limit must also be >= 500 MB (Dashboard > Storage > Settings).
update storage.buckets set file_size_limit=524288000 where id='dtf-production-files';

-- 2. Guest -> real account promotion (used only by the dtf-nexus-counter-client edge function, service role).
create or replace function mydtf_finance_private.guard_guest_profile() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if tg_op='UPDATE' then
  if new.id is distinct from old.id then raise exception 'Identité du profil immuable'; end if;
  if new.is_guest is distinct from old.is_guest and not (old.is_guest and not new.is_guest and coalesce(pg_catalog.current_setting('mydtf.promote_guest',true),'')=old.id::text) then raise exception 'Identité du profil immuable'; end if;
 elsif new.is_guest and exists(select 1 from auth.users where id=new.id) then raise exception 'Identité déjà utilisée';
 end if;
 return new;
end $$;
create function public.dtf_nexus_guest_promote(p_id uuid) returns void language plpgsql security definer set search_path='' as $$
begin
 if p_id is null then raise exception 'Identifiant invalide';end if;
 if not exists(select 1 from auth.users where id=p_id) then raise exception 'Compte d’authentification manquant';end if;
 perform pg_catalog.set_config('mydtf.promote_guest',p_id::text,true);
 update public.dtf_profiles set is_guest=false where id=p_id and is_guest and active and role='client';
 if not found then raise exception 'Client de passage introuvable';end if;
end $$;
revoke all on function public.dtf_nexus_guest_promote(uuid) from public,anon,authenticated;
grant execute on function public.dtf_nexus_guest_promote(uuid) to service_role;

-- 3. Counter guests list (admin/manager only; the profile list excludes guests on purpose).
create function public.dtf_nexus_counter_guests() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform mydtf_finance_private.guard(false);
 return coalesce((select jsonb_agg(to_jsonb(x) order by x.created_at desc) from (select p.id,p.full_name,p.phone,p.created_at,(select count(*) from public.dtf_orders o where o.client_id=p.id) orders from public.dtf_profiles p where p.is_guest and p.active and p.role='client' order by p.created_at desc limit 500)x),'[]'::jsonb);
end $$;
revoke all on function public.dtf_nexus_counter_guests() from public,anon,authenticated;
grant execute on function public.dtf_nexus_counter_guests() to authenticated;

-- 4. Counter routing. Order created at the counter starts as "new".
--    Ready file  -> straight to the printer queue (ready_to_print), needs at least one registered "source" file.
--    Photos      -> straight to the chosen designer (in_design) through the existing dtf_assign_designer.
create function public.dtf_nexus_counter_ready(p_order uuid,p_printer uuid default null) returns void language plpgsql security definer set search_path='' as $$
declare o public.dtf_orders;
begin
 perform mydtf_finance_private.guard(true);
 if p_order is null then raise exception 'Informations invalides';end if;
 select * into o from public.dtf_orders where id=p_order for update;
 if not found or o.status<>'new' or not exists(select 1 from mydtf_finance_private.counter_requests r where r.order_id=p_order) then raise exception 'Commande du comptoir introuvable ou déjà avancée';end if;
 if not exists(select 1 from mydtf_files_private.files f where f.order_id=p_order and f.kind='source') then raise exception 'Ajoutez d’abord le fichier prêt';end if;
 if p_printer is not null and not exists(select 1 from public.dtf_profiles where id=p_printer and active and role='printer' and not is_guest) then raise exception 'Cet utilisateur n’est pas imprimeur';end if;
 update public.dtf_orders set status='ready_to_print',final_length_cm=estimated_length_cm,printer_id=p_printer,manager_id=auth.uid() where id=p_order;
end $$;
revoke all on function public.dtf_nexus_counter_ready(uuid,uuid) from public,anon,authenticated;
grant execute on function public.dtf_nexus_counter_ready(uuid,uuid) to authenticated;
notify pgrst,'reload schema';

-- 5. Guest identities are reused by phone number (no duplicate guest per order) and never shadow a registered client.
create or replace function public.dtf_nexus_counter_guest(p_id uuid,p_name text,p_phone text) returns uuid language plpgsql security definer set search_path='' as $$
declare n text:=trim(coalesce(p_name,'')); t text:=regexp_replace(coalesce(p_phone,''),'[[:space:]().-]','','g'); c public.dtf_profiles; x public.dtf_profiles;
begin
 perform mydtf_finance_private.guard(true);
 if t ~ '^(\+213|00213|213)[567][0-9]{8}$' then t:='0'||right(t,9); end if;
 if p_id is null or length(n) not between 2 and 120 or t !~ '^0[567][0-9]{8}$' then raise exception 'Vérifiez le nom et le téléphone';end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('guestphone:'||t,0));
 select * into c from public.dtf_profiles where id=p_id;
 if found then
  if c.is_guest and c.active and c.phone=t then return c.id;end if;
  raise exception 'Identifiant déjà utilisé';
 end if;
 select * into x from public.dtf_profiles where phone=t and active and role='client' order by is_guest desc limit 1;
 if found then
  if x.is_guest then return x.id;end if;
  raise exception 'Téléphone déjà enregistré. Recherchez le client existant.';
 end if;
 insert into public.dtf_profiles(id,role,full_name,phone,is_guest) values(p_id,'client',n,t,true);
 return p_id;
end $$;
revoke all on function public.dtf_nexus_counter_guest(uuid,text,text) from public,anon,authenticated;
grant execute on function public.dtf_nexus_counter_guest(uuid,text,text) to authenticated;
notify pgrst,'reload schema';
