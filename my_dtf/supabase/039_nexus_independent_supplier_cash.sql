-- MY DTF independent: supplier ledger and reception cash ledger.
create schema mydtf_finance_private;
revoke all on schema mydtf_finance_private from public,anon,authenticated;
create table mydtf_finance_private.suppliers(id uuid primary key default gen_random_uuid(),name text not null check(length(trim(name)) between 2 and 160),phone text,note text,active boolean not null default true,actor uuid not null,at timestamptz not null default now());
create unique index mydtf_supplier_name on mydtf_finance_private.suppliers(lower(trim(name)));
create table mydtf_finance_private.sessions(id uuid primary key default gen_random_uuid(),opening numeric(14,2) not null check(opening>=0),opened_by uuid not null,opened_at timestamptz not null default now(),closed_by uuid,closed_at timestamptz,counted numeric(14,2),expected numeric(14,2),close_note text);
create unique index mydtf_single_open_cash on mydtf_finance_private.sessions((true)) where closed_at is null;
create table mydtf_finance_private.cash(id uuid primary key,session_id uuid not null references mydtf_finance_private.sessions(id),kind text not null check(kind in ('income','expense','supplier')),amount numeric(14,2) not null check(amount>0),note text not null check(length(trim(note)) between 3 and 450),actor uuid not null,at timestamptz not null default now());
create table mydtf_finance_private.purchases(id uuid primary key,supplier_id uuid not null references mydtf_finance_private.suppliers(id),kind text not null check(kind in ('film','ink','powder','other')),qty numeric(14,3) not null check(qty>0),length_m numeric(14,3),total numeric(14,2) not null check(total>0),paid numeric(14,2) not null check(paid between 0 and total),method text not null check(method in ('cash','transfer','other')),note text not null,actor uuid not null,at timestamptz not null default now());
create table mydtf_finance_private.payments(id uuid primary key,supplier_id uuid not null references mydtf_finance_private.suppliers(id),amount numeric(14,2) not null check(amount>0),method text not null check(method in ('cash','transfer','other')),note text not null,actor uuid not null,at timestamptz not null default now());
create index mydtf_supplier_purchases_idx on mydtf_finance_private.purchases(supplier_id);
create index mydtf_supplier_payments_idx on mydtf_finance_private.payments(supplier_id);
create index mydtf_cash_session_idx on mydtf_finance_private.cash(session_id);
alter table mydtf_finance_private.suppliers enable row level security;
alter table mydtf_finance_private.sessions enable row level security;
alter table mydtf_finance_private.cash enable row level security;
alter table mydtf_finance_private.purchases enable row level security;
alter table mydtf_finance_private.payments enable row level security;
revoke all on all tables in schema mydtf_finance_private from public,anon,authenticated;
create function mydtf_finance_private.guard(p_write boolean default false) returns void language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or not coalesce(public.dtf_is_staff_admin(),false) then raise exception 'غير مسموح' using errcode='42501';end if;
 if p_write then perform public.dtf_require_shift();end if;
end$$;
create function mydtf_finance_private.valid_money(v numeric,p_zero boolean default false) returns boolean language sql immutable set search_path='' as $$
 select coalesce(v::text not in ('NaN','Infinity','-Infinity') and v=round(v,2) and v<=99999999999 and (v>0 or (p_zero and v=0)),false)
$$;
create function mydtf_finance_private.balance(p_id uuid) returns numeric language sql stable security definer set search_path='' as $$
 select s.opening+coalesce((select sum(case when c.kind='income' then c.amount else -c.amount end) from mydtf_finance_private.cash c where c.session_id=s.id),0) from mydtf_finance_private.sessions s where s.id=p_id
$$;
create function mydtf_finance_private.debt(p_id uuid) returns numeric language sql stable security definer set search_path='' as $$
 select coalesce((select sum(total-paid) from mydtf_finance_private.purchases where supplier_id=p_id),0)-coalesce((select sum(amount) from mydtf_finance_private.payments where supplier_id=p_id),0)
