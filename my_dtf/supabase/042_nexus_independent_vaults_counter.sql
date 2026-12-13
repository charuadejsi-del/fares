-- Two explicitly initialized vaults, atomic internal transfers, idempotent counter orders.
alter table mydtf_finance_private.cash drop constraint cash_kind_check;
alter table mydtf_finance_private.cash add constraint cash_kind_check check(kind in ('income','expense','supplier','transfer_in','transfer_out'));
create or replace function mydtf_finance_private.balance(p_id uuid) returns numeric language sql stable security definer set search_path='' as $$
 select s.opening+coalesce((select sum(case when c.kind in ('income','transfer_in') then c.amount else -c.amount end) from mydtf_finance_private.cash c where c.session_id=s.id),0) from mydtf_finance_private.sessions s where s.id=p_id
$$;
create or replace function mydtf_finance_private.cash_add(p_request uuid,p_kind text,p_amount numeric,p_note text) returns void language plpgsql security definer set search_path='' as $$
declare s mydtf_finance_private.sessions;e mydtf_finance_private.cash;
begin
 if p_request is null or p_kind not in ('income','expense','supplier','transfer_in','transfer_out') or not mydtf_finance_private.valid_money(p_amount) or length(trim(coalesce(p_note,''))) not between 3 and 450 then raise exception 'تحقق من المبلغ والسبب';end if;
 perform pg_catalog.pg_advisory_xact_lock(917421,1);
 select * into e from mydtf_finance_private.cash where id=p_request;
 if found then
 if e.kind=p_kind and e.amount=p_amount and e.note=trim(p_note) and e.actor=auth.uid() then return;end if;
 raise exception 'معرف العملية مستعمل';end if;
 select * into s from mydtf_finance_private.sessions where closed_at is null for update;
 if not found then raise exception 'افتح الصندوق أولاً';end if;
 if p_kind not in ('income','transfer_in') and mydtf_finance_private.balance(s.id)<p_amount then raise exception 'الرصيد النقدي غير كاف';end if;
 insert into mydtf_finance_private.cash(id,session_id,kind,amount,note,actor) values(p_request,s.id,p_kind,p_amount,trim(p_note),auth.uid());
end$$;
create table mydtf_finance_private.vaults(id text primary key check(id in ('vault1','vault2')),opening numeric(14,2) check(opening>=0),initialized_by uuid,initialized_at timestamptz);
insert into mydtf_finance_private.vaults(id) values('vault1'),('vault2');
create table mydtf_finance_private.vault_moves(id uuid primary key,source text not null check(source in ('reception','vault1','vault2','external')),destination text not null check(destination in ('reception','vault1','vault2','external')),amount numeric(14,2) not null check(amount>0),note text not null,actor uuid not null,at timestamptz not null default now(),check(source<>destination));
create table mydtf_finance_private.counter_requests(id uuid primary key,order_id uuid not null references public.dtf_orders(id),actor uuid not null,client_id uuid not null,length_cm numeric not null,note text not null);
alter table mydtf_finance_private.vaults enable row level security;
alter table mydtf_finance_private.vault_moves enable row level security;
alter table mydtf_finance_private.counter_requests enable row level security;
revoke all on mydtf_finance_private.vaults,mydtf_finance_private.vault_moves,mydtf_finance_private.counter_requests from public,anon,authenticated;
create function mydtf_finance_private.vault_balance(p_id text) returns numeric language sql stable security definer set search_path='' as $$
 select v.opening+coalesce((select sum(case when destination=p_id then amount else -amount end) from mydtf_finance_private.vault_moves where source=p_id or destination=p_id),0) from mydtf_finance_private.vaults v where v.id=p_id
$$;
create function public.dtf_nexus_vault_init(p_vault text,p_opening numeric) returns void language plpgsql security definer set search_path='' as $$
begin
 if auth.uid() is null or public.dtf_my_role()::text is distinct from 'admin' then raise exception 'خاص بالمدير' using errcode='42501';end if;
 if not mydtf_finance_private.valid_money(p_opening,true) then raise exception 'مبلغ غير صحيح';end if;
 perform pg_catalog.pg_advisory_xact_lock(917421,1);
 update mydtf_finance_private.vaults set opening=p_opening,initialized_by=auth.uid(),initialized_at=now() where id=p_vault and initialized_at is null;
 if not found then raise exception 'الخزنة مهيأة مسبقاً أو غير موجودة';end if;
