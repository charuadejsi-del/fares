-- Independent MY DTF: production quality is distinct from physical stock consumption.
create schema mydtf_quality_private;
revoke all on schema mydtf_quality_private from public,anon,authenticated;
create table mydtf_quality_private.links(
 run_id uuid primary key references public.dtf_print_runs(id),order_id uuid not null references public.dtf_orders(id),
 actor uuid not null references public.dtf_profiles(id),at timestamptz not null default now()
);
create index mydtf_quality_links_order_idx on mydtf_quality_private.links(order_id);
create table mydtf_quality_private.assessments(
 run_id uuid primary key references public.dtf_print_runs(id),request_id uuid not null unique,
 actor uuid not null references public.dtf_profiles(id),reported_m numeric not null check(reported_m>0),
 accepted_m numeric not null check(accepted_m>=0 and accepted_m<=reported_m),
 reason text not null check(length(reason) between 3 and 450),at timestamptz not null default now()
);
alter table mydtf_quality_private.links enable row level security;
alter table mydtf_quality_private.assessments enable row level security;
revoke all on all tables in schema mydtf_quality_private from public,anon,authenticated;
create function mydtf_quality_private.role_check() returns text language plpgsql stable security definer set search_path='' as $$
declare r text:=public.dtf_my_role()::text;
begin
 if auth.uid() is null or coalesce(r,'') not in ('admin','manager','printer') then raise exception 'غير مسموح' using errcode='42501';end if;
 return r;
end$$;
create function mydtf_quality_private.progress(p_order uuid) returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('target_m',t.target,'accepted_m',s.accepted,'remaining_m',greatest(t.target-s.accepted,0),'pending',s.pending,'passes',s.passes,'ready',t.target>0 and s.accepted>=t.target and s.pending=0)
 from public.dtf_orders o
 cross join lateral (select greatest(coalesce(nullif(o.final_length_cm,0),o.estimated_length_cm,0)/100,0) target)t
 cross join lateral (
 select coalesce(sum(case when not r.needs_review and r.reported_m>0 then
 case when a.run_id is not null and a.reported_m=r.reported_m then a.accepted_m when a.run_id is null and r.outcome='completed' then r.reported_m else 0 end else 0 end),0) accepted,
 count(*) filter(where r.needs_review or r.reported_m is null or r.reported_m<=0 or (a.run_id is not null and a.reported_m<>r.reported_m) or (r.outcome<>'completed' and a.run_id is null)) pending,count(*) passes
 from mydtf_quality_private.links l join public.dtf_print_runs r on r.id=l.run_id left join mydtf_quality_private.assessments a on a.run_id=r.id
 where l.order_id=o.id and r.integrity_superseded_by is null and r.integrity_dismissed_at is null
 )s where o.id=p_order
