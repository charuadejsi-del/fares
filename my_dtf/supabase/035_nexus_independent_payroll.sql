-- Hourly wages ledger: no client-side financial writes, no legacy accounting changes.
create schema nexus_payroll_private;
revoke all on schema nexus_payroll_private from public,anon,authenticated;
create table nexus_payroll_private.rates(worker_id uuid references public.dtf_profiles(id) not null,effective date not null,rate bigint not null check(rate between 1 and 10000000000),actor uuid not null,at timestamptz not null default now(),primary key(worker_id,effective));
create table nexus_payroll_private.days(worker_id uuid references public.dtf_profiles(id) not null,day date not null,minutes integer not null check(minutes between 0 and 1440),reason text not null,actor uuid not null,at timestamptz not null default now(),primary key(worker_id,day));
create table nexus_payroll_private.advances(id uuid primary key,worker_id uuid references public.dtf_profiles(id) not null,day date not null,amount bigint not null check(amount>0),note text not null,actor uuid not null,at timestamptz not null default now());
create table nexus_payroll_private.periods(id uuid primary key default gen_random_uuid(),worker_id uuid references public.dtf_profiles(id) not null,from_day date not null,to_day date not null,snapshot jsonb not null,actor uuid not null,at timestamptz not null default now(),check(from_day<=to_day));
create index nexus_payroll_period_worker on nexus_payroll_private.periods(worker_id,from_day,to_day);
create table nexus_payroll_private.slips(id uuid primary key,period_id uuid not null references nexus_payroll_private.periods(id),worker_id uuid not null references public.dtf_profiles(id),amount bigint not null check(amount>=0),snapshot jsonb not null,actor uuid not null,at timestamptz not null default now());
create index nexus_payroll_slip_period on nexus_payroll_private.slips(period_id);
create table nexus_payroll_private.audit(id bigint generated always as identity primary key,worker_id uuid not null,actor uuid not null,kind text not null,payload jsonb not null,at timestamptz not null default now());
alter table nexus_payroll_private.rates enable row level security;
alter table nexus_payroll_private.days enable row level security;
alter table nexus_payroll_private.advances enable row level security;
alter table nexus_payroll_private.periods enable row level security;
alter table nexus_payroll_private.slips enable row level security;
alter table nexus_payroll_private.audit enable row level security;
revoke all on all tables in schema nexus_payroll_private from public,anon,authenticated;
create function nexus_payroll_private.require_admin() returns void language plpgsql security definer set search_path='' as $$begin
 if auth.uid() is null or public.dtf_my_role()::text is distinct from 'admin' then raise exception 'غير مسموح';end if;
end$$;
create function nexus_payroll_private.lock_worker(w uuid) returns void language plpgsql security definer set search_path='' as $$begin
 perform nexus_payroll_private.require_admin();
 if not exists(select 1 from public.dtf_profiles where id=w and role::text not in ('admin','client')) then raise exception 'عامل غير موجود';end if;
 perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended('payroll:'||w::text,0));
end$$;
create function nexus_payroll_private.check_day(w uuid,d date) returns void language plpgsql security definer set search_path='' as $$begin
 if d is null or d>(now() at time zone 'Africa/Algiers')::date or exists(select 1 from nexus_payroll_private.periods where worker_id=w and d between from_day and to_day) then raise exception 'التاريخ غير صالح أو ضمن فترة محفوظة';end if;
end$$;
create function public.dtf_payroll_state() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin perform nexus_payroll_private.require_admin();
 return jsonb_build_object('version',1,
 'rates',coalesce((select jsonb_object_agg(w,v) from (select worker_id w,jsonb_agg(jsonb_build_object('from',effective,'rate',rate) order by effective)v from nexus_payroll_private.rates group by worker_id)x),'{}'::jsonb),
 'days',coalesce((select jsonb_object_agg(w,v) from (select worker_id w,jsonb_object_agg(day,jsonb_build_object('date',day,'minutes',minutes,'review',false,'source','manual','reason',reason))v from nexus_payroll_private.days group by worker_id)x),'{}'::jsonb),
 'advances',coalesce((select jsonb_agg(jsonb_build_object('id',id,'workerId',worker_id,'date',day,'amount',amount,'note',note,'at',at) order by at desc) from nexus_payroll_private.advances),'[]'::jsonb),
 'periods',coalesce((select jsonb_agg(snapshot order by at desc) from nexus_payroll_private.periods),'[]'::jsonb),
 'slips',coalesce((select jsonb_agg(snapshot order by at desc) from nexus_payroll_private.slips),'[]'::jsonb));
end$$;
create function public.dtf_payroll_rate(p_worker uuid,p_from date,p_rate bigint) returns void language plpgsql security definer set search_path='' as $$
begin perform nexus_payroll_private.lock_worker(p_worker);
 if p_from is null or p_rate is null or p_rate not between 1 and 10000000000 then raise exception 'سعر غير صالح';end if;
 insert into nexus_payroll_private.rates(worker_id,effective,rate,actor) values(p_worker,p_from,p_rate,auth.uid()) on conflict(worker_id,effective) do update set rate=excluded.rate,actor=excluded.actor,at=now();
 insert into nexus_payroll_private.audit(worker_id,actor,kind,payload) values(p_worker,auth.uid(),'rate',jsonb_build_object('from',p_from,'rate',p_rate));