$$;
create function mydtf_finance_private.cash_add(p_request uuid,p_kind text,p_amount numeric,p_note text) returns void language plpgsql security definer set search_path='' as $$
declare s mydtf_finance_private.sessions;e mydtf_finance_private.cash;
begin
 if p_request is null or p_kind not in ('income','expense','supplier') or not mydtf_finance_private.valid_money(p_amount) or length(trim(coalesce(p_note,''))) not between 3 and 450 then raise exception 'تحقق من المبلغ والسبب';end if;
 perform pg_catalog.pg_advisory_xact_lock(917421,1);
 select * into e from mydtf_finance_private.cash where id=p_request;
 if found then
 if e.kind=p_kind and e.amount=p_amount and e.note=trim(p_note) and e.actor=auth.uid() then return;end if;
 raise exception 'معرف العملية مستعمل';
 end if;
 select * into s from mydtf_finance_private.sessions where closed_at is null for update;
 if not found then raise exception 'افتح الصندوق أولاً';end if;
 if p_kind<>'income' and mydtf_finance_private.balance(s.id)<p_amount then raise exception 'الرصيد النقدي غير كاف';end if;
 insert into mydtf_finance_private.cash(id,session_id,kind,amount,note,actor) values(p_request,s.id,p_kind,p_amount,trim(p_note),auth.uid());
end$$;
create function public.dtf_nexus_cash_open(p_request uuid,p_opening numeric) returns uuid language plpgsql security definer set search_path='' as $$
declare s mydtf_finance_private.sessions;
begin
 perform mydtf_finance_private.guard(true);
 if p_request is null or not mydtf_finance_private.valid_money(p_opening,true) then raise exception 'مبلغ الافتتاح غير صحيح';end if;
 perform pg_catalog.pg_advisory_xact_lock(917421,1);
 select * into s from mydtf_finance_private.sessions where id=p_request;
 if found then if s.opening=p_opening and s.opened_by=auth.uid() then return s.id;end if;raise exception 'معرف العملية مستعمل';end if;
 if exists(select 1 from mydtf_finance_private.sessions where closed_at is null) then raise exception 'الصندوق مفتوح بالفعل';end if;
 insert into mydtf_finance_private.sessions(id,opening,opened_by) values(p_request,p_opening,auth.uid());
 return p_request;
end$$;
create function public.dtf_nexus_cash_move(p_request uuid,p_kind text,p_amount numeric,p_note text) returns void language plpgsql security definer set search_path='' as $$
begin
 perform mydtf_finance_private.guard(true);
 if p_kind not in ('income','expense') then raise exception 'نوع غير صحيح';end if;
 perform mydtf_finance_private.cash_add(p_request,p_kind,p_amount,p_note);
end$$;
create function public.dtf_nexus_cash_close(p_session uuid,p_counted numeric,p_note text) returns jsonb language plpgsql security definer set search_path='' as $$
declare s mydtf_finance_private.sessions;b numeric;
begin
 perform mydtf_finance_private.guard(true);
 if not mydtf_finance_private.valid_money(p_counted,true) or length(trim(coalesce(p_note,'')))>450 then raise exception 'مبلغ الإغلاق غير صحيح';end if;
 perform pg_catalog.pg_advisory_xact_lock(917421,1);
 select * into s from mydtf_finance_private.sessions where id=p_session for update;
 if not found then raise exception 'الصندوق غير موجود';end if;
 if s.closed_at is not null then if s.closed_by=auth.uid() and s.counted=p_counted and s.close_note=trim(coalesce(p_note,'')) then return to_jsonb(s);end if;raise exception 'الصندوق مغلق';end if;
 b:=mydtf_finance_private.balance(s.id);
 if b<>p_counted and length(trim(coalesce(p_note,'')))<3 then raise exception 'سبب الفرق مطلوب';end if;
 update mydtf_finance_private.sessions set closed_by=auth.uid(),closed_at=now(),counted=p_counted,expected=b,close_note=trim(coalesce(p_note,'')) where id=s.id returning * into s;
 return to_jsonb(s);
