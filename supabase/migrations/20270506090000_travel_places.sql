-- Reseersättning, step 4 (product owner, 2026-12-01): distance per venue.
-- Each person saves their own travel time and distance to a place (an away
-- ground, a hall). An activity at that place is added with it instead of the
-- standard trip. The place is the activity's location name, compared without
-- case and extra spaces, since the calendar saves the same place many times.

create function internal.travel_place_key(place_name text)
returns text language sql immutable set search_path='' as $$
 select lower(regexp_replace(btrim(coalesce(place_name,'')),'\s+',' ','g'))
$$;

create table core.travel_places(
 club_person_id uuid not null references core.club_people(id) on delete cascade,
 club_id uuid not null,
 place_key text not null,
 place_name text not null check(length(place_name) between 1 and 160),
 minutes integer check(minutes between 1 and 1440),
 km numeric(6,1) check(km between 0.1 and 5000),
 round_trip boolean not null default true,
 updated_at timestamptz not null default now(),
 primary key(club_person_id,place_key),
 check(minutes is not null or km is not null),
 check(place_key=internal.travel_place_key(place_name))
);
alter table core.travel_places enable row level security;
revoke all on core.travel_places from public,anon,authenticated;

create function internal.travel_place_trip(person uuid,target_place text)
returns jsonb language sql stable security definer set search_path='' as $$
 select jsonb_build_object('minutes',p.minutes,'km',p.km,'round_trip',p.round_trip)
 from core.travel_places p where p.club_person_id=person and p.place_key=internal.travel_place_key(target_place)
$$;

-- As in 20270503090000, plus the activity's place and the saved trip to it.
create or replace function internal.travel_suggestions(target_club_id uuid,person uuid)
returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(jsonb_build_object('event_id',picked.id,'title',picked.title,
   'event_type',picked.event_type,'starts_at',picked.starts_at,'team_name',picked.team_name,
   'attended',picked.attended,'place',picked.place_name,
   'place_trip',case when picked.place_name is not null then internal.travel_place_trip(person,picked.place_name) end)
   order by picked.starts_at desc),'[]'::jsonb)
 from (select e.id,e.title,e.event_type,e.starts_at,team.name team_name,
   nullif(btrim(location.name),'') place_name,
   coalesce(fact.status in('present','late','partial'),false) attended
  from core.events e join core.teams team on team.id=e.owning_team_id
  left join core.event_locations location on location.id=e.location_id and location.club_id=e.club_id
  left join core.attendance_facts fact on fact.event_id=e.id and fact.club_person_id=person
  left join core.callups callup on callup.event_id=e.id and callup.club_person_id=person
   and callup.state<>'cancelled'
  where e.club_id=target_club_id and e.state in('scheduled','completed')
   and e.starts_at>=now()-interval '60 days' and e.starts_at<=now()+interval '12 hours'
   and (exists(select 1 from core.assignments a where a.club_id=target_club_id and a.club_person_id=person
     and a.state='active' and a.starts_at<=now() and (a.ends_at is null or a.ends_at>now())
     and (a.team_id=e.owning_team_id or exists(select 1 from core.event_teams et
      where et.event_id=e.id and et.team_id=a.team_id)))
    or fact.status in('present','late','partial') or callup.state='accepted')
   and fact.status is distinct from 'absent'
   and (fact.status is not null or callup.state is distinct from 'declined')
   and not exists(select 1 from core.travel_trips t where t.club_person_id=person
    and (t.event_id=e.id or t.trip_on=(e.starts_at at time zone 'Europe/Stockholm')::date))
   and internal.actor_can_read_event(e.id)
  order by e.starts_at desc limit 60) picked
$$;