end$$;
create function public.dtf_payroll_day(p_worker uuid,p_day date,p_minutes integer,p_reason text) returns void language plpgsql security definer set search_path='' as $$
begin perform nexus_payroll_private.lock_worker(p_worker);perform nexus_payroll_private.check_day(p_worker,p_day);
 if p_minutes is null or p_minutes not between 0 and 1440 or length(trim(coalesce(p_reason,''))) not between 1 and 200 then raise exception 'مدة أو سبب غير صالح';end if;
 insert into nexus_payroll_private.days(worker_id,day,minutes,reason,actor) values(p_worker,p_day,p_minutes,trim(p_reason),auth.uid()) on conflict(worker_id,day) do update set minutes=excluded.minutes,reason=excluded.reason,actor=excluded.actor,at=now();
 insert into nexus_payroll_private.audit(worker_id,actor,kind,payload) values(p_worker,auth.uid(),'day',jsonb_build_object('day',p_day,'minutes',p_minutes,'reason',p_reason));
end$$;
create function public.dtf_payroll_advance(p_worker uuid,p_day date,p_amount bigint,p_note text,p_request uuid) returns void language plpgsql security definer set search_path='' as $$
declare a nexus_payroll_private.advances;
begin perform nexus_payroll_private.lock_worker(p_worker);
 select * into a from nexus_payroll_private.advances where id=p_request;
 if found then if a.worker_id<>p_worker or a.day is distinct from p_day or a.amount is distinct from p_amount or a.note is distinct from coalesce(p_note,'') then raise exception 'رقم العملية مستخدم';end if;return;end if;
 perform nexus_payroll_private.check_day(p_worker,p_day);
 if p_request is null or p_amount is null or p_amount not between 1 and 10000000000 or length(coalesce(p_note,''))>200 then raise exception 'تسبيق غير صالح';end if;
 insert into nexus_payroll_private.advances(id,worker_id,day,amount,note,actor) values(p_request,p_worker,p_day,p_amount,coalesce(p_note,''),auth.uid());
 insert into nexus_payroll_private.audit(worker_id,actor,kind,payload) values(p_worker,auth.uid(),'advance',jsonb_build_object('id',p_request,'day',p_day,'amount',p_amount));
end$$;
create function public.dtf_payroll_settle(p_worker uuid,p_from date,p_to date,p_amount bigint,p_method text,p_request uuid,p_expected_gross bigint,p_expected_advance bigint,p_expected_paid bigint,p_expected_minutes integer) returns jsonb language plpgsql security definer set search_path='' as $$
declare per nexus_payroll_private.periods;old nexus_payroll_private.slips;v_lines jsonb;v_advances jsonb;v_gross bigint;v_advance bigint;v_paid bigint;v_minutes integer;issues boolean;v_due bigint;v_id uuid;v_name text;v_snapshot jsonb;v_slip jsonb;
begin perform nexus_payroll_private.lock_worker(p_worker);
 if p_request is null or p_from is null or p_to is null or p_from>p_to or p_to-p_from>366 or p_to>(now() at time zone 'Africa/Algiers')::date or p_amount is null or p_amount<0 or p_method is null or p_method not in ('cash','transfer','other') then raise exception 'عملية غير صالحة';end if;
 select * into old from nexus_payroll_private.slips where id=p_request;
 if found then if old.worker_id<>p_worker or old.amount<>p_amount or old.snapshot->>'from'<>p_from::text or old.snapshot->>'to'<>p_to::text or old.snapshot->>'method'<>p_method then raise exception 'رقم العملية مستخدم';end if;return old.snapshot;end if;
 select * into per from nexus_payroll_private.periods where worker_id=p_worker and from_day=p_from and to_day=p_to;
 if found then
  v_id:=per.id;v_snapshot:=per.snapshot;v_gross:=(v_snapshot->>'gross')::bigint;v_advance:=(v_snapshot->>'advance')::bigint;v_minutes:=(v_snapshot->>'minutes')::integer;
 else
  if exists(select 1 from nexus_payroll_private.periods where worker_id=p_worker and from_day<=p_to and to_day>=p_from) then raise exception 'الفترة تتداخل مع كشف محفوظ';end if;
  with attendance as (
   select work_date as day,bool_or(clock_out is null or coalesce(auto_closed,false) or clock_out<=clock_in or clock_in is null) review,
   range_agg(tstzrange(clock_in,clock_out,'[)')) filter(where clock_in is not null and clock_out>clock_in and not coalesce(auto_closed,false)) span
   from public.dtf_attendance where user_id=p_worker and work_date between p_from and p_to group by work_date
  ), durations as (
   select day,review,coalesce((select round(sum(extract(epoch from upper(r)-lower(r)))/60)::integer from unnest(span) r),0) minutes,
   (select min(lower(r)) from unnest(span) r) clock_in,(select max(upper(r)) from unnest(span) r) clock_out from attendance
  ), combined as (
   select coalesce(d.day,a.day) as day,coalesce(d.minutes,a.minutes) minutes,case when d.day is not null then false else a.review or a.minutes>1440 end review,
   case when d.day is not null then null else a.clock_in end clock_in,case when d.day is not null then null else a.clock_out end clock_out,
   case when d.day is not null then 'manual' else 'attendance' end source,d.reason
   from durations a full join (select * from nexus_payroll_private.days where worker_id=p_worker and day between p_from and p_to)d on d.day=a.day
  ), valued as (
   select c.*,r.rate,case when c.review or r.rate is null then null else round(c.minutes*r.rate::numeric/60)::bigint end amount
   from combined c left join lateral(select rate from nexus_payroll_private.rates where worker_id=p_worker and effective<=c.day order by effective desc limit 1)r on true
  )
  select coalesce(jsonb_agg(jsonb_build_object('date',day,'minutes',minutes,'review',review,'source',source,'reason',reason,'in',clock_in,'out',clock_out,'rate',rate,'amount',amount) order by day),'[]'::jsonb),coalesce(sum(amount),0),coalesce(sum(minutes),0),coalesce(bool_or(amount is null),false)
  into v_lines,v_gross,v_minutes,issues from valued;
  if issues or jsonb_array_length(v_lines)=0 then raise exception 'راجع الساعات والأجر أولاً';end if;
  select coalesce(jsonb_agg(jsonb_build_object('id',id,'workerId',worker_id,'date',day,'amount',amount,'note',note,'at',at) order by day,at),'[]'::jsonb),coalesce(sum(amount),0)
  into v_advances,v_advance from nexus_payroll_private.advances where worker_id=p_worker and day between p_from and p_to;
  select full_name into v_name from public.dtf_profiles where id=p_worker;
  v_id:=gen_random_uuid();v_snapshot:=jsonb_build_object('id',v_id,'workerId',p_worker,'workerName',v_name,'from',p_from,'to',p_to,'lines',v_lines,'advances',v_advances,'gross',v_gross,'advance',v_advance,'minutes',v_minutes,'paid',0,'locked',true,'issues',false);
 end if;
 select coalesce(sum(amount),0) into v_paid from nexus_payroll_private.slips where period_id=v_id;
 if v_gross is distinct from p_expected_gross or v_advance is distinct from p_expected_advance or v_paid is distinct from p_expected_paid or v_minutes is distinct from p_expected_minutes then raise exception 'تغير الحساب — حدّث الكشف قبل التسديد';end if;
 v_due:=v_gross-v_advance-v_paid;
 if v_due<0 or p_amount>v_due or (p_amount=0 and (v_due<>0 or exists(select 1 from nexus_payroll_private.slips where period_id=v_id))) then raise exception 'المبلغ يتجاوز المتبقي أو سبق التسديد';end if;
 if per.id is null then insert into nexus_payroll_private.periods(id,worker_id,from_day,to_day,snapshot,actor) values(v_id,p_worker,p_from,p_to,v_snapshot,auth.uid());end if;
 v_slip:=v_snapshot||jsonb_build_object('id',p_request,'periodId',v_id,'previous',v_paid,'amount',p_amount,'remaining',v_due-p_amount,'method',p_method,'at',now());
 insert into nexus_payroll_private.slips(id,period_id,worker_id,amount,snapshot,actor) values(p_request,v_id,p_worker,p_amount,v_slip,auth.uid());
 insert into nexus_payroll_private.audit(worker_id,actor,kind,payload) values(p_worker,auth.uid(),'settle',jsonb_build_object('id',p_request,'amount',p_amount,'period',v_id));
 return v_slip;
