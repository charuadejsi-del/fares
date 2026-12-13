-- Run only in independent MY DTF with existing testable admin, worker and client profiles.
begin;
do $test$
declare a uuid;w uuid;c uuid;v jsonb;denied boolean:=false;
begin
 select id into strict a from public.dtf_profiles where role='admin' and active limit 1;
 select id into strict w from public.dtf_profiles where role='printer' and active limit 1;
 select id into strict c from public.dtf_profiles where role='client' and active limit 1;
 perform set_config('role','authenticated',true);
 perform set_config('request.jwt.claim.sub',a::text,true);
 v:=public.dtf_fast_boot();if v->'profile'->>'id' is distinct from a::text or v->'settings'='null' then raise exception 'Bad admin boot';end if;
 v:=public.dtf_fast_board();if jsonb_typeof(v->'rows')<>'array' or jsonb_typeof(v->'ids')<>'array' then raise exception 'Bad board';end if;
 perform public.dtf_payroll_state();
 perform set_config('request.jwt.claim.sub',w::text,true);
 v:=public.dtf_fast_boot();if v->'profile'->>'id' is distinct from w::text or v->'pin'='null' then raise exception 'Bad worker boot';end if;
 perform public.dtf_fast_board();perform public.dtf_payroll_my_preview(current_date-1,current_date-1);
 perform set_config('request.jwt.claim.sub',c::text,true);
 begin perform public.dtf_fast_boot();exception when insufficient_privilege then denied:=true;end;
 if not denied then raise exception 'client allowed';end if;
end$test$;
rollback;
