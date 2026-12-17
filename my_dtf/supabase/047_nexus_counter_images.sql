
-- Independent NEXUS: multi-image counter orders. Existing single-length RPC stays unchanged.
alter table mydtf_finance_private.counter_requests add column if not exists image_manifest jsonb;
create policy nexus_counter_admin_image_upload on storage.objects for insert to authenticated
with check (
 bucket_id='dtf-images' and public.dtf_my_role()::text='admin'
 and exists(select 1 from public.dtf_profiles a where a.id=auth.uid() and a.active and a.role='admin')
 and name ~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/counter_[0-9a-f-]{36}\.(png|jpg|webp)$'
 and exists(select 1 from public.dtf_profiles c where c.id::text=split_part(name,'/',1) and c.active and c.role='client')
 and not exists(select 1 from public.dtf_orders d where d.id::text=split_part(name,'/',2))
);
create or replace function public.dtf_nexus_counter_images(p_request uuid,p_client uuid,p_length_cm numeric,p_note text,p_images jsonb)
returns uuid language plpgsql security definer set search_path='' as $$
declare e mydtf_finance_private.counter_requests; n text:=trim(coalesce(p_note,'')); x jsonb; w numeric; h numeric; q numeric; path text; area numeric:=0; copies numeric:=0; cfg public.dtf_settings; price record; seen text[]:='{}';
begin
 perform mydtf_finance_private.guard(true);
 if auth.uid() is null or public.dtf_my_role()::text is distinct from 'admin' or not exists(select 1 from public.dtf_profiles a where a.id=auth.uid() and a.active and a.role='admin') then raise exception 'Réservé à l’administrateur' using errcode='42501';end if;
 if p_request is null or p_client is null or not coalesce(p_length_cm>0 and p_length_cm<=100000 and p_length_cm=round(p_length_cm,2),false) or length(n)>450 or jsonb_typeof(p_images) is distinct from 'array' then raise exception 'Informations invalides';end if;
 if jsonb_array_length(p_images) not between 1 and 40 then raise exception '1 à 40 images';end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('counter:'||p_request::text,0));
 select * into e from mydtf_finance_private.counter_requests where id=p_request;
 if found then
  if e.client_id=p_client and e.length_cm=p_length_cm and e.note=n and e.actor=auth.uid() and e.image_manifest=p_images then return e.order_id;end if;
  raise exception 'Identifiant de commande déjà utilisé';
 end if;
 if not exists(select 1 from public.dtf_profiles where id=p_client and active and role='client') then raise exception 'Client invalide';end if;
 select * into strict cfg from public.dtf_settings where id=1;
 for x in select value from jsonb_array_elements(p_images) loop
  w:=(x->>'width_cm')::numeric; h:=(x->>'height_cm')::numeric; q:=(x->>'quantity')::numeric; path:=x->>'storage_path';
  if not coalesce(w>0 and w<=9999 and w=round(w,2) and h>0 and h<=9999 and h=round(h,2) and q between 1 and 1000 and q=trunc(q),false) or not coalesce(w<=cfg.film_width_cm or (cfg.allow_rotation and h<=cfg.film_width_cm),false) then raise exception 'Dimensions ou quantité invalides';end if;
  if path is null or path=any(seen) or path !~ '^[0-9a-f-]{36}/[0-9a-f-]{36}/counter_[0-9a-f-]{36}\.(png|jpg|webp)$' or split_part(path,'/',1)<>p_client::text or split_part(path,'/',2)<>p_request::text then raise exception 'Fichier invalide';end if;
  if not exists(select 1 from storage.objects o where o.bucket_id='dtf-images' and o.name=path and coalesce(o.metadata->>'mimetype','') in ('image/png','image/jpeg','image/webp') and (o.metadata->>'size')::numeric between 1 and 41943040) then raise exception 'Photo manquante ou invalide';end if;
  seen:=array_append(seen,path); area:=area+w*h*q;copies:=copies+q;
 end loop;
 if copies>2000 or area>p_length_cm*cfg.film_width_cm+0.1 then raise exception 'Vérifiez le placement et le métrage';end if;
 select * into price from public.dtf_price(p_length_cm,p_client);
 insert into public.dtf_orders(id,client_id,estimated_length_cm,price_per_meter,billed_meters,print_amount,delivery_mode,delivery_fee,client_note)
 values(p_request,p_client,p_length_cm,price.price_per_meter,price.billed_meters,price.print_amount,'pickup',0,n);
 insert into public.dtf_order_images(order_id,storage_path,width_cm,height_cm,quantity)
 select p_request,v->>'storage_path',(v->>'width_cm')::numeric,(v->>'height_cm')::numeric,(v->>'quantity')::integer from jsonb_array_elements(p_images) v;
 insert into mydtf_finance_private.counter_requests(id,order_id,actor,client_id,length_cm,note,image_manifest) values(p_request,p_request,auth.uid(),p_client,p_length_cm,n,p_images);
 return p_request;
end$$;
revoke all on function public.dtf_nexus_counter_images(uuid,uuid,numeric,text,jsonb) from public,anon,authenticated;
grant execute on function public.dtf_nexus_counter_images(uuid,uuid,numeric,text,jsonb) to authenticated;
notify pgrst,'reload schema';
