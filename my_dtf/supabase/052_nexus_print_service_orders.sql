-- MY DTF NEXUS only (Supabase pxifieuohgthtqkwasug). Never apply to the debieb Graphic project.
-- Real orders for configured print services (UV DTF). print_service_id null = classic DTF.
-- One BEFORE trigger owns price, label and machine, so every existing path (create, design done, queue, print) stays correct.
alter table public.dtf_orders add column print_service_id uuid references public.dtf_print_service_config(id), add column print_service text;

create function mydtf_finance_private.apply_print_service() returns trigger language plpgsql security definer set search_path='' as $f$
declare c public.dtf_print_service_config; g text:=coalesce(pg_catalog.current_setting('mydtf.print_service',true),''); fresh boolean; m numeric;
begin
 if tg_op='INSERT' and new.print_service_id is null and g<>'' then new.print_service_id:=g::uuid;end if;
 if tg_op='UPDATE' and new.print_service_id is distinct from old.print_service_id then raise exception 'لا يمكن تغيير نوع الطباعة بعد إنشاء الطلبية';end if;
 if new.print_service_id is null then new.print_service:=null;return new;end if;
 fresh:=tg_op='INSERT';
 select * into c from public.dtf_print_service_config where id=new.print_service_id;
 if fresh then
  if not exists(select 1 from public.dtf_machines x where x.id=c.machine_id and x.active) or c.price_per_meter is null or c.min_order_amount is null or c.film_width_cm is null then raise exception 'خدمة الطباعة غير متاحة حالياً';end if;
  new.print_service:=c.name;new.machine_id:=c.machine_id;
 else
  new.print_service:=old.print_service;
  if new.machine_id is distinct from old.machine_id then
   if new.machine_id is null then new.machine_id:=c.machine_id;
   elsif new.machine_id is distinct from c.machine_id then raise exception 'هذه الطلبية % — اطبعها على آلة %',old.print_service,coalesce((select name from public.dtf_machines where id=c.machine_id),old.print_service);end if;
  end if;
 end if;
 if fresh or (new.final_length_cm,new.estimated_length_cm,new.billed_meters,new.price_per_meter,new.print_amount) is distinct from (old.final_length_cm,old.estimated_length_cm,old.billed_meters,old.price_per_meter,old.print_amount) then
  m:=coalesce(new.final_length_cm,new.estimated_length_cm)/100;
  new.billed_meters:=round(m,3);new.price_per_meter:=c.price_per_meter;new.print_amount:=round(greatest(m*c.price_per_meter,c.min_order_amount));
 end if;
 return new;
end$f$;
revoke all on function mydtf_finance_private.apply_print_service() from public,anon,authenticated;
create trigger mydtf_print_service before insert or update on public.dtf_orders for each row execute function mydtf_finance_private.apply_print_service();

-- When the admin links the service to another machine, waiting orders follow it.
create function mydtf_finance_private.move_service_orders() returns trigger language plpgsql security definer set search_path='' as $f$
begin
 update public.dtf_orders set machine_id=new.machine_id where print_service_id=new.id and status in ('new','in_design','ready_to_print') and machine_id is distinct from new.machine_id;
 return null;
end$f$;
revoke all on function mydtf_finance_private.move_service_orders() from public,anon,authenticated;
create trigger mydtf_service_machine after update of machine_id on public.dtf_print_service_config for each row when (new.machine_id is not null and new.machine_id is distinct from old.machine_id) execute function mydtf_finance_private.move_service_orders();

-- Public catalogue for signed-in users: only complete services, no internal machine data.
create function public.dtf_print_services() returns jsonb language plpgsql stable security definer set search_path='' as $f$
begin
 if public.dtf_my_role() is null then raise exception 'غير مسموح' using errcode='42501';end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'name',c.name,'price_per_meter',c.price_per_meter,'min_order_amount',c.min_order_amount,'film_width_cm',c.film_width_cm,'gap_cm',c.gap_cm,'allow_rotation',c.allow_rotation) order by c.name)
  from public.dtf_print_service_config c join public.dtf_machines m on m.id=c.machine_id and m.active where c.price_per_meter is not null and c.min_order_amount is not null and c.film_width_cm is not null),'[]'::jsonb);
end$f$;

