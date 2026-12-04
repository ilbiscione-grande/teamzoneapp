begin;
set local statement_timeout='120s';
do $verify$
declare actor uuid;org uuid;root uuid;view jsonb;layout jsonb;p jsonb;plan jsonb;result jsonb;replay jsonb;
 sid uuid;key uuid:=gen_random_uuid();d date:=current_date+14;busy jsonb;n integer;versions jsonb;
begin
 select profile_id into actor from core.booking_members where role='admin' limit 1;
 perform set_config('request.jwt.claim.sub',actor::text,true);execute 'set local role authenticated';
 org:=api.create_booking_organization('Multi-series verification rollback','other',null);
 root:=api.save_booking_resource_v2(org,null,'{"name":"Whole fixture","category":"pitch","ownership_kind":"owned","timezone":"UTC","pitch_setup":"quarters"}',null);
 view:=api.get_booking_organization(org);
 select x->'pitch_layout' into layout from jsonb_array_elements(view->'resources') x where x->>'id'=root::text;
 busy:=api.create_booking((layout->>'A1')::uuid,(d+7+time '17:00') at time zone 'UTC',(d+7+time '19:00') at time zone 'UTC',null,null,null,null);
 p:=jsonb_build_object('target_resource_ids',jsonb_build_array(layout->>'A1',layout->>'A2',layout->>'B1'),'series_weekdays',jsonb_build_array(extract(isodow from d)::integer),
 'series_interval',1,'first_day',d,'last_day',d+14,'start_at','17:00','end_at','19:00','zone','UTC','booking_title','Three quarters fixture','dry_run',true);
 plan:=api.create_booking_multi_series(p);
 if jsonb_array_length(plan->'times')<>3 or (select count(*) from jsonb_array_elements(plan->'times') x where not (x->>'clash')::boolean)<>2 then raise exception 'Expected 2 whole free occurrences';end if;
 p:=p||jsonb_build_object('dry_run',false,'expected_plan',plan);
 result:=api.execute_booking_command(key,'create_booking_multi_series',p,null);sid:=(result->>'series_id')::uuid;
 view:=api.get_booking_series_plan((result->>'anchor_booking_id')::uuid);
 if jsonb_array_length(view->'defaults'->'resources')<>3 then raise exception 'Future plan lost resources';end if;
 replay:=api.execute_booking_command(key,'create_booking_multi_series',p,null);
 if replay<>result or (result->>'created')::integer<>2 then raise exception 'Replay or occurrence count failed';end if;
 execute 'reset role';
 select count(*) into n from core.booking_bookings where series_id=sid;
 if n<>6 or (select count(distinct group_id) from core.booking_bookings where series_id=sid)<>2 then raise exception 'Partial occurrence or duplicate replay';end if;
 if exists(select 1 from core.booking_bookings where series_id=sid group by series_sequence having count(*)<>3 or count(distinct group_id)<>1) then raise exception 'Bad shared sequence';end if;
 select jsonb_object_agg(id::text,revision) into versions from core.booking_bookings where series_id=sid;
 execute 'set local role authenticated';
 perform api.execute_booking_command(gen_random_uuid(),'cancel_booking_series',jsonb_build_object('target_series_id',sid),versions);
 execute 'reset role';
 if exists(select 1 from core.booking_bookings where series_id=sid and status<>'cancelled') then raise exception 'Whole series cancellation failed';end if;
 execute 'set local role authenticated';
 p:=p-'expected_plan'||'{"dry_run":true}';plan:=api.create_booking_multi_series(p);
 perform api.create_booking((layout->>'B1')::uuid,(d+time '17:00') at time zone 'UTC',(d+time '19:00') at time zone 'UTC',null,null,null,null);
 begin
  perform api.execute_booking_command(gen_random_uuid(),'create_booking_multi_series',p||jsonb_build_object('dry_run',false,'expected_plan',plan),null);
  raise exception 'Stale preview accepted';
 exception when serialization_failure then if sqlerrm<>'stale_revision' then raise;end if;end;
 execute 'reset role';
 if (select count(*) from core.booking_series where organization_id=org)<>1 then raise exception 'Stale command left partial series';end if;
 execute 'set local role authenticated';
 perform set_config('request.jwt.claim.sub',gen_random_uuid()::text,true);
 begin
  perform api.create_booking_multi_series(p);raise exception 'Outsider accepted';
 exception when insufficient_privilege then if sqlerrm<>'not_found' then raise;end if;end;
end;$verify$;
rollback;
select 'PASS: full-occurrence conflicts, shared sequence/group, replay, cancellation, stale preview rollback and outsider denial; no persisted fixtures' result;
