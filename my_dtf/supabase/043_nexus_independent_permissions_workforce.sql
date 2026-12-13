-- Per-worker restrictions for the new Nexus modules; no privilege escalation.
create schema mydtf_access_private;
revoke all on schema mydtf_access_private from public,anon,authenticated;
create table mydtf_access_private.restrictions(user_id uuid not null references public.dtf_profiles(id),capability text not null check(capability in ('finance','quality','files','stock_report')),allowed boolean not null,changed_by uuid not null,changed_at timestamptz not null default now(),primary key(user_id,capability));
create table mydtf_access_private.audit(id bigint generated always as identity primary key,user_id uuid not null,capability text not null,allowed boolean not null,actor uuid not null,at timestamptz not null default now());
alter table mydtf_access_private.restrictions enable row level security;
alter table mydtf_access_private.audit enable row level security;
revoke all on all tables in schema mydtf_access_private from public,anon,authenticated;
create function public.dtf_nexus_has_access(p_cap text) returns boolean language sql stable security definer set search_path='' as $$
 select coalesce(auth.uid() is not null and case p_cap
 when 'finance' then public.dtf_my_role() in ('admin','manager')
 when 'quality' then public.dtf_my_role() in ('admin','manager','printer')
 when 'files' then public.dtf_my_role() in ('admin','manager','designer','printer')
 when 'stock_report' then public.dtf_my_role() in ('admin','manager')
 else false end and (public.dtf_my_role()='admin' or coalesce((select allowed from mydtf_access_private.restrictions where user_id=auth.uid() and capability=p_cap),true)),false)
$$;
create function public.dtf_nexus_access_me() returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('finance',public.dtf_nexus_has_access('finance'),'quality',public.dtf_nexus_has_access('quality'),'files',public.dtf_nexus_has_access('files'),'stock_report',public.dtf_nexus_has_access('stock_report'))
$$;
create function public.dtf_nexus_access_board() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null or public.dtf_my_role()::text is distinct from 'admin' then raise exception 'خاص بالمدير' using errcode='42501';end if;
 return coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'name',p.full_name,'role',p.role,'active',p.active,'overrides',coalesce((select jsonb_object_agg(capability,allowed) from mydtf_access_private.restrictions where user_id=p.id),'{}')) order by p.full_name) from public.dtf_profiles p where p.role in ('manager','designer','printer')),'[]');
end$$;
create function public.dtf_nexus_access_set(p_user uuid,p_cap text,p_allowed boolean) returns void language plpgsql security definer set search_path='' as $$
declare r text;
begin
 if auth.uid() is null or public.dtf_my_role()::text is distinct from 'admin' then raise exception 'خاص بالمدير' using errcode='42501';end if;
 select role::text into r from public.dtf_profiles where id=p_user and active;
 if p_allowed is null or not coalesce(case p_cap when 'finance' then r='manager' when 'quality' then r in ('manager','printer') when 'files' then r in ('manager','designer','printer') when 'stock_report' then r='manager' else false end,false) then raise exception 'صلاحية غير متاحة لهذا الدور';end if;
 insert into mydtf_access_private.restrictions(user_id,capability,allowed,changed_by) values(p_user,p_cap,p_allowed,auth.uid()) on conflict(user_id,capability) do update set allowed=excluded.allowed,changed_by=excluded.changed_by,changed_at=now();
 insert into mydtf_access_private.audit(user_id,capability,allowed,actor) values(p_user,p_cap,p_allowed,auth.uid());
