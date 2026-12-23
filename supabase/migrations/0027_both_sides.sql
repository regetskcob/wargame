-- A win over a person counts for the rating only when the loser's game says
-- the same.
--
-- Every pilot records their own round, and record_round believed whom they
-- say they outlasted: a changed client could name any account that was
-- online and take rating for a round that never happened that way.
--
-- Both sides -----------------------------------------------------------------
--
-- Both games name each other already: the winner in p_beaten, the loser in
-- p_beaten_by. So no client has to change, and old builds count as well.
--
-- * A defeat counts at once. Nobody gains by making one up.
-- * A win counts once the loser recorded the matching defeat, within two
--   minutes (everybody records at the end of the same round). Whoever comes
--   first leaves a claim in private.round_claims; the second call settles
--   it for both, so the winner's rating may rise a moment after their own
--   call.
-- * Without the loser's word (they left, lost the connection, or say
--   something else) the win brings neither rating nor the ten points for
--   outlasting them. The rest of the round counts as before.
--
-- A claim is used once, and a pilot has one per opponent, the newest.
-- Guests record nothing and are no rated opponents any more, for wins and
-- defeats alike.
--
-- This compares what two games say; it does not replay the round. Two
-- pilots who agree to lie still can, and CPU tanks, kills and damage stay
-- bounded by the ticket only (0019).

