-- Independent private versioned production files; original client images untouched.
create schema mydtf_files_private;
revoke all on schema mydtf_files_private from public,anon,authenticated;
create table mydtf_files_private.files(id uuid primary key,order_id uuid not null references public.dtf_orders(id),path text not null unique,name text not null,kind text not null check(kind in ('source','design','issue','correction')),note text not null,actor uuid not null,at timestamptz not null default now());
create index mydtf_file_order on mydtf_files_private.files(order_id,at desc);
create table mydtf_files_private.repairs(order_id uuid primary key references public.dtf_orders(id),issue_file uuid not null references mydtf_files_private.files(id),correction_file uuid references mydtf_files_private.files(id),opened_at timestamptz not null default now(),resolved_at timestamptz);
alter table mydtf_files_private.files enable row level security;
alter table mydtf_files_private.repairs enable row level security;
revoke all on all tables in schema mydtf_files_private from public,anon,authenticated;
insert into storage.buckets(id,name,public,file_size_limit) values('dtf-production-files','dtf-production-files',false,52428800);
create function public.dtf_nexus_file_read(p_path text) returns boolean language sql stable security definer set search_path='' as $$
 select coalesce(auth.uid() is not null and public.dtf_my_role() in ('admin','manager','designer','printer') and (split_part(p_path,'/',1)=auth.uid()::text or exists(select 1 from mydtf_files_private.files f join public.dtf_orders o on o.id=f.order_id where f.path=p_path and public.dtf_can_see_order(o.id))),false)
$$;
revoke all on function public.dtf_nexus_file_read(text) from public,anon,authenticated;
grant execute on function public.dtf_nexus_file_read(text) to authenticated;
create policy mydtf_prod_file_insert on storage.objects for insert to authenticated with check(bucket_id='dtf-production-files' and (storage.foldername(name))[1]=auth.uid()::text and public.dtf_my_role() in ('admin','manager','designer','printer') and name~'^[0-9a-f-]{36}/[0-9a-f-]{36}/[A-Za-z0-9._-]{1,200}$');
create policy mydtf_prod_file_read on storage.objects for select to authenticated using(bucket_id='dtf-production-files' and public.dtf_nexus_file_read(name));
create function public.dtf_nexus_file_register(p_id uuid,p_order uuid,p_path text,p_name text,p_kind text,p_note text) returns jsonb language plpgsql security definer set search_path='' as $$
declare o public.dtf_orders;f mydtf_files_private.files;r text:=public.dtf_my_role()::text;n text:=trim(coalesce(p_note,''));
begin
 if auth.uid() is null or coalesce(r,'') not in ('admin','manager','designer','printer') then raise exception 'غير مسموح' using errcode='42501';end if;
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
end$$;
create function public.dtf_nexus_file_board(p_order uuid default null) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare r text:=public.dtf_my_role()::text;
begin
 if auth.uid() is null or coalesce(r,'') not in ('admin','manager','designer','printer') then raise exception 'غير مسموح' using errcode='42501';end if;
 return coalesce((select jsonb_agg(to_jsonb(x) order by x.code desc) from(
 select o.id,o.code,o.status::text status,o.designer_id,o.printer_id,exists(select 1 from mydtf_files_private.repairs a where a.order_id=o.id and a.resolved_at is null) repair_pending,
 coalesce((select jsonb_agg(to_jsonb(f) order by f.at desc) from mydtf_files_private.files f where f.order_id=o.id),'[]') files
 from public.dtf_orders o where public.dtf_can_see_order(o.id) and (p_order is not null and o.id=p_order or p_order is null and (o.status in ('new','in_design','ready_to_print','printing') or exists(select 1 from mydtf_files_private.repairs a where a.order_id=o.id and a.resolved_at is null))) order by o.code desc limit 100)x),'[]');
end$$;
create function mydtf_files_private.guard_repair() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if old.status is distinct from new.status and new.status in ('printing','printed','ready_pickup','shipped','delivered') and exists(select 1 from mydtf_files_private.repairs where order_id=old.id and resolved_at is null) then raise exception 'الملف قيد التصحيح — انتظر النسخة المصححة';end if;
 return new;
end$$;
create trigger mydtf_repair_guard before update of status on public.dtf_orders for each row execute function mydtf_files_private.guard_repair();
revoke all on all functions in schema mydtf_files_private from public,anon,authenticated;
revoke all on function public.dtf_nexus_file_register(uuid,uuid,text,text,text,text),public.dtf_nexus_file_board(uuid) from public,anon,authenticated;
grant execute on function public.dtf_nexus_file_register(uuid,uuid,text,text,text,text),public.dtf_nexus_file_board(uuid) to authenticated;
notify pgrst,'reload schema';