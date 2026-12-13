-- MY DTF integration: automatic exact filename matching, cash payroll and pickup settlement, reporting.
create function mydtf_quality_private.auto_link() returns trigger language plpgsql security definer set search_path='' as $$
declare n text;o public.dtf_orders;r text:=public.dtf_my_role()::text;
begin
 if auth.uid() is null or coalesce(r,'') not in ('admin','manager','printer') or new.machine_id is null or new.started_at is null or new.ended_at is null or new.ended_at<new.started_at or new.outcome not in ('completed','cancelled','failed') or not coalesce(new.reported_m>0 and new.reported_m::text not in ('NaN','Infinity','-Infinity'),false) or new.integrity_superseded_by is not null or new.integrity_dismissed_at is not null then return new;end if;
 n:=substring(upper(regexp_replace(coalesce(new.job_name,''),'^.*[/\\]','')) from '^(?:MD|M)([0-9]{1,15})(?:[^[:alnum:]]|$)');
 if n is null then return new;end if;
 select * into o from public.dtf_orders where code=n::bigint and status='printing' and machine_id=new.machine_id and print_started_at<=new.started_at for update;
 if not found or (new.order_id is not null and new.order_id<>o.id) or (r='printer' and (o.printer_id is distinct from auth.uid() or not public.dtf_industrial_machine_access(o.machine_id))) then return new;end if;
 insert into mydtf_quality_private.links(run_id,order_id,actor) values(new.id,o.id,auth.uid()) on conflict(run_id) do nothing;
 return new;
end$$;
revoke all on function mydtf_quality_private.auto_link() from public,anon,authenticated;
create trigger mydtf_quality_auto_link after insert on public.dtf_print_runs for each row execute function mydtf_quality_private.auto_link();
-- Cash payroll triggers run in the same transaction as the existing idempotent payroll RPC.
create function mydtf_finance_private.payroll_cash() returns trigger language plpgsql security definer set search_path='' as $$
declare method text;label text;
begin
 if tg_table_name='advances' then method:=new.method;label:='تسبيق عامل';else method:=new.snapshot->>'method';label:='تسديد أجر';end if;
 if method='cash' and new.amount>0 then
 perform mydtf_finance_private.guard(true);
 perform mydtf_finance_private.cash_add(md5('mydtf-payroll:'||tg_table_name||':'||new.id::text)::uuid,'expense',new.amount::numeric/100,left(label||' · '||coalesce((select full_name from public.dtf_profiles where id=new.worker_id),'—'),450));
 end if;
 return new;
end$$;
revoke all on function mydtf_finance_private.payroll_cash() from public,anon,authenticated;
create trigger mydtf_payroll_advance_cash after insert on nexus_payroll_private.advances for each row execute function mydtf_finance_private.payroll_cash();
create trigger mydtf_payroll_slip_cash after insert on nexus_payroll_private.slips for each row execute function mydtf_finance_private.payroll_cash();
create table mydtf_finance_private.client_payments(id uuid primary key,order_id uuid not null references public.dtf_orders(id),amount numeric(14,2) not null check(amount>0),method text not null check(method in ('cash','transfer','other')),actor uuid not null,at timestamptz not null default now());
create index mydtf_client_payment_order on mydtf_finance_private.client_payments(order_id);
alter table mydtf_finance_private.client_payments enable row level security;
revoke all on mydtf_finance_private.client_payments from public,anon,authenticated;
create function public.dtf_nexus_pickup_payment(p_request uuid,p_order uuid,p_amount numeric,p_method text,p_deliver boolean default false) returns jsonb language plpgsql security definer set search_path='' as $$
declare o public.dtf_orders;e mydtf_finance_private.client_payments;due numeric;
begin
 perform mydtf_finance_private.guard(true);
 if p_request is null or p_method not in ('cash','transfer','other') or not mydtf_finance_private.valid_money(p_amount,true) or (p_amount=0 and not coalesce(p_deliver,false)) then raise exception 'مبلغ غير صحيح';end if;
 select * into o from public.dtf_orders where id=p_order for update;
 if not found or o.delivery_mode<>'pickup' or o.status not in ('ready_pickup','printed','delivered') then raise exception 'الطلبية ليست متاحة للتسديد';end if;
 select * into e from mydtf_finance_private.client_payments where id=p_request;
 if found then
 if e.order_id=p_order and e.amount=p_amount and e.method=p_method and e.actor=auth.uid() then return jsonb_build_object('paid',o.amount_paid,'remaining',greatest(o.print_amount+o.delivery_fee-o.amount_paid,0),'status',o.status);end if;
 raise exception 'معرف العملية مستعمل';
 end if;
 due:=greatest(o.print_amount+o.delivery_fee-o.amount_paid,0);
 if p_amount>due then raise exception 'المبلغ يتجاوز الدين المتبقي';end if;
 if p_amount>0 then
 if p_method='cash' then perform mydtf_finance_private.cash_add(md5('mydtf-client:'||p_request::text)::uuid,'income',p_amount,'تسديد طلبية MD'||o.code);end if;
 insert into mydtf_finance_private.client_payments(id,order_id,amount,method,actor) values(p_request,p_order,p_amount,p_method,auth.uid());
 end if;
 update public.dtf_orders set amount_paid=amount_paid+p_amount,status=case when coalesce(p_deliver,false) then 'delivered'::public.dtf_order_status else status end where id=o.id returning * into o;
 return jsonb_build_object('paid',o.amount_paid,'remaining',greatest(o.print_amount+o.delivery_fee-o.amount_paid,0),'status',o.status);