create table private.round_claims (
  player_id uuid not null references auth.users (id) on delete cascade,
  opponent_id uuid not null references auth.users (id) on delete cascade,
  -- Whether player_id says they outlasted opponent_id.
  won boolean not null,
  -- What a confirmed win brings, and the round it belongs to.
  gain integer not null default 0,
  xp integer not null default 0,
  result_id bigint references public.round_results (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (player_id, opponent_id)
);
create index round_claims_opponent on private.round_claims (opponent_id);
create index round_claims_result on private.round_claims (result_id);
-- Only record_round touches it.
alter table private.round_claims enable row level security;
revoke all on private.round_claims from public, anon, authenticated;

create or replace function public.record_round(
  p_name text,
  p_tank smallint,
  p_won boolean,
  p_kills integer,
  p_damage integer,
  p_shots integer,
  p_hits integer,
  p_survival integer,
  p_beaten uuid[] default '{}',
  p_beaten_by uuid[] default '{}',
  p_cpu_beaten integer default 0,
  p_cpu_beaten_by integer default 0,
  p_cpu_rating integer default 1000,
  p_ticket uuid default null,
  p_waves integer default 0,
  p_waves_base_fell boolean default false
)
returns table (rating integer, rating_change integer, xp integer, xp_gained integer)
language plpgsql
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  me uuid := auth.uid();
  v_name text := left(private.clean_name(p_name), 16);
  v_won boolean := coalesce(p_won, false);
  v_kills integer := least(greatest(coalesce(p_kills, 0), 0), 15);
  v_damage integer := least(greatest(coalesce(p_damage, 0), 0), 5000);
  v_shots integer := least(greatest(coalesce(p_shots, 0), 0), 3000);
  v_hits integer;
  v_survival integer := least(greatest(coalesce(p_survival, 0), 0), 1800);
  v_last timestamptz;
  v_since integer;
  v_start timestamptz;
  v_end timestamptz;
  v_used timestamptz;
  v_ticket_cpu integer;
  v_played integer;
  v_rating integer;
  v_opponents integer := 0;
  v_humans_beaten integer := 0;
  v_actual double precision := 0;
  v_expected double precision := 0;
  v_change integer := 0;
  v_gained integer;
  v_cpu_beaten integer := least(greatest(coalesce(p_cpu_beaten, 0), 0), 4);
  v_cpu_beaten_by integer := least(greatest(coalesce(p_cpu_beaten_by, 0), 0), 4);
  v_cpu_rating integer := least(greatest(coalesce(p_cpu_rating, 1000), 800), 1200);
  v_cpu_expected double precision;
  v_waves integer := least(greatest(coalesce(p_waves, 0), 0), 20);
  -- Eight each way, as many as a full room holds.
  v_beaten uuid[] := coalesce(p_beaten[1:8], '{}');
  v_beaten_by uuid[] := coalesce(p_beaten_by[1:8], '{}');
  v_confirmed uuid[];
  v_claimed integer;
  v_named integer;
  v_factor numeric := 1;
  v_result bigint;
  v_claim record;
begin
  if me is null then
    raise exception 'not signed in';
  end if;
  -- One call per pilot at a time, so parallel calls cannot all pass the
  -- checks below before the first one is written. The opponents are locked
  -- as well: both sides of a round record within the same moment, and the
  -- second must see the claim of the first. Always in the same order, so
  -- two calls never wait for each other.
  perform pg_advisory_xact_lock(l.key)
  from (
    select distinct hashtextextended(p::text, 11) as key
    from unnest(v_beaten || v_beaten_by || me) p
    where p is not null
    order by 1
  ) l;

  select max(r.created_at) into v_last
  from public.round_results r where r.player_id = me;
  if v_last > now() - interval '8 seconds' then
    raise exception 'round recorded too soon after the last one';
  end if;
  if (
    select count(*) from public.round_results r
    where r.player_id = me and r.created_at > now() - interval '1 hour'
  ) >= 60 then
    raise exception 'too many rounds in the last hour';
  end if;
  if (
    select count(*) from public.round_results r
    where r.player_id = me and r.created_at > now() - interval '1 day'
  ) >= 300 then
    raise exception 'too many rounds today';
  end if;

  if p_ticket is not null then
    select t.started_at, t.used_at, t.cpu into v_start, v_used, v_ticket_cpu
    from private.round_tickets t
    where t.id = p_ticket and t.player_id = me
      and t.started_at > now() - interval '1 day'
    for update;
    if v_used is not null then
      raise exception 'round already recorded';
    end if;
  end if;

  if v_start is not null then
    update private.round_tickets t set used_at = now() where t.id = p_ticket;
    -- The round ended at the latest when the pilot's next one started.
    select least(now(), coalesce(min(t.started_at), now())) into v_end
    from private.round_tickets t
    where t.player_id = me and t.started_at > v_start;
    v_played := floor(extract(epoch from v_end - v_start))::integer;
    if v_played < 5 then
      v_kills := 0;
      v_damage := 0;
      v_won := false;
      v_cpu_beaten := 0;
      v_cpu_beaten_by := 0;
    end if;
    v_survival := least(v_survival, v_played);
    v_kills := least(v_kills, 1 + v_played / 4);
    v_damage := least(v_damage, 200 + v_played * 150);
    v_shots := least(v_shots, 10 + v_played * 6);
    v_cpu_beaten := least(v_cpu_beaten, v_ticket_cpu, v_played / 5);
    v_cpu_beaten_by := least(v_cpu_beaten_by, v_ticket_cpu - v_cpu_beaten);
    v_waves := least(v_waves, v_played / 15);
  else
    -- Without a ticket: see "Rounds without a ticket" above.
    v_since := least(
      coalesce(ceil(extract(epoch from now() - v_last))::integer, 600),
      600
    );
    v_survival := least(v_survival, v_since);
    v_kills := least(v_kills, 1 + v_since / 20);
    v_damage := least(v_damage, 40 + v_since * 30);
    v_shots := least(v_shots, 10 + v_since * 6);
    v_cpu_beaten := 0;
    v_cpu_beaten_by := 0;
    v_waves := 0;
  end if;
  v_hits := least(greatest(coalesce(p_hits, 0), 0), v_shots);

  insert into public.scores as s (id, name)
  values (me, v_name)
  on conflict (id) do nothing;
  select s.rating into v_rating from public.scores s where s.id = me for update;

  -- Only accounts that are playing right now count as opponents (their
  -- game sends a heartbeat every minute). Guests record nothing, so they
  -- could never confirm a round; an opponent named on both sides counts on
  -- neither.
  select
    coalesce(array_agg(p.id) filter (where p.won), '{}'),
    coalesce(array_agg(p.id) filter (where not p.won), '{}')
  into v_beaten, v_beaten_by
  from (
    select c.id, bool_or(c.won) as won
    from (
      select unnest(v_beaten) as id, true as won
      union all
      select unnest(v_beaten_by), false
    ) c
    where c.id <> me
      and public.is_account(c.id)
      and exists (
        select 1 from public.online_pilots o
        where o.id = c.id and o.seen_at > now() - interval '5 minutes'
      )
    group by c.id
    having bool_and(c.won) = bool_or(c.won)
  ) p;
  v_claimed := cardinality(v_beaten);

  -- See "Both sides" at the top: a win counts once the loser said so.
  -- Stale claims go here, those another call is clearing are left to it, so
  -- calls of different rooms never wait for each other.
  delete from private.round_claims c
  where (c.player_id, c.opponent_id) in (
    select o.player_id, o.opponent_id from private.round_claims o
    where o.created_at < now() - interval '2 minutes'
    for update skip locked
  );
  with taken as (
    delete from private.round_claims c
    where c.opponent_id = me and not c.won and c.player_id = any(v_beaten)
      and c.created_at > now() - interval '2 minutes'
    returning c.player_id
  )
  select coalesce(array_agg(t.player_id), '{}') into v_confirmed from taken t;

  select
    count(*),
    coalesce(sum(o.score), 0),
    coalesce(
      sum(1.0 / (1 + power(10, (coalesce(s.rating, 1000) - v_rating) / 400.0))),
      0
    )
  into v_opponents, v_actual, v_expected
  from (
    select unnest(v_confirmed) as id, 1.0 as score
    union all
    select unnest(v_beaten_by), 0.0
  ) o
  left join public.scores s on s.id = o.id;
  v_humans_beaten := cardinality(v_confirmed);

  if v_start is null and v_claimed = 0 then
    v_won := false;
  end if;

  -- CPU tanks count as opponents with a fixed rating for their level.
  v_cpu_expected := 1.0 / (1 + power(10, (v_cpu_rating - v_rating) / 400.0));
  v_opponents := v_opponents + v_cpu_beaten + v_cpu_beaten_by;
  v_actual := v_actual + v_cpu_beaten;
  v_expected := v_expected + (v_cpu_beaten + v_cpu_beaten_by) * v_cpu_expected;

  -- Shared among everybody named, confirmed or not: the share of a win that
  -- is confirmed later is then the same as if it had been known now.
  v_named := v_opponents + v_claimed - v_humans_beaten;
  if v_opponents > 0 then
    v_change := round(32.0 * (v_actual - v_expected) / v_named);
  end if;
  v_gained := 10 + 20 * v_kills + (case when v_won then 50 else 0 end)
    + least(v_damage, 2000) / 10
    -- Opponents outlasted: the rated ones and the CPU tanks.
    + 10 * round(v_actual)::integer
    -- Waves beyond the regular eight: full for a base that held to the
    -- end, half for one that fell in the end.
    + greatest(v_waves - 8, 0)
      * (case when coalesce(p_waves_base_fell, false) then 15 else 30 end);
  -- The level of the CPU tanks, only for a round its ticket says had them.
  if coalesce(v_ticket_cpu, 0) > 0 then
    v_factor := case
      when v_cpu_rating < 900 then 0.75
      when v_cpu_rating > 1100 then 1.5
      else 1.0
    end;
    v_gained := round(v_gained * v_factor)::integer;
  end if;

  update public.scores s set
    name = v_name,
    wins = s.wins + (case when v_won then 1 else 0 end),
    rounds = s.rounds + 1,
    kills = s.kills + v_kills,
    damage = s.damage + v_damage,
    shots = s.shots + v_shots,
    hits = s.hits + v_hits,
    survival_seconds = s.survival_seconds + v_survival,
    xp = s.xp + v_gained,
    rating = greatest(100, s.rating + v_change),
    updated_at = now()
  where s.id = me;

  insert into public.round_results (
    player_id, name, tank_type, won, kills, damage, shots, hits,
    survival_seconds, opponents, rating_change, xp
  ) values (
    me, v_name, greatest(0, least(p_tank, 50)), v_won, v_kills, v_damage,
    v_shots, v_hits, v_survival, v_opponents, v_change, v_gained
  ) returning id into v_result;

  -- The wins nobody confirmed yet wait for the loser, with what they bring.
  insert into private.round_claims as c
    (player_id, opponent_id, won, gain, xp, result_id)
  select me, b.id, true,
    round(32.0 * (1 - 1.0 / (1 + power(
      10, (coalesce(s.rating, 1000) - v_rating) / 400.0
    ))) / v_named),
    round(10 * v_factor), v_result
  from unnest(v_beaten) as b(id)
  left join public.scores s on s.id = b.id
  where b.id <> all(v_confirmed)
  on conflict (player_id, opponent_id) do update set
    won = excluded.won, gain = excluded.gain, xp = excluded.xp,
    result_id = excluded.result_id, created_at = excluded.created_at;

  -- The defeats: a winner who recorded first gets what waited for this,
  -- the others find the confirmation when they record.
  for v_claim in
    delete from private.round_claims c
    where c.opponent_id = me and c.won and c.player_id = any(v_beaten_by)
      and c.created_at > now() - interval '2 minutes'
    returning c.player_id, c.gain, c.xp, c.result_id
  loop
    v_beaten_by := array_remove(v_beaten_by, v_claim.player_id);
    update public.scores s set
      rating = s.rating + v_claim.gain,
      xp = s.xp + v_claim.xp,
      -- The trigger of 0008 counted the round if it had an opponent before.
      rated_rounds = s.rated_rounds + (case when exists (
        select 1 from public.round_results r
        where r.id = v_claim.result_id and r.opponents = 0
      ) then 1 else 0 end),
      updated_at = now()
    where s.id = v_claim.player_id;
    update public.round_results r set
      opponents = r.opponents + 1,
      rating_change = r.rating_change + v_claim.gain,
      xp = r.xp + v_claim.xp
    where r.id = v_claim.result_id;
  end loop;
  insert into private.round_claims as c (player_id, opponent_id, won)
  select me, b.id, false from unnest(v_beaten_by) as b(id)
  on conflict (player_id, opponent_id) do update set
    won = excluded.won, gain = excluded.gain, xp = excluded.xp,
    result_id = excluded.result_id, created_at = excluded.created_at;

  return query
    select s.rating, v_change, s.xp, v_gained
    from public.scores s where s.id = me;
end;
$$;

revoke execute on function public.record_round from public, anon;
grant execute on function public.record_round to authenticated;