end$$;
create function public.dtf_payroll_my_slips() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin if auth.uid() is null or coalesce(public.dtf_my_role()::text,'client') in ('client','admin') then raise exception 'غير مسموح';end if;
 return coalesce((select jsonb_agg(snapshot order by at desc) from nexus_payroll_private.slips where worker_id=auth.uid()),'[]'::jsonb);
end$$;
revoke all on all functions in schema nexus_payroll_private from public,anon,authenticated;
revoke all on function public.dtf_payroll_state(),public.dtf_payroll_rate(uuid,date,bigint),public.dtf_payroll_day(uuid,date,integer,text),public.dtf_payroll_advance(uuid,date,bigint,text,uuid),public.dtf_payroll_settle(uuid,date,date,bigint,text,uuid,bigint,bigint,bigint,integer),public.dtf_payroll_my_slips() from public,anon,authenticated;
grant execute on function public.dtf_payroll_state(),public.dtf_payroll_rate(uuid,date,bigint),public.dtf_payroll_day(uuid,date,integer,text),public.dtf_payroll_advance(uuid,date,bigint,text,uuid),public.dtf_payroll_settle(uuid,date,date,bigint,text,uuid,bigint,bigint,bigint,integer),public.dtf_payroll_my_slips() to authenticated;
notify pgrst,'reload schema';