end$$;
create function public.dtf_nexus_supplier_save(p_id uuid,p_name text,p_phone text,p_note text) returns uuid language plpgsql security definer set search_path='' as $$
declare result uuid;
begin
 perform mydtf_finance_private.guard(true);
 if length(trim(coalesce(p_name,''))) not between 2 and 160 or length(coalesce(p_phone,''))>80 or length(coalesce(p_note,''))>450 then raise exception 'تحقق من بيانات المورّد';end if;
 if p_id is null then insert into mydtf_finance_private.suppliers(name,phone,note,actor) values(trim(p_name),trim(p_phone),trim(p_note),auth.uid()) returning id into result;
 else update mydtf_finance_private.suppliers set name=trim(p_name),phone=trim(p_phone),note=trim(p_note) where id=p_id returning id into result;end if;
 if result is null then raise exception 'المورّد غير موجود';end if;
 return result;
end$$;
create function public.dtf_nexus_supplier_purchase(p_request uuid,p_supplier uuid,p_kind text,p_qty numeric,p_length numeric,p_total numeric,p_paid numeric,p_method text,p_note text) returns numeric language plpgsql security definer set search_path='' as $$
declare s mydtf_finance_private.suppliers;e mydtf_finance_private.purchases;n text:=trim(coalesce(p_note,''));
begin
 perform mydtf_finance_private.guard(true);
 if p_request is null or p_kind not in ('film','ink','powder','other') or p_method not in ('cash','transfer','other') or not mydtf_finance_private.valid_money(p_total) or not mydtf_finance_private.valid_money(p_paid,true) or p_paid>p_total or not coalesce(p_qty>0 and p_qty<=100000 and p_qty=round(p_qty,3),false) or length(n) not between 3 and 450 then raise exception 'تحقق من بيانات الشراء';end if;
 if p_kind='film' and (p_qty<>trunc(p_qty) or p_qty>200 or not coalesce(p_length>0 and p_length<=10000 and p_length=round(p_length,3),false)) then raise exception 'عدد أو طول الرولوات غير صحيح';end if;
 if p_kind<>'film' then p_length:=null;end if;
 select * into s from mydtf_finance_private.suppliers where id=p_supplier and active for update;
 if not found then raise exception 'المورّد غير موجود';end if;
 select * into e from mydtf_finance_private.purchases where id=p_request;
 if found then if e.supplier_id=p_supplier and e.kind=p_kind and e.qty=p_qty and e.length_m is not distinct from p_length and e.total=p_total and e.paid=p_paid and e.method=p_method and e.note=n and e.actor=auth.uid() then return mydtf_finance_private.debt(s.id);end if;raise exception 'معرف العملية مستعمل';end if;
 if p_paid>0 and p_method='cash' then perform mydtf_finance_private.cash_add(p_request,'supplier',p_paid,left('شراء · '||s.name||' · '||n,450));end if;
 if p_kind='film' then perform public.dtf_add_rolls(p_qty::int,p_length,round(p_total/p_qty,2),s.name,n);
 elsif p_kind in ('ink','powder') then perform public.dtf_add_supply(p_kind,p_qty*1000,p_total,s.name,n);end if;
 insert into mydtf_finance_private.purchases(id,supplier_id,kind,qty,length_m,total,paid,method,note,actor) values(p_request,s.id,p_kind,p_qty,p_length,p_total,p_paid,p_method,n,auth.uid());
 return mydtf_finance_private.debt(s.id);
