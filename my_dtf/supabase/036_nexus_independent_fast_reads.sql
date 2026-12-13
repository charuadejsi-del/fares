create or replace function public.dtf_fast_boot()
returns jsonb language plpgsql security invoker set search_path='' as $$
declare profile jsonb;role_name text;cfg jsonb;team jsonb;pin jsonb;
begin
 if auth.uid() is null then raise exception 'Unauthorized' using errcode='42501';end if;
 select to_jsonb(p),p.role::text into profile,role_name from public.dtf_profiles p where p.id=auth.uid() and p.active and p.role<>'client';
 if profile is null then raise exception 'هذا الحساب ليس من فريق الورشة' using errcode='42501';end if;
 select to_jsonb(s) into cfg from public.dtf_settings s limit 1;
 select coalesce(jsonb_agg(jsonb_build_object('id',p.id,'full_name',p.full_name,'role',p.role,'active',p.active,'phone',p.phone) order by p.full_name),'[]'::jsonb) into team from public.dtf_profiles p where p.role<>'client';
 if role_name<>'admin' then select to_jsonb(x) into pin from public.dtf_pin_status() x;end if;
 return jsonb_build_object('profile',profile,'settings',cfg,'staff',team,'pin',pin);
end$$;
revoke all on function public.dtf_fast_boot() from public,anon,authenticated;
grant execute on function public.dtf_fast_boot() to authenticated;
create or replace function public.dtf_fast_board()
returns jsonb language plpgsql stable security invoker set search_path='' as $$
declare rows jsonb;lives jsonb;ids jsonb;
begin
 if auth.uid() is null or coalesce(public.dtf_my_role()::text,'') not in ('admin','manager','printer','designer') then raise exception 'Unauthorized' using errcode='42501';end if;
 select coalesce(jsonb_agg(to_jsonb(b)),'[]'::jsonb) into rows from public.dtf_machine_board() b;
 select coalesce(jsonb_agg(to_jsonb(l)),'[]'::jsonb) into lives from public.dtf_machine_live l;
 select coalesce(jsonb_agg(jsonb_build_object('id',m.id,'printexp_id',m.printexp_id,'assigned_operator_id',m.assigned_operator_id)),'[]'::jsonb) into ids from public.dtf_machines m;
 return jsonb_build_object('rows',rows,'live',lives,'ids',ids);
end$$;
revoke all on function public.dtf_fast_board() from public,anon,authenticated;
grant execute on function public.dtf_fast_board() to authenticated;
notify pgrst,'reload schema';