-- Read-only, authoritative previews and accounting reports. No automatic change to legacy wages.
create function public.dtf_payroll_preview(p_worker uuid,p_from date,p_to date) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare per nexus_payroll_private.periods;v_lines jsonb;v_advances jsonb;v_gross bigint;v_advance bigint;v_paid bigint;v_minutes integer;issues boolean;v_name text;
begin
 perform nexus_payroll_private.require_admin();
 if p_worker is null or not exists(select 1 from public.dtf_profiles where id=p_worker and role::text not in ('admin','client')) or p_from is null or p_to is null or p_from>p_to or p_to-p_from>366 or p_to>(now() at time zone 'Africa/Algiers')::date then raise exception 'فترة أو عامل غير صالح';end if;
 select * into per from nexus_payroll_private.periods where worker_id=p_worker and from_day=p_from and to_day=p_to;
 if found then
  select coalesce(sum(amount),0) into v_paid from nexus_payroll_private.slips where period_id=per.id;
  return per.snapshot||jsonb_build_object('paid',v_paid,'remaining',(per.snapshot->>'gross')::bigint-(per.snapshot->>'advance')::bigint-v_paid);
 end if;
 if exists(select 1 from nexus_payroll_private.periods where worker_id=p_worker and from_day<=p_to and to_day>=p_from) then raise exception 'الفترة تتداخل مع كشف محفوظ؛ اختر نفس الفترة الأصلية';end if;
  with attendance as (
   select work_date as day,bool_or(clock_out is null or coalesce(auto_closed,false) or clock_out<=clock_in or clock_in is null) review,
   range_agg(tstzrange(clock_in,clock_out,'[)')) filter(where clock_in is not null and clock_out>clock_in and not coalesce(auto_closed,false)) span
   from public.dtf_attendance where user_id=p_worker and work_date between p_from and p_to group by work_date
  ), durations as (
   select day,review,coalesce((select round(sum(extract(epoch from upper(r)-lower(r)))/60)::integer from unnest(span) r),0) minutes,
   (select min(lower(r)) from unnest(span) r) clock_in,(select max(upper(r)) from unnest(span) r) clock_out from attendance
  ), combined as (
   select coalesce(d.day,a.day) as day,coalesce(d.minutes,a.minutes) minutes,case when d.day is not null then false else a.review or a.minutes>1440 end review,
   case when d.day is not null then null else a.clock_in end clock_in,case when d.day is not null then null else a.clock_out end clock_out,
   case when d.day is not null then 'manual' else 'attendance' end source,d.reason
   from durations a full join (select * from nexus_payroll_private.days where worker_id=p_worker and day between p_from and p_to)d on d.day=a.day
  ), valued as (
   select c.*,r.rate,case when c.review or r.rate is null then null else round(c.minutes*r.rate::numeric/60)::bigint end amount
   from combined c left join lateral(select rate from nexus_payroll_private.rates where worker_id=p_worker and effective<=c.day order by effective desc limit 1)r on true
  )
  select coalesce(jsonb_agg(jsonb_build_object('date',day,'minutes',minutes,'review',review,'source',source,'reason',reason,'in',clock_in,'out',clock_out,'rate',rate,'amount',amount) order by day),'[]'::jsonb),coalesce(sum(amount),0),coalesce(sum(minutes),0),coalesce(bool_or(amount is null),false)
  into v_lines,v_gross,v_minutes,issues from valued;

 select coalesce(jsonb_agg(jsonb_build_object('id',id,'workerId',worker_id,'date',day,'amount',amount,'note',note,'at',at) order by day,at),'[]'::jsonb),coalesce(sum(amount),0) into v_advances,v_advance from nexus_payroll_private.advances where worker_id=p_worker and day between p_from and p_to;
 select full_name into v_name from public.dtf_profiles where id=p_worker;
 return jsonb_build_object('workerId',p_worker,'workerName',v_name,'from',p_from,'to',p_to,'lines',v_lines,'advances',v_advances,'gross',v_gross,'advance',v_advance,'minutes',v_minutes,'paid',0,'remaining',v_gross-v_advance,'issues',issues,'locked',false);
end$$;
create function public.dtf_payroll_cost_report(p_from date,p_to date) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin perform nexus_payroll_private.require_admin();
 if p_from is null or p_to is null or p_from>p_to or p_to-p_from>366 or p_to>(now() at time zone 'Africa/Algiers')::date then raise exception 'فترة غير صالحة';end if;
 with closed_lines as (
  select p.worker_id,(l->>'date')::date as day,(l->>'amount')::bigint as amount,false as review
  from nexus_payroll_private.periods p cross join lateral jsonb_array_elements(p.snapshot->'lines') l
  where p.from_day<=p_to and p.to_day>=p_from and (l->>'date')::date between p_from and p_to
 ), att as (
  select user_id as worker_id,work_date as day,bool_or(clock_out is null or coalesce(auto_closed,false) or clock_out<=clock_in or clock_in is null) review,
   range_agg(tstzrange(clock_in,clock_out,'[)')) filter(where clock_in is not null and clock_out>clock_in and not coalesce(auto_closed,false)) span
  from public.dtf_attendance a where work_date between p_from and p_to and exists(select 1 from public.dtf_profiles p where p.id=a.user_id and p.role::text not in ('admin','client')) group by user_id,work_date
 ), dur as (
  select worker_id,day,review,coalesce((select round(sum(extract(epoch from upper(r)-lower(r)))/60)::integer from unnest(span) r),0) minutes from att
 ), combined as (
  select coalesce(d.worker_id,a.worker_id) worker_id,coalesce(d.day,a.day) as day,coalesce(d.minutes,a.minutes) minutes,case when d.day is not null then false else a.review or a.minutes>1440 end review
  from dur a full join (select * from nexus_payroll_private.days where day between p_from and p_to)d on d.worker_id=a.worker_id and d.day=a.day
 ), open_lines as (
  select c.worker_id,c.day,case when c.review or r.rate is null then 0 else round(c.minutes*r.rate::numeric/60)::bigint end amount,(c.review or r.rate is null) review
  from combined c left join lateral(select rate from nexus_payroll_private.rates where worker_id=c.worker_id and effective<=c.day order by effective desc limit 1)r on true
  where not exists(select 1 from nexus_payroll_private.periods p where p.worker_id=c.worker_id and c.day between p.from_day and p.to_day)
 ), daily as (
  select day,sum(amount) amount,count(*) filter(where review) pending,count(*) entries from (select * from closed_lines union all select * from open_lines)x group by day
 )
 select jsonb_build_object('days',coalesce((select jsonb_agg(jsonb_build_object('day',g::date,'amount',coalesce(d.amount,0),'pending',coalesce(d.pending,0),'entries',coalesce(d.entries,0)) order by g) from generate_series(p_from,p_to,interval '1 day')g left join daily d on d.day=g::date),'[]'::jsonb),
 'gross',coalesce((select sum(amount) from daily),0),'pending',coalesce((select sum(pending) from daily),0),'entries',coalesce((select sum(entries) from daily),0),
 'advances',coalesce((select sum(amount) from nexus_payroll_private.advances where day between p_from and p_to),0),
 'payments',coalesce((select sum(amount) from nexus_payroll_private.slips where (at at time zone 'Africa/Algiers')::date between p_from and p_to),0),
 'cash_payments',coalesce((select sum(amount) from nexus_payroll_private.slips where snapshot->>'method'='cash' and (at at time zone 'Africa/Algiers')::date between p_from and p_to),0)) into result;
 return result;