-- As in 20270504090000, plus the saved places.
create or replace function internal.get_my_travel_for_actor(target_club_id uuid)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare person uuid;
begin
 person:=internal.travel_person(target_club_id,false);
 return jsonb_build_object(
  'person_id',person,
  'name',(select p.display_name from core.club_people p where p.id=person),
  'settings',internal.travel_settings_json(target_club_id),
  'can_decide',internal.travel_approver(target_club_id),
  'can_edit',internal.board_economy_access(target_club_id)='write',
  'defaults',(select jsonb_build_object('minutes',d.minutes,'km',d.km,'round_trip',d.round_trip)
   from core.travel_defaults d where d.club_person_id=person),
  'places',coalesce((select jsonb_agg(jsonb_build_object('name',p.place_name,'minutes',p.minutes,'km',p.km,
    'round_trip',p.round_trip) order by p.place_key)
   from core.travel_places p where p.club_person_id=person),'[]'::jsonb),
  'trips',coalesce((select jsonb_agg(internal.travel_trip_json(t) order by t.trip_on desc,t.created_at desc)
   from core.travel_trips t where t.club_person_id=person and t.claim_id is null),'[]'::jsonb),
  'expenses',coalesce((select jsonb_agg(internal.travel_expense_json(e) order by e.spent_on desc,e.created_at desc)
   from core.travel_expenses e where e.club_person_id=person and e.club_id=target_club_id
    and e.claim_id is null),'[]'::jsonb),
  'claims',coalesce((select jsonb_agg(internal.travel_claim_json(c) order by c.submitted_at desc)
   from core.travel_claims c where c.club_person_id=person and c.club_id=target_club_id
    and c.submitted_at>now()-interval '2 years'),'[]'::jsonb),
  'suggestions',internal.travel_suggestions(target_club_id,person));
end$$;

-- Saves the trip to a place; null for both forgets it. At most 200 places.
create function internal.save_my_travel_place_for_actor(target_club_id uuid,new_place_name text,new_minutes integer,
 new_km numeric,new_round_trip boolean)
returns void language plpgsql security definer set search_path='' as $$
declare person uuid; clean text:=regexp_replace(btrim(coalesce(new_place_name,'')),'\s+',' ','g');
 key text:=internal.travel_place_key(new_place_name);
begin
 person:=internal.travel_person(target_club_id,true);
 if length(clean) not between 1 and 160 then raise invalid_parameter_value using message='invalid_place'; end if;
 if new_minutes not between 1 and 1440 or new_km not between 0.1 and 5000 then
  raise invalid_parameter_value using message='invalid_distance'; end if;
 if new_minutes is null and new_km is null then
  delete from core.travel_places p where p.club_person_id=person and p.place_key=key; return; end if;
 if not exists(select 1 from core.travel_places p where p.club_person_id=person and p.place_key=key)
  and (select count(*) from core.travel_places p where p.club_person_id=person)>=200 then
  raise check_violation using message='too_many_places'; end if;
 insert into core.travel_places(club_person_id,club_id,place_key,place_name,minutes,km,round_trip)
 values(person,target_club_id,key,clean,new_minutes,round(new_km,1),coalesce(new_round_trip,true))
 on conflict(club_person_id,place_key) do update set place_name=excluded.place_name,minutes=excluded.minutes,
  km=excluded.km,round_trip=excluded.round_trip,updated_at=now();
end$$;

-- An erased person's places go, like the standard trip.
create function internal.erase_travel_places()
returns trigger language plpgsql security definer set search_path='' as $$
begin
 delete from core.travel_places where club_person_id=new.id;
 return null;
end$$;
create trigger erase_travel_places after update of provenance on core.club_people
 for each row when (new.provenance='anonymized' and old.provenance is distinct from new.provenance)
 execute function internal.erase_travel_places();

create function api.save_my_travel_place(target_club_id uuid,new_place_name text,new_minutes integer,new_km numeric,
 new_round_trip boolean) returns void language sql security invoker set search_path='' as
 $$select internal.save_my_travel_place_for_actor(target_club_id,new_place_name,new_minutes,new_km,new_round_trip)$$;

revoke all on function internal.travel_place_key(text),internal.travel_place_trip(uuid,text),
 internal.save_my_travel_place_for_actor(uuid,text,integer,numeric,boolean),internal.erase_travel_places(),
 api.save_my_travel_place(uuid,text,integer,numeric,boolean)
 from public,anon,authenticated;
grant execute on function internal.save_my_travel_place_for_actor(uuid,text,integer,numeric,boolean),
 api.save_my_travel_place(uuid,text,integer,numeric,boolean)
 to authenticated;
notify pgrst, 'reload schema';