end$$;
create function public.dtf_nexus_supplier_pay(p_request uuid,p_supplier uuid,p_amount numeric,p_method text,p_note text) returns numeric language plpgsql security definer set search_path='' as $$
declare s mydtf_finance_private.suppliers;e mydtf_finance_private.payments;n text:=trim(coalesce(p_note,''));
begin
 perform mydtf_finance_private.guard(true);
 if p_request is null or not mydtf_finance_private.valid_money(p_amount) or p_method not in ('cash','transfer','other') or length(n) not between 3 and 450 then raise exception 'تحقق من مبلغ التسديد والسبب';end if;
 select * into s from mydtf_finance_private.suppliers where id=p_supplier for update;
 if not found then raise exception 'المورّد غير موجود';end if;
 select * into e from mydtf_finance_private.payments where id=p_request;
 if found then if e.supplier_id=p_supplier and e.amount=p_amount and e.method=p_method and e.note=n and e.actor=auth.uid() then return mydtf_finance_private.debt(s.id);end if;raise exception 'معرف العملية مستعمل';end if;
 if p_amount>mydtf_finance_private.debt(s.id) then raise exception 'المبلغ أكبر من الدين';end if;
 if p_method='cash' then perform mydtf_finance_private.cash_add(p_request,'supplier',p_amount,left('تسديد · '||s.name||' · '||n,450));end if;
 insert into mydtf_finance_private.payments(id,supplier_id,amount,method,note,actor) values(p_request,s.id,p_amount,p_method,n,auth.uid());
 return mydtf_finance_private.debt(s.id);
end$$;
create function public.dtf_nexus_finance_board() returns jsonb language plpgsql stable security definer set search_path='' as $$
declare s mydtf_finance_private.sessions;
begin
 perform mydtf_finance_private.guard(false);
 select * into s from mydtf_finance_private.sessions where closed_at is null;
 return jsonb_build_object('session',case when s.id is not null then to_jsonb(s)||jsonb_build_object('balance',mydtf_finance_private.balance(s.id)) else null end,
 'cash',coalesce((select jsonb_agg(to_jsonb(x) order by x.at desc) from (select * from mydtf_finance_private.cash where session_id=s.id order by at desc limit 200)x),'[]'),
 'closed',coalesce((select jsonb_agg(to_jsonb(x) order by x.closed_at desc) from (select * from mydtf_finance_private.sessions where closed_at is not null order by closed_at desc limit 30)x),'[]'),
 'suppliers',coalesce((select jsonb_agg(to_jsonb(x)||jsonb_build_object('debt',mydtf_finance_private.debt(x.id)) order by x.name) from mydtf_finance_private.suppliers x),'[]'));
end$$;
create function public.dtf_nexus_supplier_history(p_supplier uuid) returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 perform mydtf_finance_private.guard(false);
 return jsonb_build_object('debt',mydtf_finance_private.debt(p_supplier),'history',coalesce((select jsonb_agg(x.entry order by x.at desc) from (select to_jsonb(a)||jsonb_build_object('type','purchase') entry,a.at from mydtf_finance_private.purchases a where supplier_id=p_supplier union all select to_jsonb(b)||jsonb_build_object('type','payment'),b.at from mydtf_finance_private.payments b where supplier_id=p_supplier order by at desc limit 200)x),'[]'));
end$$;
revoke all on all functions in schema mydtf_finance_private from public,anon,authenticated;
revoke all on function public.dtf_nexus_cash_open(uuid,numeric),public.dtf_nexus_cash_move(uuid,text,numeric,text),public.dtf_nexus_cash_close(uuid,numeric,text),public.dtf_nexus_supplier_save(uuid,text,text,text),public.dtf_nexus_supplier_purchase(uuid,uuid,text,numeric,numeric,numeric,numeric,text,text),public.dtf_nexus_supplier_pay(uuid,uuid,numeric,text,text),public.dtf_nexus_finance_board(),public.dtf_nexus_supplier_history(uuid) from public,anon,authenticated;
grant execute on function public.dtf_nexus_cash_open(uuid,numeric),public.dtf_nexus_cash_move(uuid,text,numeric,text),public.dtf_nexus_cash_close(uuid,numeric,text),public.dtf_nexus_supplier_save(uuid,text,text,text),public.dtf_nexus_supplier_purchase(uuid,uuid,text,numeric,numeric,numeric,numeric,text,text),public.dtf_nexus_supplier_pay(uuid,uuid,numeric,text,text),public.dtf_nexus_finance_board(),public.dtf_nexus_supplier_history(uuid) to authenticated;
notify pgrst,'reload schema';