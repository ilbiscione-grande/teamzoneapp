begin;
set local statement_timeout='120s';
do $verify$
declare actor uuid;org uuid;root uuid;layout jsonb;view jsonb;p jsonb;plan jsonb;chosen jsonb;result jsonb;override jsonb;blocked jsonb;
 d date:=current_date+21;sid uuid;n integer;key uuid:=gen_random_uuid();foreign_resource uuid;
begin
 select profile_id into actor from core.booking_members where role='admin' limit 1;
 perform set_config('request.jwt.claim.sub',actor::text,true);execute 'set local role authenticated';
 org:=api.create_booking_organization('Occurrence choices verification rollback','other',null);
 root:=api.save_booking_resource_v2(org,null,'{"name":"Choice fixture","category":"pitch","ownership_kind":"owned","timezone":"UTC","pitch_setup":"quarters"}',null);
 view:=api.get_booking_organization(org);
 select x->'pitch_layout' into layout from jsonb_array_elements(view->'resources') x where x->>'id'=root::text;
 perform api.create_booking((layout->>'A1')::uuid,(d+7+time '17:00') at time zone 'UTC',(d+7+time '19:00') at time zone 'UTC',null,null,null,null);
 p:=jsonb_build_object('target_resource_ids',jsonb_build_array(layout->>'A'),'series_weekdays',jsonb_build_array(extract(isodow from d)::integer),'series_interval',1,
  'first_day',d,'last_day',d+14,'start_at','17:00','end_at','19:00','zone','UTC','dry_run',true);
 plan:=api.create_booking_multi_series(p);
 select x into blocked from jsonb_array_elements(plan->'times') x where (x->>'clash')::boolean;
 if jsonb_array_length(plan->'times')<>3 or jsonb_array_length(blocked->'blocked_resources')<>1
  or blocked->'blocked_resources'->0->>'resource_id'<>layout->>'A' then raise exception 'Missing selected half blocking reason';end if;
 override:=jsonb_build_object('original_starts_at',blocked->'original_starts_at','starts_at',blocked->'starts_at','ends_at',blocked->'ends_at','resource_ids',jsonb_build_array(layout->>'B'));
 p:=p||jsonb_build_object('occurrence_overrides',jsonb_build_array(override));chosen:=api.create_booking_multi_series(p);
 if exists(select 1 from jsonb_array_elements(chosen->'times') x where (x->>'clash')::boolean) or (select count(*) from jsonb_array_elements(chosen->'times') x where (x->>'changed')::boolean)<>1
  then raise exception 'Alternative did not resolve exactly one occurrence';end if;
 -- A newly occupied alternative invalidates the entire expected plan; roll back this race fixture.
 begin
  perform api.create_booking((layout->>'B')::uuid,(d+7+time '17:00') at time zone 'UTC',(d+7+time '19:00') at time zone 'UTC',null,null,null,null);
  begin
   perform api.execute_booking_command(gen_random_uuid(),'create_booking_multi_series',p||jsonb_build_object('dry_run',false,'expected_plan',chosen),null);
   raise exception 'Occupied alternative accepted';
  exception when serialization_failure then if sqlerrm<>'stale_revision' then raise;end if;end;
  raise assert_failure using message='rollback race fixture';
 exception when assert_failure then if sqlerrm<>'rollback race fixture' then raise;end if;end;
 result:=api.execute_booking_command(key,'create_booking_multi_series',p||jsonb_build_object('dry_run',false,'expected_plan',chosen),null);sid:=(result->>'series_id')::uuid;
 if api.execute_booking_command(key,'create_booking_multi_series',p||jsonb_build_object('dry_run',false,'expected_plan',chosen),null)<>result then raise exception 'Replay failed';end if;
 execute 'reset role';
 if (select count(*) from core.booking_bookings where series_id=sid and resource_id=(layout->>'A')::uuid)<>2
  or (select count(*) from core.booking_bookings where series_id=sid and resource_id=(layout->>'B')::uuid and starts_at=(d+7+time '17:00') at time zone 'UTC')<>1 then raise exception 'Changed other dates or lost exception';end if;
 execute 'set local role authenticated';
 -- Move a complete three-quarter selection, preserving the other occurrences.
 p:=p||jsonb_build_object('target_resource_ids',jsonb_build_array(layout->>'A1',layout->>'A2',layout->>'B1'),'start_at','20:00','end_at','22:00','occurrence_overrides','[]'::jsonb);
 plan:=api.create_booking_multi_series(p);blocked:=plan->'times'->1;
 override:=jsonb_build_object('original_starts_at',blocked->'original_starts_at','starts_at',(d+7+time '14:00') at time zone 'UTC','ends_at',(d+7+time '16:00') at time zone 'UTC','resource_ids',jsonb_build_array(layout->>'A1',layout->>'A2',layout->>'B1'));
 p:=p||jsonb_build_object('occurrence_overrides',jsonb_build_array(override));chosen:=api.create_booking_multi_series(p);
 result:=api.execute_booking_command(gen_random_uuid(),'create_booking_multi_series',p||jsonb_build_object('dry_run',false,'expected_plan',chosen),null);sid:=(result->>'series_id')::uuid;
 execute 'reset role';
 if (select count(*) from core.booking_bookings where series_id=sid)<>9 or
  (select count(*) from core.booking_bookings where series_id=sid and starts_at=(d+7+time '14:00') at time zone 'UTC')<>3 then raise exception 'Incomplete changed group';end if;
 execute 'set local role authenticated';
 -- Invalid exceptions: unknown scheduled date, duplicates, cross-date moves and changed duration.
 for override in select value from jsonb_array_elements(jsonb_build_array(
  jsonb_build_array((p->'occurrence_overrides'->0)||jsonb_build_object('original_starts_at',(d+1+time '20:00') at time zone 'UTC')),
  (p->'occurrence_overrides')||(p->'occurrence_overrides'),
  jsonb_build_array((p->'occurrence_overrides'->0)||jsonb_build_object('starts_at',(d+8+time '14:00') at time zone 'UTC','ends_at',(d+8+time '16:00') at time zone 'UTC')),
  jsonb_build_array((p->'occurrence_overrides'->0)||jsonb_build_object('ends_at',(d+7+time '16:30') at time zone 'UTC'))
 )) loop
  begin perform api.create_booking_multi_series(p||jsonb_build_object('occurrence_overrides',override));raise exception 'Invalid override accepted';
  exception when invalid_parameter_value then null;end;
 end loop;
 -- Same-day alternative still respects disposition inherited from its parent.
 foreign_resource:=api.save_booking_resource_v2(org,null,'{"name":"Outside fixture","category":"room","ownership_kind":"external","owner_name":"Fixture owner","timezone":"UTC","available_from":"2020-01-01","available_until":"2020-01-02"}',null);
 override:=(p->'occurrence_overrides'->0)||jsonb_build_object('resource_ids',jsonb_build_array(foreign_resource));
 view:=api.create_booking_multi_series(p||jsonb_build_object('occurrence_overrides',jsonb_build_array(override)));
 if not (view->'times'->1->>'outside_disposition')::boolean then raise exception 'Disposition bypass';end if;
end;$verify$;
rollback;
select 'PASS: half-pitch alternative changes one date only, three-quarter time change keeps complete groups, replay, rejected duplicate/unknown/cross-day/duration changes and disposition checks; all fixtures rolled back' result;