end$$;
revoke all on function public.dtf_payroll_preview(uuid,date,date),public.dtf_payroll_cost_report(date,date) from public,anon,authenticated;
grant execute on function public.dtf_payroll_preview(uuid,date,date),public.dtf_payroll_cost_report(date,date) to authenticated;
notify pgrst,'reload schema';

-- NEXUS PAYROLL PRO: carry forward excess advances, secure employee read model,
-- classify real cash movements, and atomic bulk settlement. No PrintExp changes.
alter table nexus_payroll_private.advances add column method text not null default 'unknown' check(method in ('cash','transfer','other','unknown'));
create function nexus_payroll_private.check_period_order(w uuid,a date,b date) returns void language plpgsql stable security definer set search_path='' as $$
begin
 if exists(select 1 from nexus_payroll_private.periods h where h.worker_id=w and h.from_day>b) then raise exception 'يجب إغلاق الفترات بالترتيب الزمني';end if;
end$$;
create function nexus_payroll_private.preview_worker(p_worker uuid,p_from date,p_to date) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare per nexus_payroll_private.periods;v_lines jsonb;v_advances jsonb;v_gross bigint;v_advance bigint;v_paid bigint;v_minutes integer;issues boolean;v_name text;v_carry bigint;
begin

 if p_worker is null or not exists(select 1 from public.dtf_profiles where id=p_worker and role::text not in ('admin','client')) or p_from is null or p_to is null or p_from>p_to or p_to-p_from>366 or p_to>(now() at time zone 'Africa/Algiers')::date then raise exception 'فترة أو عامل غير صالح';end if;
 select * into per from nexus_payroll_private.periods where worker_id=p_worker and from_day=p_from and to_day=p_to;
 if found then
  select coalesce(sum(amount),0) into v_paid from nexus_payroll_private.slips where period_id=per.id;
  return per.snapshot||jsonb_build_object('paid',v_paid,'remaining',greatest(0,(per.snapshot->>'gross')::bigint-(per.snapshot->>'advance')::bigint-v_paid),'carryOut',greatest(0,(per.snapshot->>'advance')::bigint-(per.snapshot->>'gross')::bigint));
 end if;
 if exists(select 1 from nexus_payroll_private.periods where worker_id=p_worker and from_day<=p_to and to_day>=p_from) then raise exception 'الفترة تتداخل مع كشف محفوظ؛ اختر نفس الفترة الأصلية';end if;
  perform nexus_payroll_private.check_period_order(p_worker,p_from,p_to);
  with attendance as (
   select work_date as day,bool_or(clock_out is null or coalesce(auto_closed,false) or clock_out<=clock_in or clock_in is null) review,
   range_agg(tstzrange(clock_in,clock_out,'[)')) filter(where clock_in is not null and clock_out>clock_in and not coalesce(auto_closed,false)) span
   from public.dtf_attendance where user_id=p_worker and work_date between p_from and p_to group by work_date
  ), durations as (
   select day,review,coalesce((select round(sum(extract(epoch from upper(r)-lower(r)))/60)::integer from unnest(span) r),0) minutes,
   (select min(lower(r)) from unnest(span) r) clock_in,(select max(upper(r)) from unnest(span) r) clock_out from attendance
  ), combined as (
   select coalesce(d.day,a.day) as day,coalesce(d.minutes,a.minutes) minutes,case when d.day is not null then false else a.review or a.minutes>1440 end review,
   case when d.day is not null then null else a.clock_in end clock_in,case when d.day is not null then null else a.clock_out end clock_out,
   case when d.day is not null then 'manual' else 'attendance' end source,d.reason
   from durations a full join (select * from nexus_payroll_private.days where worker_id=p_worker and day between p_from and p_to)d on d.day=a.day
  ), valued as (
   select c.*,r.rate,case when c.review or r.rate is null then null else round(c.minutes*r.rate::numeric/60)::bigint end amount
   from combined c left join lateral(select rate from nexus_payroll_private.rates where worker_id=p_worker and effective<=c.day order by effective desc limit 1)r on true
  )
  select coalesce(jsonb_agg(jsonb_build_object('date',day,'minutes',minutes,'review',review,'source',source,'reason',reason,'in',clock_in,'out',clock_out,'rate',rate,'amount',amount) order by day),'[]'::jsonb),coalesce(sum(amount),0),coalesce(sum(minutes),0),coalesce(bool_or(amount is null),false)
  into v_lines,v_gross,v_minutes,issues from valued;

 select coalesce(jsonb_agg(jsonb_build_object('id',a.id,'workerId',a.worker_id,'date',a.day,'amount',a.amount,'note',a.note,'at',a.at,'method',a.method) order by a.day,a.at),'[]'::jsonb),coalesce(sum(a.amount),0) into v_advances,v_advance
 from nexus_payroll_private.advances a where a.worker_id=p_worker and a.day<=p_to
 and not exists(select 1 from nexus_payroll_private.periods h where h.worker_id=p_worker and (a.day between h.from_day and h.to_day or exists(select 1 from jsonb_array_elements(h.snapshot->'advances') j where j->>'id'=a.id::text)));
 select coalesce((select greatest(0,(h.snapshot->>'advance')::bigint-(h.snapshot->>'gross')::bigint) from nexus_payroll_private.periods h where h.worker_id=p_worker and h.to_day<p_from order by h.to_day desc limit 1),0) into v_carry;
 v_advance:=v_advance+v_carry;
 select full_name into v_name from public.dtf_profiles where id=p_worker;
 return jsonb_build_object('workerId',p_worker,'workerName',v_name,'from',p_from,'to',p_to,'lines',v_lines,'advances',v_advances,'gross',v_gross,'advance',v_advance,'minutes',v_minutes,'paid',0,'remaining',greatest(0,v_gross-v_advance),'carryIn',v_carry,'carryOut',greatest(0,v_advance-v_gross),'issues',issues,'locked',false);
