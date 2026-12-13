-- Measured handover, restricted to the authenticated administrator.
-- No change to authentication, stock deductions or historical runs.
create schema mydtf_handover_private;
revoke all on schema mydtf_handover_private from public,anon,authenticated;
create table mydtf_handover_private.boundaries(
 id uuid primary key default gen_random_uuid(),machine_id uuid not null references public.dtf_machines(id),
 old_worker uuid not null,new_worker uuid not null,at timestamptz not null,
 run_key text not null,printer_key text not null,collector text not null,
 read_at timestamptz not null,meters numeric not null check(meters>=0),
 actor uuid not null,unique(machine_id,at),check(old_worker<>new_worker)
);
alter table mydtf_handover_private.boundaries enable row level security;
revoke all on mydtf_handover_private.boundaries from public,anon,authenticated;
create index mydtf_boundary_run_idx on mydtf_handover_private.boundaries(machine_id,run_key,at);
create function public.dtf_nexus_handover_board() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null or public.dtf_my_role()::text is distinct from 'admin' then raise exception 'خاص بالمدير' using errcode='42501';end if;
 return jsonb_build_object('machines',coalesce((select jsonb_agg(jsonb_build_object('id',m.id,'name',m.name,'operator_id',m.assigned_operator_id,'operator',p.full_name,'activity',l.activity,'run_key',l.live_run_key,'job',l.job_name,'meters',l.printed_m,'read_at',l.read_at,'eligible',coalesce(m.assigned_operator_id is not null and l.activity='paused' and l.connection='connected' and l.live_quality='consistent' and l.live_run_key is not null and l.collector is not null and l.printed_m>=0 and l.printed_m<=l.planned_m and l.read_at between now()-interval '20 seconds' and now()+interval '5 seconds' and l.updated_at>=now()-interval '20 seconds',false)) order by m.name) from public.dtf_machines m left join public.dtf_profiles p on p.id=m.assigned_operator_id left join public.dtf_machine_live l on l.machine_id=m.id and l.printer_key=m.printexp_id where m.active),'[]'),
 'workers',coalesce((select jsonb_agg(jsonb_build_object('id',p.id,'name',p.full_name) order by p.full_name) from public.dtf_profiles p where p.role='printer' and p.active),'[]'));
end$$;
create function public.dtf_nexus_handover_paused(p_machine uuid,p_new_worker uuid,p_run_key text,p_meters numeric) returns void language plpgsql security definer set search_path='' as $$
declare m public.dtf_machines;l public.dtf_machine_live;h public.dtf_machine_handover;roll public.dtf_rolls;ts timestamptz;
begin
 if auth.uid() is null or public.dtf_my_role()::text is distinct from 'admin' then raise exception 'خاص بالمدير' using errcode='42501';end if;
 perform pg_catalog.pg_advisory_xact_lock(73001334);
 select * into m from public.dtf_machines where id=p_machine and active for update;
 if not found or m.assigned_operator_id is null or m.assigned_operator_id=p_new_worker then raise exception 'اختر عاملاً آخر على آلة معيّنة';end if;
 if not exists(select 1 from public.dtf_profiles where id=p_new_worker and role='printer' and active) or exists(select 1 from public.dtf_machines where id<>m.id and assigned_operator_id=p_new_worker) or exists(select 1 from public.eco_machines where active and operator_id=p_new_worker) then raise exception 'العامل غير متاح لهذه الآلة';end if;
 select * into h from public.dtf_machine_handover where machine_id=m.id and ended_at is null for update;
 if not found or h.operator_id is distinct from m.assigned_operator_id then raise exception 'سجل العامل الحالي غير مؤكد';end if;
 select * into l from public.dtf_machine_live where machine_id=m.id and printer_key=m.printexp_id for update;
 ts:=clock_timestamp();
 if not found or not coalesce(l.activity='paused' and l.connection='connected' and l.live_quality='consistent' and l.live_run_key=p_run_key and l.collector is not null and l.printed_m=p_meters and l.printed_m>=0 and l.printed_m<=l.planned_m and l.read_at between ts-interval '20 seconds' and ts+interval '5 seconds' and l.updated_at>=ts-interval '20 seconds',false) then raise exception 'أوقف الطباعة مؤقتاً وحدّث القراءة المؤكدة قبل التبديل';end if;
 if l.printed_m::text in ('NaN','Infinity','-Infinity') or exists(select 1 from mydtf_handover_private.boundaries b where b.machine_id=m.id and b.run_key=p_run_key and b.meters>p_meters) then raise exception 'قياس الأمتار غير متسق';end if;
 insert into mydtf_handover_private.boundaries(machine_id,old_worker,new_worker,at,run_key,printer_key,collector,read_at,meters,actor) values(m.id,m.assigned_operator_id,p_new_worker,ts,l.live_run_key,l.printer_key,l.collector,l.read_at,l.printed_m,auth.uid());
 select * into roll from public.dtf_rolls where machine_id=m.id and status='active' limit 1;
 update public.dtf_machine_handover set ended_at=ts,end_roll_code=roll.code,end_roll_m=roll.remaining_m,end_status=m.status::text where id=h.id;
 update public.dtf_machines set assigned_operator_id=p_new_worker,operator_id=p_new_worker where id=m.id;
 insert into public.dtf_machine_handover(machine_id,operator_id,assigned_by,started_at,start_roll_code,start_roll_m,start_status) values(m.id,p_new_worker,auth.uid(),ts,roll.code,roll.remaining_m,m.status::text);
 update public.dtf_orders set printer_id=p_new_worker where machine_id=m.id and status='printing' and printer_id=m.assigned_operator_id;
