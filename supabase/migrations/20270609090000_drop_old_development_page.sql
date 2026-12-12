-- The old Utveckling page (S08 team plans with actions) gave way to
-- Säsongsplanering and was removed from the app on 2026-12-12. This drops
-- what only that page used: its three commands, the actions table, and the
-- old plans it made. Säsongsplanering keeps core.development_plans; only
-- plans without a season and with nothing from Säsongsplanering attached go.

drop function if exists api.add_development_action(uuid, text, text, timestamptz, bigint, uuid);
drop function if exists api.create_development_plan(uuid, uuid, text, uuid, text, text, uuid);
drop function if exists api.list_development_plans(uuid, uuid);
drop function if exists internal.add_development_action_for_actor(uuid, text, text, timestamptz, bigint, uuid);
drop function if exists internal.create_development_plan_for_actor(uuid, uuid, text, uuid, text, text, uuid);
drop function if exists internal.list_development_plans_for_actor(uuid, uuid);

drop table if exists core.development_actions;

delete from core.development_plans plan
where plan.season_starts_on is null
  and not exists (select 1 from core.team_development_periods x where x.plan_id = plan.id)
  and not exists (select 1 from core.team_development_goals x where x.plan_id = plan.id)
  and not exists (select 1 from core.team_development_principles x where x.plan_id = plan.id)
  and not exists (select 1 from core.team_development_kpis x where x.plan_id = plan.id)
  and not exists (select 1 from core.team_development_checkins x where x.plan_id = plan.id)
  and not exists (select 1 from core.team_development_blocks x where x.plan_id = plan.id)
  and not exists (select 1 from core.team_development_calendar_periods x where x.plan_id = plan.id);
