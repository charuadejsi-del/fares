-- MY DTF NEXUS Ancien only (Supabase pxifieuohgthtqkwasug). Never apply to the debieb Graphic project.
-- The admin can free storage once printing is over (or the order is cancelled).
-- Rows are kept as tombstones: sizes, quantities, prices and history never change.
-- Rejected orders are excluded: the client may still correct and resend the same photos.
alter table mydtf_files_private.files add column deleted_at timestamptz, add column deleted_by uuid;
alter table public.dtf_order_images add column deleted_at timestamptz;

create function public.dtf_nexus_can_purge(p_bucket text,p_path text) returns boolean language sql stable security definer set search_path='' as $$
 select coalesce(auth.uid() is not null and public.dtf_my_role()='admin' and case p_bucket
 when 'dtf-production-files' then exists(select 1 from mydtf_files_private.files f join public.dtf_orders o on o.id=f.order_id where f.path=p_path and o.status in ('printed','ready_pickup','shipped','delivered','cancelled'))
 when 'dtf-images' then exists(select 1 from public.dtf_order_images i where p_path in (i.storage_path,i.thumb_path))
  and not exists(select 1 from public.dtf_order_images i join public.dtf_orders o on o.id=i.order_id where p_path in (i.storage_path,i.thumb_path) and o.status not in ('printed','ready_pickup','shipped','delivered','cancelled'))
 else false end,false)
$$;
revoke all on function public.dtf_nexus_can_purge(text,text) from public,anon,authenticated;
grant execute on function public.dtf_nexus_can_purge(text,text) to authenticated;
create policy nexus_admin_purge on storage.objects for delete to authenticated using(bucket_id in ('dtf-production-files','dtf-images') and public.dtf_nexus_can_purge(bucket_id,name));

-- Called after the Storage API removed the objects; refuses while an object is still there.
create function public.dtf_nexus_files_purged(p_order uuid,p_paths text[]) returns integer language plpgsql security definer set search_path='' as $$
declare a integer;b integer;
begin
 if auth.uid() is null or public.dtf_my_role() is distinct from 'admin' then raise exception 'الحذف خاص بالمدير' using errcode='42501';end if;
 if p_order is null or coalesce(cardinality(p_paths),0) not between 1 and 200 then raise exception 'بيانات الملف غير صحيحة';end if;
 perform 1 from public.dtf_orders where id=p_order and status in ('printed','ready_pickup','shipped','delivered','cancelled');
 if not found then raise exception 'الحذف متاح فقط بعد انتهاء الطباعة أو إلغاء الطلبية';end if;
 if exists(select 1 from storage.objects s where (s.bucket_id='dtf-production-files' and s.name in (select f.path from mydtf_files_private.files f where f.order_id=p_order and f.path=any(p_paths)))
  or (s.bucket_id='dtf-images' and s.name in (select unnest(array[i.storage_path,i.thumb_path]) from public.dtf_order_images i where i.order_id=p_order and i.storage_path=any(p_paths)))) then raise exception 'لم يُحذف الملف من التخزين. أعد المحاولة';end if;
 update mydtf_files_private.files set deleted_at=now(),deleted_by=auth.uid() where order_id=p_order and path=any(p_paths) and deleted_at is null;
 get diagnostics a=row_count;
 update public.dtf_order_images set deleted_at=now() where order_id=p_order and storage_path=any(p_paths) and deleted_at is null;
 get diagnostics b=row_count;
 return a+b;
end$$;
revoke all on function public.dtf_nexus_files_purged(uuid,text[]) from public,anon,authenticated;
grant execute on function public.dtf_nexus_files_purged(uuid,text[]) to authenticated;
notify pgrst,'reload schema';
