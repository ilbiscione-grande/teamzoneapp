-- Meta end-to-end test, scenario 17 (docs/implementation/meta-conversions-e2e.md):
-- links a synthetic test account to a synthetic youth player in Demoklubben IF,
-- so the account is a known minor (born 2015, with an active guardian).
-- TEST project only (hgcshgunvooyudvrcpig); no real member is touched.
--
-- 1. Create the account <mailbox>+minderarig yourself (sign up on the test
--    Webtools address and confirm the e-mail). No password is set here.
-- 2. Run this script with the mailbox given at run time, so no address is in
--    Git (bash, MAILBOX set in the shell only):
--      { echo "select set_config('e2e.mailbox', '$MAILBOX', false);"; cat supabase/seeds/meta_e2e_minor.sql; } > "$TMP/minor.sql"
--      npx supabase db query --remote=hgcshgunvooyudvrcpig --yes -f "$TMP/minor.sql"
--    It can be run again: an existing link is left as it is.
-- 3. Undo after the test: the statement at the end, commented out.

do $minor$
declare
 club uuid := (select id from core.clubs where slug = 'demoklubben-if');
 youth uuid;
 mailbox text := lower(nullif(current_setting('e2e.mailbox', true), ''));
 account uuid;
begin
 if mailbox is null or mailbox not like '%_@_%' then raise exception 'Set e2e.mailbox first (see the top of this file)'; end if;
 if club is null then raise exception 'Demoklubben IF does not exist (run demo_club.sql first)'; end if;
 -- Albin Johansson: born 2015, one active guardian, a demo_seed person.
 select p.id into youth from core.club_people p
 where p.club_id = club and p.display_name = 'Albin Johansson' and p.provenance = 'demo_seed' and p.birth_year = 2015;
 if youth is null then raise exception 'The synthetic youth player was not found'; end if;
 select u.id into account from auth.users u
 where lower(u.email) = split_part(mailbox, '@', 1) || '+minderarig@' || split_part(mailbox, '@', 2) and u.email_confirmed_at is not null;
 if account is null or not exists (select 1 from core.profiles where id = account) then
  raise exception 'Create and confirm <mailbox>+minderarig first';
 end if;
 if exists (select 1 from core.person_account_links where club_person_id = youth and state = 'active') then
  raise notice 'Already linked';
  return;
 end if;
 insert into core.person_account_links (club_id, club_person_id, profile_id, state, verified_at, created_by)
 values (club, youth, account, 'active', now(), account);
 raise notice 'Linked +minderarig → Albin Johansson (synthetic, born 2015)';
end;
$minor$;

-- The account is now a known minor for marketing.
select internal.marketing_known_minor(u.id) as known_minor
from auth.users u where lower(u.email) = lower(split_part(current_setting('e2e.mailbox'), '@', 1) || '+minderarig@' || split_part(current_setting('e2e.mailbox'), '@', 2));

-- Undo after the test:
-- update core.person_account_links set state = 'ended', ended_at = now(), revision = revision + 1
-- where profile_id = (select id from auth.users where lower(email) = lower(split_part(current_setting('e2e.mailbox'), '@', 1) || '+minderarig@' || split_part(current_setting('e2e.mailbox'), '@', 2))) and state = 'active';
