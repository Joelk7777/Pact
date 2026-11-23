-- Partner stays on the profile row. Motivation and reminders are added in the profile settings migration.
alter table public.profiles
  add column partner text,
  add constraint profiles_partner_len check (partner is null or char_length(partner) between 1 and 12);

create function pact_private.accepted_partner(pact text) returns text
language sql stable security definer set search_path='' as $$
  select q.pact_id from public.friendships f
  join public.profiles q on q.id = case when f.sender = auth.uid() then f.recipient else f.sender end
  where auth.uid() in (f.sender, f.recipient) and f.accepted and q.pact_id = pact
  limit 1
$$;
revoke all on function pact_private.accepted_partner(text) from public, anon;
grant execute on function pact_private.accepted_partner(text) to authenticated;

create function public.set_motivation(reason text) returns void
language plpgsql security definer set search_path='' as $$
begin
  if auth.uid() is null then raise exception 'Sign in required'; end if;
  if reason is null or char_length(btrim(reason)) > 400 then raise exception 'Keep your reason under 400 characters'; end if;
  update public.profiles set motivation = btrim(reason) where id = auth.uid();
end $$;

create function public.set_partner(pact text) returns void
language plpgsql security definer set search_path='' as $$
declare cleaned text := nullif(upper(btrim(coalesce(pact, ''))), '');
begin
  if auth.uid() is null then raise exception 'Sign in required'; end if;
  if cleaned is not null and not exists (
    select 1 from public.friendships f
    join public.profiles q on q.id = case when f.sender = auth.uid() then f.recipient else f.sender end
    where auth.uid() in (f.sender, f.recipient) and f.accepted and q.pact_id = cleaned
  ) then raise exception 'Choose an accepted friend'; end if;
  update public.profiles set partner = cleaned where id = auth.uid();
end $$;
revoke all on function public.set_motivation(text), public.set_partner(text) from public, anon;
grant execute on function public.set_motivation(text), public.set_partner(text) to authenticated;

-- Streaks are calendar days in the account zone, not elapsed 24-hour periods and not tasks completed.
-- success: a check-in whose day is not a recorded relapse
-- relapse: daily_entries.outcome = setback (wins even if a check-in exists)
-- open: neither. An open day breaks a run but is not a relapse.
-- Today still open does not break the current streak. A relapse today sets it to 0.
-- Longest scans every recorded day so a later start date cannot erase a personal best.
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
  end if;

  visible_partner := case when p.partner is null then null else pact_private.accepted_partner(p.partner) end;
  select max(day) into last_setback from public.daily_entries
  where owner = p.id and outcome = 'setback' and goal = p.goal and day >= coalesce(p.goal_since, '-infinity'::date);

  return jsonb_build_object(
    'today', today, 'zone', p.reward_zone, 'goal', p.goal, 'target', p.weekly_target, 'start', p.start_day,
    'reset', ((today + 1)::timestamp at time zone p.reward_zone),
    'streak', streak, 'longest', longest, 'milestone', milestone, 'remaining', remaining,
    'confirmed', confirmed, 'window', window_days, 'motivation', p.motivation, 'partner', visible_partner,
    'goalDays', case when p.goal = 'abstinence' then today - greatest(p.start_day, last_setback, p.goal_since)
      else (select count(*) from public.daily_entries where owner = p.id and goal = p.goal and day >= coalesce(p.goal_since, '-infinity'::date) and outcome = 'aligned' and day between date_trunc('week', today)::date and today) end,
    'coins', (select coalesce(sum(coins), 0) from public.activity_completions where owner = p.id),
    'progress', (select count(*) from public.activity_completions where owner = p.id),
    'done', coalesce((select jsonb_agg(activity) from public.activity_completions where owner = p.id and day = today), '[]'),
    'todayEntry', (select jsonb_build_object('day', day, 'note', note, 'outcome', outcome) from public.daily_entries where owner = p.id and day = today),
    'entries', coalesce((select jsonb_agg(jsonb_build_object('day', day, 'note', note, 'outcome', outcome)) from public.daily_entries where owner = p.id and day >= first_day and day < first_day + interval '1 month'), '[]'),
    'marks', coalesce((select jsonb_agg(jsonb_build_object('day', day, 'activity', activity)) from public.activity_completions where owner = p.id and day >= first_day and day < first_day + interval '1 month'), '[]')
  );
end $$;
