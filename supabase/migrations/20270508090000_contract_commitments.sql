-- Kontrakt → Ekonomi (product owner, 2026-12-02): what the signed contracts
-- commit the club to, month by month for a calendar year, for the board's
-- budget. Read only: nothing is booked. Shown in Ekonomi to those who may read
-- the contracts, in sums per kind (players, leaders, other), never per name.
--
-- How a contract counts in a month it covers (any day of the month):
--   month  the amount                 year   the amount / 12
--   season the amount / the contract's months that year
--   once   the amount, in the month it starts
--   match  not summed; listed apart as amounts per match
-- Drafts do not count. A terminated contract counts until the day it ended;
-- one without an end date runs on.

create function internal.contract_commitments_for_actor(target_club_id uuid,target_year integer)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare year_start date; result jsonb;
begin
 perform internal.require_contracts(target_club_id,false);
 if target_year not between 2000 and 2100 then
  raise invalid_parameter_value using message='invalid_year'; end if;
 year_start:=make_date(target_year,1,1);
 with spans as (
  select c.id,c.kind,c.compensation_kr kr,c.compensation_period period,c.starts_on,
   least(coalesce(case when c.state='terminated' then c.terminated_on end,c.ends_on,'infinity'::date),
    coalesce(c.ends_on,'infinity'::date)) last_day
  from core.contracts c
  where c.club_id=target_club_id and c.state in('signed','terminated') and c.compensation_kr is not null),
 months as (
  select s.*,m.month,m.first_day
  from spans s
  cross join lateral (select g::integer as month,(year_start+make_interval(months=>g-1))::date first_day
   from generate_series(1,12) g) m
  where s.starts_on<=(m.first_day+interval '1 month'-interval '1 day')::date and s.last_day>=m.first_day),
 counted as (
  select m.*,count(*) over(partition by m.id) months_that_year from months m),
 amounts as (
  select c.month,c.kind,case c.period
    when 'month' then c.kr::numeric
    when 'year' then c.kr/12.0
    when 'season' then c.kr::numeric/c.months_that_year
    when 'once' then case when date_trunc('month',c.starts_on)=c.first_day then c.kr::numeric else 0 end
    else 0 end amount
  from counted c where c.period<>'match'),
 per_month as (
  select g::integer as month,
   coalesce(round(sum(a.amount)),0)::bigint total,
   coalesce(round(sum(a.amount) filter(where a.kind='player')),0)::bigint player,
   coalesce(round(sum(a.amount) filter(where a.kind='leader')),0)::bigint leader,
   coalesce(round(sum(a.amount) filter(where a.kind='other')),0)::bigint other
  from generate_series(1,12) g left join amounts a on a.month=g
  group by g)
 select jsonb_build_object(
  'year',target_year,
  'months',(select jsonb_agg(jsonb_build_object('month',p.month,'total',p.total,'player',p.player,
    'leader',p.leader,'other',p.other) order by p.month) from per_month p),
  'total',(select coalesce(round(sum(a.amount)),0)::bigint from amounts a),
  'by_kind',(select jsonb_build_object(
    'player',coalesce(round(sum(a.amount) filter(where a.kind='player')),0)::bigint,
    'leader',coalesce(round(sum(a.amount) filter(where a.kind='leader')),0)::bigint,
    'other',coalesce(round(sum(a.amount) filter(where a.kind='other')),0)::bigint) from amounts a),
  'contracts',(select count(distinct m.id) from months m),
  'per_match',coalesce((select jsonb_agg(jsonb_build_object('kr',x.kr,'count',x.n) order by x.kr desc)
    from (select m.kr,count(distinct m.id)::integer n from months m where m.period='match' group by m.kr) x),'[]'::jsonb))
 into result;
 return result;
end$$;

create function api.contract_commitments(target_club_id uuid,target_year integer) returns jsonb language sql
 security invoker set search_path='' as $$select internal.contract_commitments_for_actor(target_club_id,target_year)$$;

revoke all on function internal.contract_commitments_for_actor(uuid,integer),api.contract_commitments(uuid,integer)
 from public,anon,authenticated;
grant execute on function internal.contract_commitments_for_actor(uuid,integer),api.contract_commitments(uuid,integer)
 to authenticated;
notify pgrst, 'reload schema';