create function public.dtf_create_order_v2(p_estimated_length_cm numeric,p_delivery_mode public.dtf_delivery_mode,p_delivery_fee numeric,p_ship_name text,p_ship_phone text,p_ship_wilaya text,p_ship_commune text,p_ship_address text,p_note text,p_service uuid default null) returns public.dtf_orders language plpgsql security definer set search_path='' as $f$
declare o public.dtf_orders;
begin
 perform pg_catalog.set_config('mydtf.print_service',coalesce(p_service::text,''),true);
 o:=public.dtf_create_order(p_estimated_length_cm,p_delivery_mode,p_delivery_fee,p_ship_name,p_ship_phone,p_ship_wilaya,p_ship_commune,p_ship_address,p_note);
 perform pg_catalog.set_config('mydtf.print_service','',true);
 return o;
end$f$;

create function public.dtf_nexus_counter_fulfillment_v2(p_request uuid,p_client uuid,p_length_cm numeric,p_note text,p_images jsonb,p_delivery jsonb,p_service uuid default null) returns uuid language plpgsql security definer set search_path='' as $f$
declare o uuid;d jsonb:=p_delivery;t text;
begin
 perform mydtf_finance_private.guard(true);
 if jsonb_typeof(d)='object' and d ? 'phone' then
  t:=regexp_replace(coalesce(d->>'phone',''),'[[:space:]().-]','','g');
  if t ~ '^([+]213|00213|213)[567][0-9]{8}$' then t:='0'||right(t,9);end if;
  d:=jsonb_set(d,'{phone}',to_jsonb(t));
 end if;
 perform pg_catalog.set_config('mydtf.print_service',coalesce(p_service::text,''),true);
 o:=public.dtf_nexus_counter_fulfillment(p_request,p_client,p_length_cm,p_note,p_images,d);
 perform pg_catalog.set_config('mydtf.print_service','',true);
 if (select print_service_id from public.dtf_orders where id=o) is distinct from p_service then raise exception 'معرف العملية مستخدم لنوع طباعة آخر';end if;
 return o;
end$f$;

create function public.dtf_work_orders_v2() returns table(id uuid,code bigint,status public.dtf_order_status,billed_meters numeric,estimated_length_cm numeric,final_length_cm numeric,client_note text,delivery_mode public.dtf_delivery_mode,designer_id uuid,printer_id uuid,machine_id uuid,print_started_at timestamptz,created_at timestamptz,updated_at timestamptz,client_name text,print_service text) language sql stable security definer set search_path='' as $f$
 select w.id,w.code,w.status,w.billed_meters,w.estimated_length_cm,w.final_length_cm,w.client_note,w.delivery_mode,w.designer_id,w.printer_id,w.machine_id,w.print_started_at,w.created_at,w.updated_at,w.client_name,o.print_service from public.dtf_work_orders() with ordinality w(id,code,status,billed_meters,estimated_length_cm,final_length_cm,client_note,delivery_mode,designer_id,printer_id,machine_id,print_started_at,created_at,updated_at,client_name,n) join public.dtf_orders o on o.id=w.id order by w.n
$f$;

-- Counter photos: check sizes against the film of the chosen service.
do $p$
declare d text:=pg_get_functiondef('public.dtf_nexus_counter_images(uuid,uuid,numeric,text,jsonb)'::regprocedure);a text:='select * into strict cfg from public.dtf_settings where id=1;';
begin
 if position(a in d)=0 then raise exception 'dtf_nexus_counter_images changed: patch by hand';end if;
 execute replace(d,a,a||E'\n if coalesce(pg_catalog.current_setting(''mydtf.print_service'',true),'''')<>'''' then select s.film_width_cm,s.allow_rotation into cfg.film_width_cm,cfg.allow_rotation from public.dtf_print_service_config s where s.id=pg_catalog.current_setting(''mydtf.print_service'',true)::uuid;end if;');
end$p$;

revoke all on function public.dtf_print_services(),public.dtf_create_order_v2(numeric,public.dtf_delivery_mode,numeric,text,text,text,text,text,text,uuid),public.dtf_nexus_counter_fulfillment_v2(uuid,uuid,numeric,text,jsonb,jsonb,uuid),public.dtf_work_orders_v2() from public,anon,authenticated;
grant execute on function public.dtf_print_services(),public.dtf_create_order_v2(numeric,public.dtf_delivery_mode,numeric,text,text,text,text,text,text,uuid),public.dtf_nexus_counter_fulfillment_v2(uuid,uuid,numeric,text,jsonb,jsonb,uuid),public.dtf_work_orders_v2() to authenticated;
notify pgrst,'reload schema';
