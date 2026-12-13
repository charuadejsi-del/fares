-- 045: CMD correlation for the independent NEXUS DTF production pipeline.
-- Reuse existing order transitions and quality ledger; never deduct stock here.
create schema mydtf_cmd_private;
revoke all on schema mydtf_cmd_private from public,anon,authenticated;
create table mydtf_cmd_private.live_links(
 run_key text primary key, order_id uuid not null references public.dtf_orders(id) on delete cascade,
 machine_id uuid not null references public.dtf_machines(id), printer_key text not null,
 job_name text not null, collector text not null, first_seen timestamptz not null,
 actor uuid not null references public.dtf_profiles(id), run_id uuid unique references public.dtf_print_runs(id) on delete set null
);
create index mydtf_cmd_links_order_idx on mydtf_cmd_private.live_links(order_id);
alter table mydtf_cmd_private.live_links enable row level security;
revoke all on mydtf_cmd_private.live_links from public,anon,authenticated;
alter table public.dtf_orders
 add column nexus_cmd_target_m numeric,
 add column nexus_cmd_accepted_m numeric,
 add column nexus_cmd_live_m numeric,
 add column nexus_cmd_state text check(nexus_cmd_state in ('printing','paused','waiting','review','complete')),
 add column nexus_cmd_read_at timestamptz;

create function mydtf_cmd_private.code(p_name text) returns bigint language sql immutable set search_path='' as $$
 select case when count(*)=1 then max(x[1]::bigint) end
 from regexp_matches(upper(regexp_replace(coalesce(p_name,''), '^.*[/\\]', '')),
 '(?<![[:alnum:]])CMD[ ]?([0-9]{1,15})(?![[:alnum:]])','g') as x
$$;

create function mydtf_cmd_private.refresh(p_order uuid,p_finish boolean default false) returns void
language plpgsql security definer set search_path='' as $$
declare o public.dtf_orders; pr jsonb; l record; t numeric; a numeric; v numeric; s text; pending boolean; observed timestamptz; role_name text:=public.dtf_my_role()::text;
begin
 if auth.uid() is null or coalesce(role_name,'') not in ('admin','manager','printer') then return;end if;
 select * into o from public.dtf_orders where id=p_order for update;
 if not found or o.status<>'printing' or o.machine_id is null or
 (role_name='printer' and (o.printer_id is distinct from auth.uid() or not public.dtf_industrial_machine_access(o.machine_id))) then return;end if;
 if not exists(select 1 from mydtf_cmd_private.live_links where order_id=o.id) then return;end if;
 pr:=mydtf_quality_private.progress(o.id);
 t:=(pr->>'target_m')::numeric;a:=(pr->>'accepted_m')::numeric;
 select x.activity,x.printed_m,x.read_at into l
 from public.dtf_machine_live x join mydtf_cmd_private.live_links b on b.run_key=x.live_run_key and b.machine_id=x.machine_id and b.printer_key=x.printer_key and b.collector=x.collector
 where b.order_id=o.id and b.run_id is null and x.source='printexp' and x.connection='connected' and x.live_quality='consistent'
 and x.activity in ('printing','paused') and x.read_at between now()-interval '30 seconds' and now()+interval '5 seconds'
 and mydtf_cmd_private.code(x.job_name)=o.code and x.job_name=b.job_name
 order by x.read_at desc limit 1;
 pending:=exists(select 1 from mydtf_cmd_private.live_links b where b.order_id=o.id and b.run_id is null)
 or coalesce((pr->>'pending')::int,0)>0;
 if found then null;end if;
 if l.activity is not null then
   s:=l.activity;observed:=l.read_at;
   if l.printed_m>=0 and l.printed_m::text not in ('NaN','Infinity','-Infinity') then v:=least(l.printed_m,greatest(t-a,0));end if;
 else
   s:=case when pending then 'review' else 'waiting' end;
   observed:=o.nexus_cmd_read_at;v:=null;
 end if;
 if not pending and coalesce((pr->>'ready')::boolean,false) and p_finish and l.activity is null then
   -- Do not mark another, independent active job's machine idle.
   if not exists(select 1 from public.dtf_machine_live x where x.machine_id=o.machine_id and x.connection='connected' and x.activity in ('printing','paused') and x.read_at>=now()-interval '30 seconds')
      or exists(select 1 from public.dtf_orders z where z.machine_id=o.machine_id and z.status='printing' and z.id<>o.id) then
     begin
       perform public.dtf_finish_printing(o.id);
       s:='complete';v:=null;observed:=now();
     exception when raise_exception or insufficient_privilege then
       s:='review';
     end;
   end if;
 end if;
 update public.dtf_orders set nexus_cmd_target_m=t,nexus_cmd_accepted_m=a,nexus_cmd_live_m=v,nexus_cmd_state=s,nexus_cmd_read_at=observed
 where id=o.id and (nexus_cmd_target_m,nexus_cmd_accepted_m,nexus_cmd_live_m,nexus_cmd_state) is distinct from (t,a,v,s)
    or id=o.id and observed is not null and (nexus_cmd_read_at is null or observed>=nexus_cmd_read_at+interval '15 seconds');
end$$;