end$$;
create or replace function public.dtf_payroll_preview(p_worker uuid,p_from date,p_to date) returns jsonb language plpgsql stable security definer set search_path='' as $$begin
 perform nexus_payroll_private.require_admin();
 return nexus_payroll_private.preview_worker(p_worker,p_from,p_to);
end$$;
create function public.dtf_payroll_my_preview(p_from date,p_to date) returns jsonb language plpgsql stable security definer set search_path='' as $$begin
 if auth.uid() is null or coalesce(public.dtf_my_role()::text,'client') in ('admin','client') then raise exception 'غير مسموح';end if;
 return nexus_payroll_private.preview_worker(auth.uid(),p_from,p_to);
end$$;
create or replace function public.dtf_payroll_settle(p_worker uuid,p_from date,p_to date,p_amount bigint,p_method text,p_request uuid,p_expected_gross bigint,p_expected_advance bigint,p_expected_paid bigint,p_expected_minutes integer) returns jsonb language plpgsql security definer set search_path='' as $$
declare per nexus_payroll_private.periods;old nexus_payroll_private.slips;v_lines jsonb;v_advances jsonb;v_gross bigint;v_advance bigint;v_paid bigint;v_minutes integer;issues boolean;v_due bigint;v_id uuid;v_name text;v_snapshot jsonb;v_slip jsonb;
begin perform nexus_payroll_private.lock_worker(p_worker);
 if p_request is null or p_from is null or p_to is null or p_from>p_to or p_to-p_from>366 or p_to>(now() at time zone 'Africa/Algiers')::date or p_amount is null or p_amount<0 or p_method is null or p_method not in ('cash','transfer','other') then raise exception 'عملية غير صالحة';end if;
 select * into old from nexus_payroll_private.slips where id=p_request;
 if found then if old.worker_id<>p_worker or old.amount<>p_amount or old.snapshot->>'from'<>p_from::text or old.snapshot->>'to'<>p_to::text or old.snapshot->>'method'<>p_method then raise exception 'رقم العملية مستخدم';end if;return old.snapshot;end if;
 select * into per from nexus_payroll_private.periods where worker_id=p_worker and from_day=p_from and to_day=p_to;
 if found then
  v_id:=per.id;v_snapshot:=per.snapshot;v_gross:=(v_snapshot->>'gross')::bigint;v_advance:=(v_snapshot->>'advance')::bigint;v_minutes:=(v_snapshot->>'minutes')::integer;
 else
  v_snapshot:=nexus_payroll_private.preview_worker(p_worker,p_from,p_to);
  if (v_snapshot->>'issues')::boolean or (jsonb_array_length(v_snapshot->'lines')=0 and (v_snapshot->>'advance')::bigint=0) then raise exception 'راجع الساعات والأجر أولاً';end if;
  v_gross:=(v_snapshot->>'gross')::bigint;v_advance:=(v_snapshot->>'advance')::bigint;v_minutes:=(v_snapshot->>'minutes')::integer;
  v_id:=gen_random_uuid();v_snapshot:=v_snapshot||jsonb_build_object('id',v_id,'locked',true);
 end if;
 select coalesce(sum(amount),0) into v_paid from nexus_payroll_private.slips where period_id=v_id;
 if v_gross is distinct from p_expected_gross or v_advance is distinct from p_expected_advance or v_paid is distinct from p_expected_paid or v_minutes is distinct from p_expected_minutes then raise exception 'تغير الحساب — حدّث الكشف قبل التسديد';end if;
 v_due:=greatest(0,v_gross-v_advance-v_paid);
 if p_amount>v_due or (p_amount=0 and (v_due<>0 or exists(select 1 from nexus_payroll_private.slips where period_id=v_id))) then raise exception 'المبلغ يتجاوز المتبقي أو سبق التسديد';end if;
 if per.id is null then insert into nexus_payroll_private.periods(id,worker_id,from_day,to_day,snapshot,actor) values(v_id,p_worker,p_from,p_to,v_snapshot,auth.uid());end if;
 v_slip:=v_snapshot||jsonb_build_object('id',p_request,'periodId',v_id,'previous',v_paid,'amount',p_amount,'remaining',v_due-p_amount,'carryOut',greatest(0,v_advance-v_gross),'method',p_method,'at',now());
 insert into nexus_payroll_private.slips(id,period_id,worker_id,amount,snapshot,actor) values(p_request,v_id,p_worker,p_amount,v_slip,auth.uid());
 insert into nexus_payroll_private.audit(worker_id,actor,kind,payload) values(p_worker,auth.uid(),'settle',jsonb_build_object('id',p_request,'amount',p_amount,'period',v_id));
 return v_slip;