end$$;
create function public.dtf_nexus_workforce_report(p_from date,p_to date) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare role_name text:=public.dtf_my_role()::text;result jsonb;
begin
 if auth.uid() is null or coalesce(role_name,'') not in ('admin','manager') then raise exception 'غير مسموح' using errcode='42501';end if;
 if p_from is null or p_to is null or p_from>p_to or p_to-p_from>93 then raise exception 'الفترة غير صحيحة';end if;
 with attributed as (
  select r.id,r.machine_id,r.reported_m,r.outcome,r.started_at,r.ended_at,(select case when count(*)=1 then (array_agg(h.operator_id))[1] end from public.dtf_machine_handover h where h.machine_id=r.machine_id and h.started_at<=r.started_at and (h.ended_at is null or h.ended_at>=r.ended_at)) worker
  from public.dtf_print_runs r where r.integrity_superseded_by is null and r.integrity_dismissed_at is null and not r.needs_review and r.reported_m>0 and r.reported_m::text not in ('NaN','Infinity','-Infinity') and r.started_at is not null and r.ended_at>=r.started_at and r.outcome in ('completed','cancelled','failed') and r.ended_at>=p_from::timestamp at time zone 'Africa/Algiers' and r.ended_at<(p_to+1)::timestamp at time zone 'Africa/Algiers'
 ), grouped as (
  select a.worker,coalesce(p.full_name,'غير منسوبة') worker_name,m.name machine,count(*) runs,sum(a.reported_m) physical_m,sum(extract(epoch from (a.ended_at-a.started_at))) elapsed_seconds from attributed a left join public.dtf_profiles p on p.id=a.worker left join public.dtf_machines m on m.id=a.machine_id group by a.worker,p.full_name,m.name
 )
 select coalesce(jsonb_agg(to_jsonb(grouped) order by worker_name,machine),'[]') into result from grouped;
 return result;
