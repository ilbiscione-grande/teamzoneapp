-- Städjobb för filer (product owner, 2026-12-03): a contract file or a
-- travel receipt whose row is gone stays in Storage, because the database
-- may not delete Storage objects. That happens when a person is erased
-- (their drafts and open expenses go, with their file rows) and when the
-- app could not remove the file after deleting it.
--
--   finding   an object in contract-files or travel-receipts with no row in
--             core.contract_files / core.travel_receipts, older than a day.
--             Every upload reserves its row first, so a fresh upload always
--             has one; the day is margin.
--   removing  the edge function storage-cleanup-worker takes up to 200 at a
--             time and removes them through the Storage API.
--   when      every night at 03:30 UTC pg_cron starts the worker, only when
--             there is something to remove, with the support worker's token.

create function internal.orphan_storage_files(batch_size integer default 200)
returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('bucket_id',o.bucket_id,'name',o.name)),'[]'::jsonb)
 from (select o.bucket_id,o.name from storage.objects o
  where o.bucket_id in('contract-files','travel-receipts')
   and o.created_at<now()-interval '1 day'
   and not (o.bucket_id='contract-files'
    and exists(select 1 from core.contract_files f where f.object_key=o.name))
   and not (o.bucket_id='travel-receipts'
    and exists(select 1 from core.travel_receipts r where r.object_key=o.name))
  order by o.created_at
  limit greatest(1,least(coalesce(batch_size,200),500))) o
$$;

create function api.orphan_storage_files(batch_size integer default 200)
returns jsonb language sql stable security invoker set search_path='' as
$$ select internal.orphan_storage_files(batch_size) $$;

create function internal.invoke_storage_cleanup_worker()
returns bigint language plpgsql security definer set search_path='' as $$
declare project_url text; worker_token text; request_id bigint;
begin
 if internal.orphan_storage_files(1)='[]'::jsonb then return null; end if;
 select decrypted_secret into project_url from vault.decrypted_secrets where name='project_url' limit 1;
 select decrypted_secret into worker_token from vault.decrypted_secrets where name='support_email_worker_token' limit 1;
 if nullif(project_url,'') is null or nullif(worker_token,'') is null then return null; end if;
 select net.http_post(
  url:=rtrim(project_url,'/')||'/functions/v1/storage-cleanup-worker',
  headers:=jsonb_build_object('Content-Type','application/json','x-teamzone-worker-token',worker_token),
  body:='{}'::jsonb,timeout_milliseconds:=30000) into request_id;
 return request_id;
end$$;

revoke all on function internal.orphan_storage_files(integer),api.orphan_storage_files(integer),
 internal.invoke_storage_cleanup_worker() from public,anon,authenticated;
grant execute on function internal.orphan_storage_files(integer),api.orphan_storage_files(integer) to service_role;

-- Every night at 03:30 UTC.
do $$
declare existing_job_id bigint;
begin
 if exists(select 1 from pg_namespace where nspname='cron') then
  for existing_job_id in select jobid from cron.job where jobname='storage-file-cleanup' loop
   perform cron.unschedule(existing_job_id);
  end loop;
  perform cron.schedule('storage-file-cleanup','30 3 * * *','select internal.invoke_storage_cleanup_worker();');
 end if;
end $$;
notify pgrst, 'reload schema';