end$$;
create function public.dtf_payroll_advance_v2(p_worker uuid,p_day date,p_amount bigint,p_note text,p_request uuid,p_method text) returns void language plpgsql security definer set search_path='' as $$
declare a nexus_payroll_private.advances;
begin perform nexus_payroll_private.lock_worker(p_worker);
 select * into a from nexus_payroll_private.advances where id=p_request;
 if found then if a.worker_id<>p_worker or a.day is distinct from p_day or a.amount is distinct from p_amount or a.note is distinct from coalesce(p_note,'') or a.method is distinct from p_method then raise exception 'رقم العملية مستخدم';end if;return;end if;
 perform nexus_payroll_private.check_day(p_worker,p_day);
 if p_method is null or p_method not in ('cash','transfer','other','unknown') or p_request is null or p_amount is null or p_amount not between 1 and 10000000000 or length(coalesce(p_note,''))>200 then raise exception 'تسبيق غير صالح';end if;
 insert into nexus_payroll_private.advances(id,worker_id,day,amount,note,actor,method) values(p_request,p_worker,p_day,p_amount,coalesce(p_note,''),auth.uid(),p_method);
 insert into nexus_payroll_private.audit(worker_id,actor,kind,payload) values(p_worker,auth.uid(),'advance',jsonb_build_object('id',p_request,'day',p_day,'amount',p_amount));
end$$;
create or replace function public.dtf_payroll_advance(p_worker uuid,p_day date,p_amount bigint,p_note text,p_request uuid) returns void language plpgsql security definer set search_path='' as $$begin
 perform public.dtf_payroll_advance_v2(p_worker,p_day,p_amount,p_note,p_request,'unknown');
end$$;
create or replace function public.dtf_payroll_state() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin perform nexus_payroll_private.require_admin();
 return jsonb_build_object('version',1,
 'rates',coalesce((select jsonb_object_agg(w,v) from (select worker_id w,jsonb_agg(jsonb_build_object('from',effective,'rate',rate) order by effective)v from nexus_payroll_private.rates group by worker_id)x),'{}'::jsonb),
 'days',coalesce((select jsonb_object_agg(w,v) from (select worker_id w,jsonb_object_agg(day,jsonb_build_object('date',day,'minutes',minutes,'review',false,'source','manual','reason',reason))v from nexus_payroll_private.days group by worker_id)x),'{}'::jsonb),
 'advances',coalesce((select jsonb_agg(jsonb_build_object('id',id,'workerId',worker_id,'date',day,'amount',amount,'note',note,'at',at,'method',method) order by at desc) from nexus_payroll_private.advances),'[]'::jsonb),
 'periods',coalesce((select jsonb_agg(snapshot order by at desc) from nexus_payroll_private.periods),'[]'::jsonb),
 'slips',coalesce((select jsonb_agg(snapshot order by at desc) from nexus_payroll_private.slips),'[]'::jsonb));