end$$;
create or replace function public.dtf_nexus_workforce_report(p_from date,p_to date) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare role_name text:=public.dtf_my_role()::text;result jsonb;
begin
 if auth.uid() is null or coalesce(role_name,'') not in ('admin','manager') then raise exception 'غير مسموح' using errcode='42501';end if;
 if p_from is null or p_to is null or p_from>p_to or p_to-p_from>93 then raise exception 'الفترة غير صحيحة';end if;
 with runs as (
 select r.id,r.machine_id,r.reported_m,r.started_at,r.ended_at,r.run_key,r.printer_key,r.collector
 from public.dtf_print_runs r where r.integrity_superseded_by is null and r.integrity_dismissed_at is null and not r.needs_review and r.reported_m>0 and r.reported_m::text not in ('NaN','Infinity','-Infinity') and r.started_at is not null and r.ended_at>=r.started_at and r.outcome in ('completed','cancelled','failed') and r.ended_at>=p_from::timestamp at time zone 'Africa/Algiers' and r.ended_at<(p_to+1)::timestamp at time zone 'Africa/Algiers'
 ), raw_parts as (
 select r.id,r.machine_id,r.reported_m,r.started_at,r.ended_at,h.operator_id worker,
 greatest(h.started_at,r.started_at) start_ts,least(coalesce(h.ended_at,r.ended_at),r.ended_at) end_ts,
 case when h.started_at<=r.started_at then 0::numeric else b1.meters end start_m,
 case when h.ended_at is null or h.ended_at>=r.ended_at then r.reported_m else b2.meters end end_m
 from runs r join public.dtf_machine_handover h on h.machine_id=r.machine_id and h.started_at<r.ended_at and (h.ended_at is null or h.ended_at>r.started_at)
 left join mydtf_handover_private.boundaries b1 on b1.machine_id=r.machine_id and b1.run_key=r.run_key and b1.printer_key=r.printer_key and b1.collector=r.collector and b1.at=h.started_at and b1.new_worker=h.operator_id and b1.read_at>=r.started_at
 left join mydtf_handover_private.boundaries b2 on b2.machine_id=r.machine_id and b2.run_key=r.run_key and b2.printer_key=r.printer_key and b2.collector=r.collector and b2.at=h.ended_at and b2.old_worker=h.operator_id and b2.read_at>=r.started_at
 ), ordered as (
 select a.*,lag(end_ts) over(partition by id order by start_ts,end_ts,worker) prev_end,lag(end_m) over(partition by id order by start_ts,end_ts,worker) prev_m
 from raw_parts a
 ), valid_runs as (
 select id,count(*) parts from ordered group by id
 having min(start_ts)=min(started_at) and max(end_ts)=max(ended_at)
 and bool_and(coalesce(end_ts>start_ts and start_m>=0 and end_m>=start_m and end_m<=reported_m and (prev_end is null or (prev_end=start_ts and prev_m=start_m)),false))
 and sum(end_m-start_m)=max(reported_m)
 ), attributed as (
 select o.id,o.machine_id,o.worker,o.end_m-o.start_m physical_m,extract(epoch from o.end_ts-o.start_ts) elapsed_seconds,v.parts>1 split from ordered o join valid_runs v on v.id=o.id
 union all
 select r.id,r.machine_id,null::uuid,r.reported_m,extract(epoch from r.ended_at-r.started_at),false from runs r where not exists(select 1 from valid_runs v where v.id=r.id)
 ), grouped as (
 select a.worker,coalesce(p.full_name,'غير منسوبة') worker_name,m.name machine,count(distinct a.id) runs,sum(a.physical_m) physical_m,sum(a.elapsed_seconds) elapsed_seconds,count(distinct a.id) filter(where a.split) split_runs from attributed a left join public.dtf_profiles p on p.id=a.worker left join public.dtf_machines m on m.id=a.machine_id group by a.worker,p.full_name,m.name
 )
 select coalesce(jsonb_agg(to_jsonb(grouped) order by worker_name,machine),'[]') into result from grouped;
 return result;
end$$;
revoke all on function public.dtf_nexus_handover_board(),public.dtf_nexus_handover_paused(uuid,uuid,text,numeric) from public,anon,authenticated;
grant execute on function public.dtf_nexus_handover_board(),public.dtf_nexus_handover_paused(uuid,uuid,text,numeric) to authenticated;
notify pgrst,'reload schema';