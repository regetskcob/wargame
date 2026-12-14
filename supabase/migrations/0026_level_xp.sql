-- Experience follows the level of the CPU tanks.
--
-- Testers asked for it: a round on hard earned the same experience as one
-- on easy, though the rating already counted CPU tanks with a fixed
-- rating for their level (800, 1000, 1200; 0007). record_round now
-- multiplies the experience of a round with CPU tanks by the factor of
-- their level: easy x0.75, normal x1, hard x1.5. The level comes from the
-- CPU rating the client already sends (p_cpu_rating), so old builds keep
-- working with the same signature. Whether CPU tanks took part comes from
-- the round ticket (cpu > 0): a room of people only, or a round without a
-- ticket, keeps the factor 1 whatever level the room had set. Defense
-- rounds send no CPU rating and keep 1 as well.
--
-- The factor mirrors BotLevel.xpFactor in lib/src/game/bot_level.dart.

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
begin
  if me is null then
    raise exception 'not signed in';
  end if;
  -- One call per pilot at a time, so parallel calls cannot all pass the
  -- checks below before the first one is written.
  perform pg_advisory_xact_lock(hashtextextended(me::text, 11));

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
  -- game sends a heartbeat every minute), at most eight each way, as many
  -- as a full room holds.
  with beaten as (
    select distinct b as id from unnest(coalesce(p_beaten, '{}')) b
    where b <> me
      and exists (select 1 from auth.users u where u.id = b)
      and exists (
        select 1 from public.online_pilots o
        where o.id = b and o.seen_at > now() - interval '5 minutes'
      )
    limit 8
  ), beaten_by as (
    select distinct b as id from unnest(coalesce(p_beaten_by, '{}')) b
    where b <> me
      and exists (select 1 from auth.users u where u.id = b)
      and exists (
        select 1 from public.online_pilots o
        where o.id = b and o.seen_at > now() - interval '5 minutes'
      )
    limit 8
  ), opponents as (
    select id, 1.0 as score from beaten
    union
    select id, 0.0 from beaten_by
  )
  select
    count(*),
    coalesce(sum(o.score), 0),
    coalesce(
      sum(1.0 / (1 + power(10, (coalesce(s.rating, 1000) - v_rating) / 400.0))),
      0
    )
  into v_opponents, v_actual, v_expected
  from opponents o
  left join public.scores s on s.id = o.id;
  v_humans_beaten := round(v_actual)::integer;

  if v_start is null and v_humans_beaten = 0 then
    v_won := false;
  end if;

  -- CPU tanks count as opponents with a fixed rating for their level.
  v_cpu_expected := 1.0 / (1 + power(10, (v_cpu_rating - v_rating) / 400.0));
  v_opponents := v_opponents + v_cpu_beaten + v_cpu_beaten_by;
  v_actual := v_actual + v_cpu_beaten;
  v_expected := v_expected + (v_cpu_beaten + v_cpu_beaten_by) * v_cpu_expected;

  if v_opponents > 0 then
    v_change := round(32.0 * (v_actual - v_expected) / v_opponents);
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
    v_gained := round(v_gained * (case
      when v_cpu_rating < 900 then 0.75
      when v_cpu_rating > 1100 then 1.5
      else 1.0
    end))::integer;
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
  );

  return query
    select s.rating, v_change, s.xp, v_gained
    from public.scores s where s.id = me;
end;
$$;

revoke execute on function public.record_round from public, anon;
grant execute on function public.record_round to authenticated;