end$$;
create function public.dtf_nexus_counter_create(p_client uuid,p_length_cm numeric,p_note text) returns uuid language plpgsql security definer set search_path='' as $$
declare p record;idv uuid;
begin
 perform mydtf_finance_private.guard(true);
 if not exists(select 1 from public.dtf_profiles where id=p_client and active and role='client') or not coalesce(p_length_cm>0 and p_length_cm<=100000 and p_length_cm=round(p_length_cm,2),false) or length(trim(coalesce(p_note,'')))>450 then raise exception 'تحقق من الزبون والطول';end if;
 select * into p from public.dtf_price(p_length_cm,p_client);
 insert into public.dtf_orders(client_id,estimated_length_cm,price_per_meter,billed_meters,print_amount,delivery_mode,delivery_fee,client_note) values(p_client,p_length_cm,p.price_per_meter,p.billed_meters,p.print_amount,'pickup',0,trim(coalesce(p_note,''))) returning id into idv;
 return idv;
end$$;
create function public.dtf_nexus_client_debts() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform mydtf_finance_private.guard(false);
 return coalesce((select jsonb_agg(to_jsonb(x) order by x.debt desc,x.code) from (select o.id,o.code,p.full_name client,o.print_amount+o.delivery_fee total,o.amount_paid paid,greatest(o.print_amount+o.delivery_fee-o.amount_paid,0) debt,o.status from public.dtf_orders o join public.dtf_profiles p on p.id=o.client_id where o.delivery_mode='pickup' and o.status in ('ready_pickup','printed','delivered') and o.print_amount+o.delivery_fee>o.amount_paid order by debt desc limit 500)x),'[]');
end$$;
create function public.eco_nexus_report(p_from date,p_to date) returns jsonb language plpgsql stable security definer set search_path='' as $$
declare sales jsonb;costs jsonb;machines jsonb;
begin
 perform mydtf_finance_private.guard(false);
 if p_from is null or p_to is null or p_from>p_to or p_to-p_from>366 then raise exception 'الفترة غير صحيحة';end if;
 select jsonb_build_object('orders',count(*),'area_m2',coalesce(sum(area_m2),0),'sales',coalesce(sum(area_m2*price_m2+extra_amount),0),'paid',coalesce(sum(paid),0),'debt',coalesce(sum(greatest(area_m2*price_m2+extra_amount-paid,0)),0)) into sales from public.eco_orders where status<>'cancelled' and created_at>=(p_from::timestamp at time zone 'Africa/Algiers') and created_at<((p_to+1)::timestamp at time zone 'Africa/Algiers');
 select jsonb_build_object('material_cost',coalesce((select sum(cost) from public.eco_moves where kind in ('print','waste') and created_at>=(p_from::timestamp at time zone 'Africa/Algiers') and created_at<((p_to+1)::timestamp at time zone 'Africa/Algiers')),0),'expenses',coalesce((select sum(amount) from public.eco_expenses where expense_date between p_from and p_to),0)) into costs;
 select coalesce(jsonb_agg(to_jsonb(x) order by x.name),'[]') into machines from (select m.name,coalesce(sum(f.meters) filter(where f.kind='print'),0) printed_m,coalesce(sum(f.meters) filter(where f.kind='waste'),0) waste_m,coalesce(sum(f.cost) filter(where f.kind in ('print','waste')),0) material_cost from public.eco_machines m left join public.eco_moves f on f.machine_id=m.id and f.created_at>=(p_from::timestamp at time zone 'Africa/Algiers') and f.created_at<((p_to+1)::timestamp at time zone 'Africa/Algiers') group by m.id,m.name)x;
 return jsonb_build_object('sales',sales,'costs',costs,'machines',machines);
end$$;
create function public.dtf_nexus_server_status() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null or public.dtf_my_role()::text is distinct from 'admin' then raise exception 'غير مسموح' using errcode='42501';end if;
 return jsonb_build_object('at',now(),'connections',(select count(*) from pg_catalog.pg_stat_activity where datname=current_database()),'active',(select count(*) from pg_catalog.pg_stat_activity where datname=current_database() and state='active'),'max_connections',current_setting('max_connections')::int,'database_bytes',pg_catalog.pg_database_size(current_database()),'dtf_orders',(select count(*) from public.dtf_orders),'eco_orders',(select count(*) from public.eco_orders),'pending_review',(select count(*) from public.dtf_print_runs where needs_review and integrity_dismissed_at is null and integrity_superseded_by is null),'stale_machines',(select count(*) from public.dtf_machines m where active and printexp_id is not null and not exists(select 1 from public.dtf_machine_live l where l.machine_id=m.id and l.read_at>now()-interval '45 seconds')));
end$$;
revoke all on function public.dtf_nexus_pickup_payment(uuid,uuid,numeric,text,boolean),public.dtf_nexus_counter_create(uuid,numeric,text),public.dtf_nexus_client_debts(),public.eco_nexus_report(date,date),public.dtf_nexus_server_status() from public,anon,authenticated;
grant execute on function public.dtf_nexus_pickup_payment(uuid,uuid,numeric,text,boolean),public.dtf_nexus_counter_create(uuid,numeric,text),public.dtf_nexus_client_debts(),public.eco_nexus_report(date,date),public.dtf_nexus_server_status() to authenticated;
notify pgrst,'reload schema';