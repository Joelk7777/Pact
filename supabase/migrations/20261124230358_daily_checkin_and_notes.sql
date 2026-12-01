-- Preserve the existing daily row, RLS, rewards, and legacy notes.
-- Reflections become independent of editable Calendar notes; no existing text is moved or deleted.
alter table public.daily_entries add column reflection text not null default ''
  check (char_length(reflection) <= 4000);

create function public.daily_checkin(entry_day date, kept boolean, reflection text, request_key uuid)
returns void language plpgsql security definer set search_path = '' as $$
declare p public.profiles; today date;
begin
  select * into strict p from public.profiles where id = auth.uid() for update;
  today := (now() at time zone p.reward_zone)::date;
  if entry_day is null or entry_day <> today or kept is null or request_key is null then
    raise exception 'Invalid check-in';
  end if;
  if reflection is null or char_length(reflection) > 4000 then raise exception 'Invalid reflection'; end if;
  -- Profile lock serializes simultaneous requests; one confirmed response per account day.
  if exists(select 1 from public.daily_entries e where e.owner = p.id and e.day = today and e.outcome in ('aligned', 'setback'))
     or exists(select 1 from public.activity_completions c where c.owner = p.id and c.day = today and c.activity = 'checkin') then return; end if;
  insert into public.daily_entries(owner, day, note, outcome, goal, reflection)
    values(p.id, today, '', case when kept then 'aligned' else 'setback' end, p.goal, btrim(reflection))
    on conflict(owner, day) do update set outcome = excluded.outcome, reflection = excluded.reflection, goal = excluded.goal;
  -- Reward uniqueness and permanent Sanctuary progression remain server authoritative.
  if kept then
    insert into public.activity_completions(owner, day, activity, coins, request_id)
      values(p.id, today, 'checkin', 10, request_key) on conflict do nothing;
  end if;
end $$;

create function public.save_day_note(entry_day date, journal text)
returns void language plpgsql security definer set search_path = '' as $$
declare p public.profiles; today date;
begin
  select * into strict p from public.profiles where id = auth.uid() for update;
  today := (now() at time zone p.reward_zone)::date;
  if entry_day is null or entry_day > today or journal is null or char_length(journal) > 4000 then raise exception 'Invalid note'; end if;
  insert into public.daily_entries(owner, day, note, outcome, goal)
    values(p.id, entry_day, btrim(journal), 'unknown', p.goal)
    on conflict(owner, day) do update set note = excluded.note;
end $$;
revoke all on function public.daily_checkin(date,boolean,text,uuid), public.save_day_note(date,text) from public, anon;
grant execute on function public.daily_checkin(date,boolean,text,uuid), public.save_day_note(date,text) to authenticated;

create or replace function public.practice_state(month_day date default null) returns jsonb
language plpgsql stable security invoker set search_path='' as $$
declare
  p public.profiles;
  today date;
  first_day date;
  bound date;
  streak int := 0;
  longest int := 0;
  run int := 0;
  cursor_day date;
  kind text;
  success_days date[];
  relapse_days date[];
  window_start date;
  window_days int := 0;
  confirmed int := 0;
  reported int := 0;
  milestone int;
  remaining int;
  last_setback date;
  visible_partner text;
