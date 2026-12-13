-- 046: CMD transition guards; preserve legacy M/MD linking only for names without CMD.
CREATE OR REPLACE FUNCTION mydtf_quality_private.auto_link()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare n text;o public.dtf_orders;r text:=public.dtf_my_role()::text;
begin
 if auth.uid() is null or coalesce(r,'') not in ('admin','manager','printer') or new.machine_id is null or new.started_at is null or new.ended_at is null or new.ended_at<new.started_at or new.outcome not in ('completed','cancelled','failed') or not coalesce(new.reported_m>0 and new.reported_m::text not in ('NaN','Infinity','-Infinity'),false) or new.integrity_superseded_by is not null or new.integrity_dismissed_at is not null then return new;end if;
 if regexp_replace(coalesce(new.job_name,''),'^.*[/\\]','') ~* '(^|[^[:alnum:]])CMD[ ]?[0-9]' then return new;end if;
 n:=substring(upper(regexp_replace(coalesce(new.job_name,''),'^.*[/\\]','')) from '^(?:MD|M)([0-9]{1,15})(?:[^[:alnum:]]|$)');
 if n is null then return new;end if;
 select * into o from public.dtf_orders where code=n::bigint and status='printing' and machine_id=new.machine_id and print_started_at<=new.started_at for update;
 if not found or (new.order_id is not null and new.order_id<>o.id) or (r='printer' and (o.printer_id is distinct from auth.uid() or not public.dtf_industrial_machine_access(o.machine_id))) then return new;end if;
 insert into mydtf_quality_private.links(run_id,order_id,actor) values(new.id,o.id,auth.uid()) on conflict(run_id) do nothing;
 return new;