end$$;
create or replace function public.dtf_payroll_cost_report(p_from date,p_to date) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare result jsonb;
begin perform nexus_payroll_private.require_admin();
 if p_from is null or p_to is null or p_from>p_to or p_to-p_from>366 or p_to>(now() at time zone 'Africa/Algiers')::date then raise exception 'فترة غير صالحة';end if;
 with closed_lines as (
  select p.worker_id,(l->>'date')::date as day,(l->>'amount')::bigint as amount,false as review
  from nexus_payroll_private.periods p cross join lateral jsonb_array_elements(p.snapshot->'lines') l
  where p.from_day<=p_to and p.to_day>=p_from and (l->>'date')::date between p_from and p_to
 ), att as (
  select user_id as worker_id,work_date as day,bool_or(clock_out is null or coalesce(auto_closed,false) or clock_out<=clock_in or clock_in is null) review,
   range_agg(tstzrange(clock_in,clock_out,'[)')) filter(where clock_in is not null and clock_out>clock_in and not coalesce(auto_closed,false)) span
  from public.dtf_attendance a where work_date between p_from and p_to and exists(select 1 from public.dtf_profiles p where p.id=a.user_id and p.role::text not in ('admin','client')) group by user_id,work_date
 ), dur as (
  select worker_id,day,review,coalesce((select round(sum(extract(epoch from upper(r)-lower(r)))/60)::integer from unnest(span) r),0) minutes from att
 ), combined as (
  select coalesce(d.worker_id,a.worker_id) worker_id,coalesce(d.day,a.day) as day,coalesce(d.minutes,a.minutes) minutes,case when d.day is not null then false else a.review or a.minutes>1440 end review
  from dur a full join (select * from nexus_payroll_private.days where day between p_from and p_to)d on d.worker_id=a.worker_id and d.day=a.day
 ), open_lines as (
  select c.worker_id,c.day,case when c.review or r.rate is null then 0 else round(c.minutes*r.rate::numeric/60)::bigint end amount,(c.review or r.rate is null) review
  from combined c left join lateral(select rate from nexus_payroll_private.rates where worker_id=c.worker_id and effective<=c.day order by effective desc limit 1)r on true
  where not exists(select 1 from nexus_payroll_private.periods p where p.worker_id=c.worker_id and c.day between p.from_day and p.to_day)
 ), daily as (
  select day,sum(amount) amount,count(*) filter(where review) pending,count(*) entries from (select * from closed_lines union all select * from open_lines)x group by day
 )
 select jsonb_build_object('days',coalesce((select jsonb_agg(jsonb_build_object('day',g::date,'amount',coalesce(d.amount,0),'pending',coalesce(d.pending,0),'entries',coalesce(d.entries,0)) order by g) from generate_series(p_from,p_to,interval '1 day')g left join daily d on d.day=g::date),'[]'::jsonb),
 'gross',coalesce((select sum(amount) from daily),0),'pending',coalesce((select sum(pending) from daily),0),'entries',coalesce((select sum(entries) from daily),0),
 'advances',coalesce((select sum(amount) from nexus_payroll_private.advances where day between p_from and p_to),0),
 'payments',coalesce((select sum(amount) from nexus_payroll_private.slips where (at at time zone 'Africa/Algiers')::date between p_from and p_to),0),
 'cash_payments',coalesce((select sum(amount) from nexus_payroll_private.slips where snapshot->>'method'='cash' and (at at time zone 'Africa/Algiers')::date between p_from and p_to),0),
 'cash_advances',coalesce((select sum(amount) from nexus_payroll_private.advances where method='cash' and day between p_from and p_to),0),
 'unknown_advances',coalesce((select sum(amount) from nexus_payroll_private.advances where method='unknown' and day between p_from and p_to),0),
 'workers_without_rate',coalesce((select count(*) from public.dtf_profiles p where p.active and p.role::text not in ('admin','client') and not exists(select 1 from nexus_payroll_private.rates r where r.worker_id=p.id and r.effective<=p_to)),0)) into result;
 return result;
end$$;
create function public.dtf_payroll_settle_batch(p_items jsonb) returns jsonb language plpgsql security definer set search_path='' as $$
declare item jsonb;result jsonb:='[]'::jsonb;worker uuid;
begin
 perform nexus_payroll_private.require_admin();
 if p_items is null or jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items) not between 1 and 50 then raise exception 'اختر من عامل إلى 50 عاملاً';end if;
 if (select count(*) from jsonb_array_elements(p_items) x)<>(select count(distinct x->>'worker') from jsonb_array_elements(p_items) x) then raise exception 'عامل مكرر';end if;
 for worker in select (x->>'worker')::uuid from jsonb_array_elements(p_items) x order by 1 loop perform nexus_payroll_private.lock_worker(worker);end loop;
 for item in select x from jsonb_array_elements(p_items) x order by x->>'worker' loop
  result:=result||jsonb_build_array(public.dtf_payroll_settle((item->>'worker')::uuid,(item->>'from')::date,(item->>'to')::date,(item->>'amount')::bigint,item->>'method',(item->>'request')::uuid,(item->>'gross')::bigint,(item->>'advance')::bigint,(item->>'paid')::bigint,(item->>'minutes')::integer));
 end loop;
 return result;
end$$;
-- Notifications are created only after a new ledger entry, never on idempotent replay.
create function nexus_payroll_private.notify_worker() returns trigger language plpgsql security definer set search_path='' as $$
begin
 if to_regclass('public.dtf_notifications') is not null then
  insert into public.dtf_notifications(user_id,title,body) values(new.worker_id,
   case when tg_table_name='advances' then 'تسجيل تسبيق' else 'كشف أجر جديد' end,
   'تم تحديث حساب أجرك. راجع قسم الأجور للاطلاع على التفاصيل.');
 end if;
 begin
  perform nexus_push_private.personal_event(new.worker_id,'pro','payroll');
 exception when others then raise warning 'Payroll push unavailable';end;
 return new;
end$$;
create trigger nexus_payroll_advance_notice after insert on nexus_payroll_private.advances for each row execute function nexus_payroll_private.notify_worker();
create trigger nexus_payroll_slip_notice after insert on nexus_payroll_private.slips for each row execute function nexus_payroll_private.notify_worker();
revoke all on function nexus_payroll_private.check_period_order(uuid,date,date),nexus_payroll_private.preview_worker(uuid,date,date),nexus_payroll_private.notify_worker() from public,anon,authenticated;
revoke all on function public.dtf_payroll_my_preview(date,date),public.dtf_payroll_advance_v2(uuid,date,bigint,text,uuid,text),public.dtf_payroll_settle_batch(jsonb) from public,anon,authenticated;
grant execute on function public.dtf_payroll_my_preview(date,date),public.dtf_payroll_advance_v2(uuid,date,bigint,text,uuid,text),public.dtf_payroll_settle_batch(jsonb) to authenticated;
notify pgrst,'reload schema';
