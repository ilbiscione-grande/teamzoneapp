-- Beslutspaket 14, steg 5a, städning: api.get_my_contexts lade till
-- club.memberships.manage som alias för club.admin så att gamla byggen av
-- appen och den publika sajten fortsatte fungera. Appen (webb och telefon)
-- och den publika sajten är nu driftsatta med club.admin, så aliaset tas bort
-- och funktionen återgår till sin ursprungliga form.
create or replace function api.get_my_contexts()
returns table(context_id uuid,club_id uuid,club_name text,team_id uuid,team_name text,role_package text,capabilities text[])
language sql stable security invoker set search_path='' as $$
 select * from internal.get_my_contexts_for_actor();
$$;

revoke all on function api.get_my_contexts() from public,anon;
grant execute on function api.get_my_contexts() to authenticated;

notify pgrst, 'reload schema';