end$$;
create function public.dtf_nexus_vault_transfer(p_request uuid,p_from text,p_to text,p_amount numeric,p_note text) returns void language plpgsql security definer set search_path='' as $$
declare e mydtf_finance_private.vault_moves;n text:=trim(coalesce(p_note,''));
begin
 if auth.uid() is null or public.dtf_my_role()::text is distinct from 'admin' then raise exception 'خاص بالمدير' using errcode='42501';end if;
 if p_request is null or p_from not in ('reception','vault1','vault2','external') or p_to not in ('reception','vault1','vault2','external') or p_from=p_to or (p_from not in ('vault1','vault2') and p_to not in ('vault1','vault2')) or not mydtf_finance_private.valid_money(p_amount) or length(n) not between 3 and 350 then raise exception 'تحقق من بيانات الحركة';end if;
 perform pg_catalog.pg_advisory_xact_lock(917421,1);
 select * into e from mydtf_finance_private.vault_moves where id=p_request;
 if found then
 if e.source=p_from and e.destination=p_to and e.amount=p_amount and e.note=n and e.actor=auth.uid() then return;end if;
 raise exception 'معرف العملية مستخدم';end if;
 if exists(select 1 from mydtf_finance_private.vaults where id in (p_from,p_to) and initialized_at is null) then raise exception 'هيئ الخزنة أولاً';end if;
 if p_from in ('vault1','vault2') and mydtf_finance_private.vault_balance(p_from)<p_amount then raise exception 'رصيد الخزنة غير كاف';end if;
 if p_from='reception' then perform mydtf_finance_private.cash_add(md5('vault:'||p_request::text)::uuid,'transfer_out',p_amount,'تحويل داخلي إلى '||p_to||' · '||n);
 elsif p_to='reception' then perform mydtf_finance_private.cash_add(md5('vault:'||p_request::text)::uuid,'transfer_in',p_amount,'تحويل داخلي من '||p_from||' · '||n);end if;
 insert into mydtf_finance_private.vault_moves(id,source,destination,amount,note,actor) values(p_request,p_from,p_to,p_amount,n,auth.uid());
end$$;
create function public.dtf_nexus_vault_board() returns jsonb language plpgsql stable security definer set search_path='' as $$
begin
 if auth.uid() is null or public.dtf_my_role()::text is distinct from 'admin' then raise exception 'خاص بالمدير' using errcode='42501';end if;
 return jsonb_build_object('vaults',(select jsonb_agg(to_jsonb(v)||jsonb_build_object('balance',mydtf_finance_private.vault_balance(v.id)) order by v.id) from mydtf_finance_private.vaults v),'moves',coalesce((select jsonb_agg(to_jsonb(x) order by x.at desc) from(select * from mydtf_finance_private.vault_moves order by at desc limit 200)x),'[]'));
end$$;
create function public.dtf_nexus_counter_create_v2(p_request uuid,p_client uuid,p_length_cm numeric,p_note text) returns uuid language plpgsql security definer set search_path='' as $$
declare e mydtf_finance_private.counter_requests;o uuid;n text:=trim(coalesce(p_note,''));
begin
 perform mydtf_finance_private.guard(true);
 if p_request is null then raise exception 'معرف العملية مطلوب';end if;
 perform pg_catalog.pg_advisory_xact_lock(hashtextextended('counter:'||p_request::text,0));
 select * into e from mydtf_finance_private.counter_requests where id=p_request;
 if found then
 if e.client_id=p_client and e.length_cm=p_length_cm and e.note=n and e.actor=auth.uid() then return e.order_id;end if;
 raise exception 'معرف العملية مستخدم';end if;
 o:=public.dtf_nexus_counter_create(p_client,p_length_cm,n);
 insert into mydtf_finance_private.counter_requests(id,order_id,actor,client_id,length_cm,note) values(p_request,o,auth.uid(),p_client,p_length_cm,n);
 return o;
end$$;
-- Legacy transport workflow is preserved. Pickup collections require the new explicit payment method.
create or replace function public.dtf_mark_delivered(p_order uuid,p_amount_paid numeric) returns void language plpgsql security definer set search_path='' as $$
declare o public.dtf_orders;
begin
 if auth.uid() is null or not public.dtf_is_staff_admin() then raise exception 'Réservé au gérant';end if;
 perform public.dtf_require_shift();
 select * into o from public.dtf_orders where id=p_order for update;
 if not found or o.status not in ('shipped','ready_pickup','printed') then raise exception 'Statut incompatible';end if;
 if o.delivery_mode='pickup' then
 if p_amount_paid is distinct from o.amount_paid then raise exception 'حدّث التطبيق أو استعمل موقع MY DTF لتحديد طريقة الدفع';end if;
 update public.dtf_orders set status='delivered' where id=p_order;
 else
 if not mydtf_finance_private.valid_money(p_amount_paid,true) or p_amount_paid>o.print_amount+o.delivery_fee then raise exception 'مبلغ غير صحيح';end if;
 update public.dtf_orders set status='delivered',amount_paid=p_amount_paid where id=p_order;
 end if;
end$$;
revoke all on function mydtf_finance_private.vault_balance(text) from public,anon,authenticated;
revoke all on function public.dtf_nexus_vault_init(text,numeric),public.dtf_nexus_vault_transfer(uuid,text,text,numeric,text),public.dtf_nexus_vault_board(),public.dtf_nexus_counter_create_v2(uuid,uuid,numeric,text),public.dtf_mark_delivered(uuid,numeric) from public,anon,authenticated;
grant execute on function public.dtf_nexus_vault_init(text,numeric),public.dtf_nexus_vault_transfer(uuid,text,text,numeric,text),public.dtf_nexus_vault_board(),public.dtf_nexus_counter_create_v2(uuid,uuid,numeric,text),public.dtf_mark_delivered(uuid,numeric) to authenticated;
notify pgrst,'reload schema';