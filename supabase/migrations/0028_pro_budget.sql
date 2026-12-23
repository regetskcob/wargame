-- The Realtime budget follows what the Pro plan really carries.
--
-- Pro takes 2500 messages a second for the whole project, not the 500 the
-- budget of 400 was planned with (0018). 2000 keeps a fifth in reserve.
--
-- Builds that are out pass 400. As a cap of their own it would hurt
-- everybody once more than that is taken: such a build could never get a
-- slot, and waiting first in line (0023) it would hold up all who came
-- after it. So 400 and more now means the project's setting.

-- Only where the old default still stands: a project on the free plan has
-- set its own value.
update private.settings set value = 2000
where key = 'realtime_budget' and value = 400;

-- claim_load: as in 0023, but for v_budget.
create or replace function public.claim_load(
  p_room text,
  p_load integer,
  p_budget integer,
  p_force boolean default false
)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  me uuid := auth.uid();
  v_pad boolean := left(p_room, 4) = 'pad-';
  -- A full room of four with CPU tanks in capture the flag costs 252, a
  -- room of five 370; four phones on one screen 128.
  v_load integer := least(
    greatest(coalesce(p_load, 0), 0),
    case when left(p_room, 4) = 'pad-' then 160 else 400 end
  );
  v_setting integer := coalesce(
    (select s.value from private.settings s where s.key = 'realtime_budget'),
    400
  );
  -- 400 was the Pro default of the builds up to 1.11.4: it means "Pro",
  -- not a limit of its own (0028). Lower budgets still count.
  v_budget integer := case
    when p_budget >= 400 then v_setting
    else least(greatest(coalesce(p_budget, 80), 1), v_setting)
  end;
  v_other integer;
  v_held integer;
  v_claimer uuid;
  v_claimer_seen timestamptz;
begin
  if me is null then
    raise exception 'not signed in';
  end if;
  if p_room is null or char_length(p_room) not between 1 and 16 then
    raise exception 'not a room';
  end if;
  -- One claim at a time, so two cannot both take the last room.
  perform pg_advisory_xact_lock(hashtextextended('live_rooms', 15));
  delete from public.live_rooms r where r.seen_at < now() - interval '150 seconds';

  select r.load, r.claimed_by, r.claimer_seen_at
  into v_held, v_claimer, v_claimer_seen
  from public.live_rooms r where r.room = p_room;
  select coalesce(sum(r.load), 0) into v_other
  from public.live_rooms r where r.room <> p_room;

  if v_held is not null then
    -- The claimer is gone: whoever refreshes now holds the slot.
    if v_claimer <> me and v_claimer_seen < now() - interval '150 seconds' then
      update public.live_rooms r set claimed_by = me, claimer_seen_at = now()
      where r.room = p_room;
      v_claimer := me;
    elsif v_claimer = me then
      update public.live_rooms r set claimer_seen_at = now()
      where r.room = p_room;
    end if;
    if v_load = v_held
      or (v_load < v_held and v_claimer = me)
      or (v_load > v_held and v_other + v_load <= v_budget) then
      update public.live_rooms r set load = v_load, seen_at = now()
      where r.room = p_room;
      return true;
    end if;
    update public.live_rooms r set seen_at = now() where r.room = p_room;
    -- A lower load from somebody else is no refusal: the room fits.
    return v_load < v_held;
  end if;

  -- Who waits in the queue goes first: a new claim only passes when
  -- nobody who is still waiting joined it earlier (0023).
  if exists (
    select 1 from public.load_queue q
    where q.user_id <> me
      and q.seen_at > now() - interval '45 seconds'
      and q.joined_at < coalesce(
        (select m.joined_at from public.load_queue m where m.user_id = me),
        now()
      )
  ) then
    return false;
  end if;

  -- A pilot is in one room and has one pairing at a time: an older claim
  -- of the same kind goes, so nobody holds the budget with made up rooms.
  delete from public.live_rooms r
  where r.claimed_by = me and (left(r.room, 4) = 'pad-') = v_pad;
  select coalesce(sum(r.load), 0) into v_other from public.live_rooms r;
  if v_other + v_load > v_budget then
    return false;
  end if;
  insert into public.live_rooms (room, claimed_by, load)
  values (p_room, me, v_load);
  return true;
end;
$$;

revoke execute on function public.claim_load from public, anon;
grant execute on function public.claim_load to authenticated;