$$;
create function public.dtf_nexus_quality_link(p_run uuid,p_order uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare o public.dtf_orders;r public.dtf_print_runs;existing uuid;role_name text:=mydtf_quality_private.role_check();
begin
 perform public.dtf_require_shift();
 select * into o from public.dtf_orders where id=p_order for update;
 if not found or o.status<>'printing' or o.machine_id is null or o.print_started_at is null then raise exception 'الطلبية ليست قيد الطباعة';end if;
 select * into r from public.dtf_print_runs where id=p_run for update;
 if not found or r.machine_id is distinct from o.machine_id or r.started_at is null or r.started_at<o.print_started_at or r.ended_at is null or r.ended_at<r.started_at or r.integrity_superseded_by is not null or r.integrity_dismissed_at is not null or r.outcome not in ('completed','cancelled','failed') or not coalesce(r.reported_m>0 and r.reported_m::text not in ('NaN','Infinity','-Infinity'),false) then raise exception 'الطبعة لا تطابق هذه الطلبية أو الآلة أو تاريخ البدء';end if;
 if role_name='printer' and (o.printer_id is distinct from auth.uid() or not public.dtf_industrial_machine_access(o.machine_id)) then raise exception 'ليست طلبيتك' using errcode='42501';end if;
 if r.order_id is not null and r.order_id<>o.id then raise exception 'الطبعة مرتبطة بطلبية أخرى';end if;
 select order_id into existing from mydtf_quality_private.links where run_id=r.id;
 if found then if existing=o.id then return mydtf_quality_private.progress(o.id);end if;raise exception 'الطبعة مرتبطة بطلبية أخرى';end if;
 insert into mydtf_quality_private.links(run_id,order_id,actor) values(r.id,o.id,auth.uid());
 return mydtf_quality_private.progress(o.id);
end$$;
create function public.dtf_nexus_quality_assess(p_run uuid,p_accepted numeric,p_reason text,p_request uuid) returns jsonb language plpgsql security definer set search_path='' as $$
declare r public.dtf_print_runs;a mydtf_quality_private.assessments;role_name text:=mydtf_quality_private.role_check();oid uuid;o public.dtf_orders;
begin
 perform public.dtf_require_shift();
 select order_id into oid from mydtf_quality_private.links where run_id=p_run;
 if oid is null then raise exception 'اربط الطبعة بالطلبية أولاً';end if;
 select * into o from public.dtf_orders where id=oid for update;
 if o.status<>'printing' then raise exception 'الطلبية ليست قيد الطباعة';end if;
 select * into r from public.dtf_print_runs where id=p_run for update;
 if not found or r.machine_id is distinct from o.machine_id or r.integrity_superseded_by is not null or r.integrity_dismissed_at is not null or r.ended_at is null or r.needs_review or r.outcome not in ('completed','cancelled','failed') or not coalesce(r.reported_m>0,false) then raise exception 'راجع سجل الطباعة أولاً';end if;
 if role_name='printer' and (o.printer_id is distinct from auth.uid() or not public.dtf_industrial_machine_access(r.machine_id)) then raise exception 'ليست طبعتك' using errcode='42501';end if;
 if p_request is null or p_accepted is null or p_accepted::text in ('NaN','Infinity','-Infinity') or p_accepted<>round(p_accepted,3) or p_accepted<0 or p_accepted>r.reported_m or length(trim(coalesce(p_reason,''))) not between 3 and 450 then raise exception 'تحقق من الأمتار والسبب';end if;
 select * into a from mydtf_quality_private.assessments where run_id=p_run;
 if found then
 if a.request_id=p_request and a.actor=auth.uid() and a.accepted_m=p_accepted and a.reason=trim(p_reason) and a.reported_m=r.reported_m then return mydtf_quality_private.progress(oid);end if;
 raise exception 'سبق تقييم الطبعة';
 end if;
 insert into mydtf_quality_private.assessments(run_id,request_id,actor,reported_m,accepted_m,reason) values(p_run,p_request,auth.uid(),r.reported_m,p_accepted,trim(p_reason));
 return mydtf_quality_private.progress(oid);
end$$;
create function public.dtf_nexus_quality_board() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare role_name text:=mydtf_quality_private.role_check();orders jsonb;runs jsonb;
begin
 select coalesce(jsonb_agg(to_jsonb(x) order by x.code),'[]') into orders from (
 select o.id,o.code,o.machine_id,m.name machine_name,o.print_started_at,mydtf_quality_private.progress(o.id) progress,
 exists(select 1 from mydtf_quality_private.links l where l.order_id=o.id) tracked
 from public.dtf_orders o join public.dtf_machines m on m.id=o.machine_id
 where o.status='printing' and (role_name in ('admin','manager') or (o.printer_id=auth.uid() and public.dtf_industrial_machine_access(o.machine_id)))
 order by o.code limit 100)x;
 select coalesce(jsonb_agg(to_jsonb(x) order by x.ended_at desc,x.id),'[]') into runs from (
 select r.id,r.job_name,r.machine_id,m.name machine_name,r.outcome,r.reported_m,r.planned_m,r.deducted_m,r.counted_in_stock,r.needs_review,r.started_at,r.ended_at,l.order_id,o.code order_code,a.accepted_m,a.reason,
 case when a.run_id is not null and a.reported_m=r.reported_m then r.reported_m-a.accepted_m end waste_m
 from public.dtf_print_runs r join public.dtf_machines m on m.id=r.machine_id
 left join mydtf_quality_private.links l on l.run_id=r.id left join public.dtf_orders o on o.id=l.order_id left join mydtf_quality_private.assessments a on a.run_id=r.id
 where r.integrity_superseded_by is null and r.integrity_dismissed_at is null and r.ended_at is not null and r.outcome in ('completed','cancelled','failed') and r.reported_m>0
 and exists(select 1 from public.dtf_orders z where z.status='printing' and z.machine_id=r.machine_id and r.started_at>=z.print_started_at and (l.order_id is null or l.order_id=z.id) and (role_name in ('admin','manager') or (z.printer_id=auth.uid() and public.dtf_industrial_machine_access(z.machine_id))))
 order by r.ended_at desc,r.id limit 200)x;
 return jsonb_build_object('orders',orders,'runs',runs);
end$$;
create function mydtf_quality_private.guard_finish() returns trigger language plpgsql security definer set search_path='' as $$
declare pr jsonb;
begin
 if old.status in ('printing','ready_to_print') and new.status in ('printed','ready_pickup','shipped','delivered') and exists(select 1 from mydtf_quality_private.links where order_id=old.id) then
 pr:=mydtf_quality_private.progress(old.id);
 if not coalesce((pr->>'ready')::boolean,false) then raise exception 'الطلبية غير مكتملة — المتبقي % م، مراجعة %',pr->>'remaining_m',pr->>'pending';end if;
 end if;
 return new;
end$$;
create trigger mydtf_nexus_quality_finish before update of status on public.dtf_orders for each row execute function mydtf_quality_private.guard_finish();
revoke all on all functions in schema mydtf_quality_private from public,anon,authenticated;
revoke all on function public.dtf_nexus_quality_link(uuid,uuid),public.dtf_nexus_quality_assess(uuid,numeric,text,uuid),public.dtf_nexus_quality_board() from public,anon,authenticated;
grant execute on function public.dtf_nexus_quality_link(uuid,uuid),public.dtf_nexus_quality_assess(uuid,numeric,text,uuid),public.dtf_nexus_quality_board() to authenticated;
notify pgrst,'reload schema';