end$$;
revoke all on function public.dtf_nexus_has_access(text),public.dtf_nexus_access_me(),public.dtf_nexus_access_board(),public.dtf_nexus_access_set(uuid,text,boolean),public.dtf_nexus_workforce_report(date,date) from public,anon,authenticated;
grant execute on function public.dtf_nexus_has_access(text),public.dtf_nexus_access_me(),public.dtf_nexus_access_board(),public.dtf_nexus_access_set(uuid,text,boolean),public.dtf_nexus_workforce_report(date,date) to authenticated;
CREATE OR REPLACE FUNCTION public.dtf_nexus_file_board(p_order uuid DEFAULT NULL::uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare r text:=public.dtf_my_role()::text;
begin
 if auth.uid() is null or not public.dtf_nexus_has_access('files') then raise exception 'غير مسموح' using errcode='42501';end if;
 return coalesce((select jsonb_agg(to_jsonb(x) order by x.code desc) from(
 select o.id,o.code,o.status::text status,o.designer_id,o.printer_id,exists(select 1 from mydtf_files_private.repairs a where a.order_id=o.id and a.resolved_at is null) repair_pending,
 coalesce((select jsonb_agg(to_jsonb(f) order by f.at desc) from mydtf_files_private.files f where f.order_id=o.id),'[]') files
 from public.dtf_orders o where public.dtf_can_see_order(o.id) and (p_order is not null and o.id=p_order or p_order is null and (o.status in ('new','in_design','ready_to_print','printing') or exists(select 1 from mydtf_files_private.repairs a where a.order_id=o.id and a.resolved_at is null))) order by o.code desc limit 100)x),'[]');
end$function$
;
CREATE OR REPLACE FUNCTION public.dtf_nexus_file_register(p_id uuid, p_order uuid, p_path text, p_name text, p_kind text, p_note text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare o public.dtf_orders;f mydtf_files_private.files;r text:=public.dtf_my_role()::text;n text:=trim(coalesce(p_note,''));
begin
 if auth.uid() is null or not public.dtf_nexus_has_access('files') then raise exception 'غير مسموح' using errcode='42501';end if;
 perform public.dtf_require_shift();
 if p_id is null or p_order is null or p_path is null or p_path not like auth.uid()::text||'/'||p_id::text||'/%' or p_path!~'\.(png|jpe?g|pdf|psd|ai|tiff?)$' and lower(p_path)!~'\.(png|jpe?g|pdf|psd|ai|tiff?)$' or length(trim(coalesce(p_name,''))) not between 1 and 240 or length(n)>450 or p_kind not in ('source','design','issue','correction') then raise exception 'بيانات الملف غير صحيحة';end if;
 select * into o from public.dtf_orders where id=p_order for update;
 if not found or not public.dtf_can_see_order(o.id) then raise exception 'غير مسموح' using errcode='42501';end if;
 select * into f from mydtf_files_private.files where id=p_id;
 if found then
 if f.order_id=p_order and f.path=p_path and f.kind=p_kind and f.actor=auth.uid() and f.note=n then return to_jsonb(f);end if;
 raise exception 'معرف الملف مستخدم';
 end if;
 if not exists(select 1 from storage.objects where bucket_id='dtf-production-files' and name=p_path) then raise exception 'لم يكتمل تحميل الملف';end if;
 if p_kind='source' then
 if r not in ('admin','manager') or o.status not in ('new','in_design') then raise exception 'ملف الاستقبال خاص بالإدارة';end if;
 elsif p_kind='design' then
 if o.status<>'in_design' or (r not in ('admin','manager') and (r<>'designer' or o.designer_id is distinct from auth.uid())) then raise exception 'الملف ليس في مرحلة التصميم';end if;
 elsif p_kind='issue' then
 if o.status not in ('ready_to_print','printing') or o.designer_id is null or length(n)<3 or (r not in ('admin','manager') and (r<>'printer' or not public.dtf_can_see_order(o.id))) then raise exception 'اختر طلبية لها مصمم واكتب سبب المشكلة';end if;
 if exists(select 1 from mydtf_files_private.repairs where order_id=o.id and resolved_at is null) then raise exception 'توجد مراجعة مفتوحة بالفعل';end if;
 elsif p_kind='correction' then
 if not exists(select 1 from mydtf_files_private.repairs where order_id=o.id and resolved_at is null) or (r not in ('admin','manager') and (r<>'designer' or o.designer_id is distinct from auth.uid())) then raise exception 'لا توجد مراجعة مسندة إليك';end if;
 end if;
 insert into mydtf_files_private.files(id,order_id,path,name,kind,note,actor) values(p_id,p_order,p_path,trim(p_name),p_kind,n,auth.uid()) returning * into f;
 if p_kind='issue' then
 insert into mydtf_files_private.repairs(order_id,issue_file) values(o.id,p_id) on conflict(order_id) do update set issue_file=excluded.issue_file,correction_file=null,opened_at=now(),resolved_at=null;
 insert into public.dtf_issues(order_id,reported_by,designer_id,printer_id,description) values(o.id,auth.uid(),o.designer_id,o.printer_id,'ملف للمراجعة: '||n);
 insert into public.dtf_notifications(user_id,title,body) values(o.designer_id,'ملف يحتاج تصحيحاً','MD'||o.code||' · '||n);
 elsif p_kind='correction' then
 update mydtf_files_private.repairs set correction_file=p_id,resolved_at=now() where order_id=o.id;
 if o.printer_id is not null then insert into public.dtf_notifications(user_id,title,body) values(o.printer_id,'ملف مصحّح جاهز','MD'||o.code);end if;
 end if;
 return to_jsonb(f);
end$function$
;
CREATE OR REPLACE FUNCTION public.dtf_fast_boot()
 RETURNS jsonb
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare profile jsonb;role_name text;cfg jsonb;team jsonb;pin jsonb;
begin
 if auth.uid() is null then raise exception 'Unauthorized' using errcode='42501';end if;
 select to_jsonb(p),p.role::text into profile,role_name from public.dtf_profiles p where p.id=auth.uid() and p.active and p.role<>'client';
 if profile is null then raise exception 'هذا الحساب ليس من فريق الورشة' using errcode='42501';end if;
 select to_jsonb(s) into cfg from public.dtf_settings s limit 1;
 select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'full_name',p.full_name,'role',p.role,'active',p.active,'phone',p.phone) order by p.full_name),'[]'::jsonb) into team from public.dtf_profiles p where p.role<>'client';
 if role_name<>'admin' then select to_jsonb(x) into pin from public.dtf_pin_status() x;end if;
 return jsonb_build_object('profile',profile,'settings',cfg,'staff',team,'pin',pin,'access',public.dtf_nexus_access_me());
end$function$
;
CREATE OR REPLACE FUNCTION public.dtf_nexus_file_read(p_path text)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select coalesce(auth.uid() is not null and public.dtf_nexus_has_access('files') and (split_part(p_path,'/',1)=auth.uid()::text or exists(select 1 from mydtf_files_private.files f join public.dtf_orders o on o.id=f.order_id where f.path=p_path and public.dtf_can_see_order(o.id))),false)
$function$
;
CREATE OR REPLACE FUNCTION public.dtf_nexus_stock_report(p_from date, p_to date)
 RETURNS jsonb
 LANGUAGE plpgsql
 STABLE
 SET search_path TO ''
