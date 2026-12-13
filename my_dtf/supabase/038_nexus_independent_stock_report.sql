-- Independent stock reporting; no stock or accounting writes.
create function public.dtf_nexus_stock_report(p_from date,p_to date) returns jsonb
language plpgsql stable security invoker set search_path='' as $$
declare totals jsonb;machines jsonb;suppliers jsonb;supplies jsonb;
begin
 if auth.uid() is null or coalesce(public.dtf_my_role()::text,'') not in ('admin','manager') then raise exception 'غير مسموح' using errcode='42501';end if;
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
end$$;
revoke all on function public.dtf_nexus_stock_report(date,date) from public,anon,authenticated;
grant execute on function public.dtf_nexus_stock_report(date,date) to authenticated;
notify pgrst,'reload schema';