begin
  select * into strict p from public.profiles where id = auth.uid();
  today := (now() at time zone p.reward_zone)::date;
  first_day := date_trunc('month', coalesce(month_day, today))::date;
  select least(
    p.start_day,
    coalesce((select min(day) from public.activity_completions where owner = p.id and activity = 'checkin'), p.start_day),
    coalesce((select min(day) from public.daily_entries where owner = p.id and outcome = 'setback'), p.start_day)
  ) into bound;

  select coalesce(array_agg(c.day), array[]::date[]) into success_days
  from public.activity_completions c
  where c.owner = p.id and c.activity = 'checkin' and c.day between bound and today
    and not exists (
      select 1 from public.daily_entries e
      where e.owner = p.id and e.day = c.day and e.outcome = 'setback'
    );
  select coalesce(array_agg(e.day), array[]::date[]) into relapse_days
  from public.daily_entries e
  where e.owner = p.id and e.outcome = 'setback' and e.day between bound and today;

  cursor_day := bound;
  while cursor_day <= today loop
    if cursor_day = any(relapse_days) then kind := 'relapse';
    elsif cursor_day = any(success_days) then kind := 'success';
    else kind := 'open';
    end if;
    if cursor_day = today and kind = 'open' then
      null;
    elsif kind = 'success' then
      run := run + 1;
      if run > longest then longest := run; end if;
    else
      run := 0;
    end if;
    cursor_day := cursor_day + 1;
  end loop;

  if today = any(relapse_days) then
    streak := 0;
  else
    cursor_day := case when today = any(success_days) then today else today - 1 end;
    while cursor_day >= p.start_day and cursor_day = any(success_days) loop
      streak := streak + 1;
      cursor_day := cursor_day - 1;
    end loop;
  end if;
  if streak > longest then longest := streak; end if;

  milestone := case
    when streak < 7 then 7
    when streak < 14 then 14
    when streak < 30 then 30
    when streak < 60 then 60
    when streak < 90 then 90
    when streak < 180 then 180
    when streak < 365 then 365
    else 0
  end;
  remaining := case when milestone = 0 then 0 else milestone - streak end;

  window_start := greatest(p.start_day, today - 29);
  if window_start <= today then
    window_days := today - window_start + 1;
    select count(*)::int into confirmed
    from unnest(success_days) as listed(day)
    where listed.day between window_start and today;
    select count(*)::int into reported
    from (
      select listed.day from unnest(success_days) as listed(day)
      where listed.day between window_start and today
      union
      select listed.day from unnest(relapse_days) as listed(day)
      where listed.day between window_start and today
    ) reported_days;
  end if;

  visible_partner := case when p.partner is null then null else pact_private.accepted_partner(p.partner) end;
  select max(day) into last_setback from public.daily_entries
  where owner = p.id and outcome = 'setback' and goal = p.goal and day >= coalesce(p.goal_since, '-infinity'::date);

  return jsonb_build_object(
    'today', today, 'zone', p.reward_zone, 'goal', p.goal, 'target', p.weekly_target, 'start', p.start_day,
    'reset', ((today + 1)::timestamp at time zone p.reward_zone),
    'streak', streak, 'longest', longest, 'milestone', milestone, 'remaining', remaining,
    'confirmed', confirmed, 'window', window_days, 'reported', reported, 'motivation', p.motivation, 'partner', visible_partner,
    'goalDays', case when p.goal = 'abstinence' then today - greatest(p.start_day, last_setback, p.goal_since)
      else (select count(*) from public.daily_entries where owner = p.id and goal = p.goal and day >= coalesce(p.goal_since, '-infinity'::date) and outcome = 'aligned' and day between date_trunc('week', today)::date and today) end,
    'coins', (select coalesce(sum(coins), 0) from public.activity_completions where owner = p.id),
    'progress', (select count(*) from public.activity_completions where owner = p.id),
    'tasksCompleted', (select count(*) from public.activity_completions where owner = p.id and activity like 'task.%'),
    'done', coalesce((select jsonb_agg(activity) from public.activity_completions where owner = p.id and day = today), '[]'),
    'todayEntry', (select jsonb_build_object('day', day, 'note', note, 'outcome', outcome, 'reflection', reflection) from public.daily_entries where owner = p.id and day = today),
    'entries', coalesce((select jsonb_agg(jsonb_build_object('day', day, 'note', note, 'outcome', outcome, 'reflection', reflection)) from public.daily_entries where owner = p.id and day >= first_day and day < first_day + interval '1 month'), '[]'),
    'marks', coalesce((select jsonb_agg(jsonb_build_object('day', day, 'activity', activity)) from public.activity_completions where owner = p.id and day >= first_day and day < first_day + interval '1 month'), '[]')
  );
end $$;