create function mydtf_cmd_private.on_live() returns trigger language plpgsql security definer set search_path='' as $$
declare n bigint;o public.dtf_orders;b mydtf_cmd_private.live_links;old_oid uuid;role_name text:=public.dtf_my_role()::text;
begin
 if auth.uid() is null or coalesce(role_name,'') not in ('admin','manager','printer') then return new;end if;
 if tg_op='UPDATE' and old.live_run_key is not null and (new.live_run_key is distinct from old.live_run_key or new.activity not in ('printing','paused') or new.connection<>'connected' or new.live_quality<>'consistent' or new.job_name is distinct from old.job_name) then
   select order_id into old_oid from mydtf_cmd_private.live_links where run_key=old.live_run_key and machine_id=old.machine_id;
   if old_oid is not null then perform mydtf_cmd_private.refresh(old_oid,true);end if;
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
 -- A second live key cannot start a second copy while a previous pass is still active.
 if exists(select 1 from mydtf_cmd_private.live_links b2 join public.dtf_machine_live x on x.live_run_key=b2.run_key
 where b2.order_id=o.id and b2.run_id is null and b2.run_key<>new.live_run_key and x.activity in ('printing','paused') and x.connection='connected' and x.read_at>=now()-interval '30 seconds') then return new;end if;
 begin
   perform public.dtf_require_shift();
   if o.status='ready_to_print' then perform public.dtf_start_printing(o.id,new.machine_id);end if;
   insert into mydtf_cmd_private.live_links(run_key,order_id,machine_id,printer_key,job_name,collector,first_seen,actor)
   values(new.live_run_key,o.id,new.machine_id,new.printer_key,new.job_name,new.collector,new.read_at,auth.uid()) on conflict(run_key) do nothing;
   perform mydtf_cmd_private.refresh(o.id,false);
 exception when raise_exception or insufficient_privilege then
   -- A business guard must not stop the machine telemetry collector.
   return new;
 end;
 return new;
end$$;

create function mydtf_cmd_private.on_run() returns trigger language plpgsql security definer set search_path='' as $$
declare r public.dtf_print_runs;b mydtf_cmd_private.live_links;o public.dtf_orders;other uuid;role_name text:=public.dtf_my_role()::text;
begin
 if auth.uid() is null or coalesce(role_name,'') not in ('admin','manager','printer') then return new;end if;
 -- Read final transaction state, including stock integrity reconciliation.
 select * into r from public.dtf_print_runs where id=new.id;
 select * into b from mydtf_cmd_private.live_links where run_key=r.run_key;
 if not found then return new;end if;
 if r.machine_id is distinct from b.machine_id or r.printer_key<>b.printer_key or r.collector is distinct from b.collector
 or r.source<>'printexp' or r.job_name is distinct from b.job_name or r.started_at is null or r.ended_at is null
 or r.ended_at<r.started_at or r.ended_at<b.first_seen-interval '5 seconds' or r.started_at>b.first_seen+interval '5 seconds' then return new;end if;
 select * into o from public.dtf_orders where id=b.order_id for update;
 if not found or o.status<>'printing' or o.machine_id is distinct from b.machine_id or r.started_at<o.created_at
 or mydtf_cmd_private.code(r.job_name) is distinct from o.code or (r.order_id is not null and r.order_id<>o.id)
 or (role_name='printer' and (o.printer_id is distinct from auth.uid() or not public.dtf_industrial_machine_access(o.machine_id))) then return new;end if;
 select order_id into other from mydtf_quality_private.links where run_id=r.id;
 if other is not null and other<>o.id then return new;end if;
 insert into mydtf_quality_private.links(run_id,order_id,actor) values(r.id,o.id,b.actor) on conflict(run_id) do nothing;
 update mydtf_cmd_private.live_links set run_id=r.id where run_key=b.run_key and run_id is null;
 -- The live reading can arrive seconds after the machine actually started.
 update public.dtf_orders set print_started_at=r.started_at where id=o.id and print_started_at>r.started_at;
 perform mydtf_cmd_private.refresh(o.id,true);
 return new;
end$$;

create function mydtf_cmd_private.on_assess() returns trigger language plpgsql security definer set search_path='' as $$
declare oid uuid;
begin
 select order_id into oid from mydtf_quality_private.links where run_id=new.run_id;
 if oid is not null then perform mydtf_cmd_private.refresh(oid,true);end if;
 return new;
end$$;

create trigger mydtf_cmd_live after insert or update on public.dtf_machine_live for each row execute function mydtf_cmd_private.on_live();
create constraint trigger mydtf_cmd_run after insert or update on public.dtf_print_runs deferrable initially deferred for each row execute function mydtf_cmd_private.on_run();
create constraint trigger mydtf_cmd_assess after insert on mydtf_quality_private.assessments deferrable initially deferred for each row execute function mydtf_cmd_private.on_assess();
revoke all on all functions in schema mydtf_cmd_private from public,anon,authenticated;
-- Parser regression checks (the migration fails atomically if these regress).
do $$begin
 if mydtf_cmd_private.code('FaresKahoul_CMD1.prn') is distinct from 1
 or mydtf_cmd_private.code('Fares cmd12.prn') is distinct from 12
 or mydtf_cmd_private.code('CMD1_partie2.prn') is distinct from 1
 or mydtf_cmd_private.code('Xcmd1.prn') is not null
 or mydtf_cmd_private.code('CMD1_CMD12.prn') is not null
 or mydtf_cmd_private.code('C:\CMD1\test.prn') is not null
 or mydtf_cmd_private.code('CMD1234567890123456.prn') is not null
 or mydtf_cmd_private.code('TEST.prn') is not null
 then raise exception 'CMD parser regression';end if;
end$$;
notify pgrst,'reload schema';