AS $function$
declare totals jsonb;machines jsonb;suppliers jsonb;supplies jsonb;
begin
 if auth.uid() is null or not public.dtf_nexus_has_access('stock_report') then raise exception 'غير مسموح' using errcode='42501';end if;
 if p_from is null or p_to is null or p_from>p_to or p_to-p_from>366 then raise exception 'الفترة غير صحيحة';end if;
 select jsonb_build_object('printed_m',coalesce(sum(f.meters) filter(where f.kind='print'),0),'waste_m',coalesce(sum(f.meters) filter(where f.kind='waste'),0),'film_cost',coalesce(sum(f.meters*r.unit_price/nullif(r.length_m,0)) filter(where f.kind in ('print','waste')),0),'unpriced_m',coalesce(sum(f.meters) filter(where f.kind in ('print','waste') and (r.unit_price is null or r.unit_price<=0 or r.length_m<=0)),0))
 into totals from public.dtf_film_moves f left join public.dtf_rolls r on r.id=f.roll_id where f.created_at>=p_from::timestamp at time zone 'Africa/Algiers' and f.created_at<(p_to+1)::timestamp at time zone 'Africa/Algiers';
 select coalesce(jsonb_agg(to_jsonb(x) order by x.name),'[]') into machines from (
 select f.machine_id,coalesce(m.name,'غير محددة') name,coalesce(sum(f.meters) filter(where f.kind='print'),0) printed_m,coalesce(sum(f.meters) filter(where f.kind='waste'),0) waste_m,coalesce(sum(f.meters*r.unit_price/nullif(r.length_m,0)) filter(where f.kind in ('print','waste')),0) film_cost,
 coalesce(sum(f.meters) filter(where f.kind in ('print','waste') and (r.unit_price is null or r.unit_price<=0 or r.length_m<=0)),0) unpriced_m
 from public.dtf_film_moves f left join public.dtf_machines m on m.id=f.machine_id left join public.dtf_rolls r on r.id=f.roll_id
 where f.created_at>=p_from::timestamp at time zone 'Africa/Algiers' and f.created_at<(p_to+1)::timestamp at time zone 'Africa/Algiers' and f.kind in ('print','waste') group by f.machine_id,m.name)x;
 select coalesce(jsonb_agg(to_jsonb(x) order by x.name),'[]') into suppliers from (
 select coalesce(nullif(trim(supplier),''),'غير محدد') name,count(*) rolls,sum(length_m) purchased_m,sum(remaining_m) remaining_m,sum(unit_price) purchase_cost from public.dtf_rolls where purchased_at>=p_from::timestamp at time zone 'Africa/Algiers' and purchased_at<(p_to+1)::timestamp at time zone 'Africa/Algiers' group by 1)x;
 select coalesce(jsonb_agg(to_jsonb(x) order by x.kind),'[]') into supplies from (
 select kind,stock,alert,avg_price,stock<=alert low from public.dtf_supplies)x;
 return jsonb_build_object('totals',totals,'machines',machines,'suppliers',suppliers,'supplies',supplies);
end$function$
;
CREATE OR REPLACE FUNCTION mydtf_quality_private.role_check()
 RETURNS text
 LANGUAGE plpgsql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare r text:=public.dtf_my_role()::text;
begin
 if auth.uid() is null or not public.dtf_nexus_has_access('quality') then raise exception 'غير مسموح' using errcode='42501';end if;
 return r;
end$function$
;
CREATE OR REPLACE FUNCTION mydtf_finance_private.guard(p_write boolean DEFAULT false)
 RETURNS void
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
begin
 if auth.uid() is null or not public.dtf_nexus_has_access('finance') then raise exception 'غير مسموح' using errcode='42501';end if;
 if p_write then perform public.dtf_require_shift();end if;
end$function$
;

alter policy mydtf_prod_file_insert on storage.objects with check(bucket_id='dtf-production-files' and (storage.foldername(name))[1]=auth.uid()::text and public.dtf_nexus_has_access('files') and name~'^[0-9a-f-]{36}/[0-9a-f-]{36}/[A-Za-z0-9._-]{1,200}$');
notify pgrst,'reload schema';