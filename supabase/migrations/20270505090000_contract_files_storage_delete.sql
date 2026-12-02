-- Kontrakt (2026-12-02): a deleted file's object was left in storage.
-- Storage only deletes objects the select policy shows, and the read check
-- needed the file's row, which is gone by the time the app removes the
-- object. An editor who may delete an object may now also see it; this adds
-- no access, since editors already read every file of the club.
create or replace function internal.actor_can_read_contract_object(target_bucket text,target_key text)
returns boolean language sql stable security definer set search_path='' as $$
 select target_bucket='contract-files' and (exists(select 1 from core.contract_files f
  join core.contracts c on c.id=f.contract_id
  where f.bucket_id=target_bucket and f.object_key=target_key
   and internal.board_economy_access(c.club_id)<>'none'
   and (internal.contract_reader(c.club_id) or (c.state<>'draft' and f.kind in('generated','signed') and f.state='active'
    and internal.actor_owns_club_person(c.club_id,c.club_person_id))))
  or internal.actor_can_write_contract_object(target_bucket,target_key,false))
$$;