end$function$
;
CREATE OR REPLACE FUNCTION mydtf_cmd_private.on_live()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare n bigint;o public.dtf_orders;b mydtf_cmd_private.live_links;old_oid uuid;role_name text:=public.dtf_my_role()::text;
begin
 if auth.uid() is null or coalesce(role_name,'') not in ('admin','manager','printer') then return new;end if;
 if tg_op='UPDATE' and old.live_run_key is not null and (new.live_run_key is distinct from old.live_run_key or new.activity not in ('printing','paused') or new.connection<>'connected' or new.live_quality<>'consistent' or new.job_name is distinct from old.job_name) then
   select order_id into old_oid from mydtf_cmd_private.live_links where run_key=old.live_run_key and machine_id=old.machine_id;
   if old_oid is not null then perform mydtf_cmd_private.refresh(old_oid,true);end if;
 end if;
 if new.source='printexp' and new.connection='connected' and new.activity='idle' and new.machine_id is not null and new.read_at between now()-interval '30 seconds' and now()+interval '5 seconds' and public.dtf_industrial_machine_access(new.machine_id) then
   for old_oid in select distinct o2.id from public.dtf_orders o2 join mydtf_cmd_private.live_links b2 on b2.order_id=o2.id
     where o2.status='printing' and o2.machine_id=new.machine_id limit 20 loop
     perform mydtf_cmd_private.refresh(old_oid,true);
   end loop;
 end if;
 if new.source<>'printexp' or new.connection<>'connected' or new.activity not in ('printing','paused') or new.live_quality<>'consistent'
 or new.machine_id is null or nullif(new.live_run_key,'') is null or nullif(new.collector,'') is null
 or new.read_at is null or new.read_at not between now()-interval '30 seconds' and now()+interval '5 seconds' then return new;end if;
 n:=mydtf_cmd_private.code(new.job_name);if n is null or n<=0 then return new;end if;
 if not public.dtf_industrial_machine_access(new.machine_id) then return new;end if;
 -- Serialize on the machine before locking an order, like the existing printing RPC.
 perform 1 from public.dtf_machines where id=new.machine_id and active and printexp_id=new.printer_key and status not in ('down','maintenance') for update;
 if not found then return new;end if;
 select * into b from mydtf_cmd_private.live_links where run_key=new.live_run_key;
 if found then
   if b.machine_id=new.machine_id and b.printer_key=new.printer_key and b.collector=new.collector and b.job_name=new.job_name and b.run_id is null then
     perform mydtf_cmd_private.refresh(b.order_id,false);
   end if;
   return new;
 end if;
 if new.activity<>'printing' or not public.dtf_printexp_counts(new.machine_id) or exists(select 1 from public.dtf_print_runs where run_key=new.live_run_key) then return new;end if;
 select * into o from public.dtf_orders where code=n and status in ('ready_to_print','printing') and created_at<=new.read_at
 and (machine_id is null or machine_id=new.machine_id) for update;
 if not found or (role_name='printer' and o.printer_id is not null and o.printer_id<>auth.uid()) then return new;end if;
 if o.status='printing' and o.machine_id is distinct from new.machine_id then return new;end if;
 if o.printer_id is not null and exists(select 1 from public.dtf_machines m where m.id=new.machine_id and m.assigned_operator_id is not null and m.assigned_operator_id<>o.printer_id) then return new;end if;
 -- A second live key cannot start a second copy while a previous pass is still active.
 if exists(select 1 from mydtf_cmd_private.live_links b2 join public.dtf_machine_live x on x.live_run_key=b2.run_key
 where b2.order_id=o.id and b2.run_id is null and b2.run_key<>new.live_run_key and x.activity in ('printing','paused') and x.connection='connected' and x.read_at>=now()-interval '30 seconds') then return new;end if;
 begin
   perform public.dtf_require_shift();
   if o.status='ready_to_print' then perform public.dtf_start_printing(o.id,new.machine_id);end if;
   if role_name in ('admin','manager') and o.printer_id is null then
     update public.dtf_orders set printer_id=(select m.assigned_operator_id from public.dtf_machines m join public.dtf_profiles p on p.id=m.assigned_operator_id and p.active and p.role='printer' where m.id=new.machine_id)
     where id=o.id and printer_id is null and exists(select 1 from public.dtf_machines m join public.dtf_profiles p on p.id=m.assigned_operator_id and p.active and p.role='printer' where m.id=new.machine_id);
   end if;
   insert into mydtf_cmd_private.live_links(run_key,order_id,machine_id,printer_key,job_name,collector,first_seen,actor)
   values(new.live_run_key,o.id,new.machine_id,new.printer_key,new.job_name,new.collector,new.read_at,auth.uid()) on conflict(run_key) do nothing;
   perform mydtf_cmd_private.refresh(o.id,false);
 exception when raise_exception or insufficient_privilege then
   -- A business guard must not stop the machine telemetry collector.
   return new;
 end;
 return new;
end$function$
;

create function mydtf_cmd_private.guard_finish() returns trigger language plpgsql security definer set search_path='' as $$
declare pr jsonb;
begin
 if old.status in ('printing','ready_to_print') and new.status in ('printed','ready_pickup','shipped','delivered') and exists(select 1 from mydtf_cmd_private.live_links where order_id=old.id) then
   pr:=mydtf_quality_private.progress(old.id);
   if not coalesce((pr->>'ready')::boolean,false) or exists(
     select 1 from public.dtf_machine_live x join mydtf_cmd_private.live_links b on b.run_key=x.live_run_key and b.machine_id=x.machine_id
     where b.order_id=old.id and b.run_id is null and x.connection='connected' and x.activity in ('printing','paused') and x.read_at>=now()-interval '30 seconds'
   ) then raise exception 'لم تكتمل الأمتار المقبولة أو الطباعة ما زالت جارية — راجع الجودة';end if;
 end if;
 return new;
end$$;
create trigger mydtf_cmd_finish_guard before update of status on public.dtf_orders for each row execute function mydtf_cmd_private.guard_finish();
revoke all on all functions in schema mydtf_cmd_private from public,anon,authenticated;
notify pgrst,'reload schema';
