-- Short onboarding answers live on the existing profile row.
-- Codes only: no free-text history of the habit, no birthday, no guardian contact.

create function pact_private.focus_codes_ok(values text[], allowed text[]) returns boolean
language sql immutable set search_path = '' as $$
  select values is not null
    and cardinality(values) = cardinality(array(select distinct unnest(values)))
    and values <@ allowed
$$;

create function pact_private.clean_focus(values text[], allowed text[]) returns text[]
language sql immutable set search_path = '' as $$
  select coalesce(array_agg(distinct item), '{}')
  from unnest(coalesce(values, '{}')) as item
  where item = any(allowed)
$$;

alter table public.profiles
  add column arrival text,
  add column age_band text,
  add column guardian_ack boolean not null default false,
  add column struggle_span text,
  add column last_episode text,
  add column urge_times text[] not null default '{}',
  add column urge_triggers text[] not null default '{}',
  add column aim text;

alter table public.profiles
  add constraint profiles_arrival_ok check (arrival is null or arrival in ('quit','cut','understand','suggested')),
  add constraint profiles_age_band_ok check (age_band is null or age_band in ('13_15','16_17','18_24','25_34','35_plus')),
  add constraint profiles_struggle_ok check (struggle_span is null or struggle_span in ('days','weeks','months','years')),
  add constraint profiles_last_ok check (last_episode is null or last_episode in ('today','week','month','longer')),
  add constraint profiles_aim_ok check (aim is null or aim in ('stop','fewer','steadier','clearer')),
  add constraint profiles_urge_times_ok check (pact_private.focus_codes_ok(urge_times, array['morning','afternoon','evening','night','alone','changes'])),
  add constraint profiles_triggers_ok check (pact_private.focus_codes_ok(urge_triggers, array['bored','stress','alone','phone','place','feeling','unsure'])),
  add constraint profiles_guardian_ok check (age_band is null or age_band not in ('13_15','16_17') or guardian_ack);

-- Direct updates stay closed. Callers change these through the functions below.
revoke update on table public.profiles from public, anon, authenticated;
grant update (display_name, motivation, remind_checkin, remind_tasks, remind_minutes, sanctuary_theme)
  on table public.profiles to authenticated;

drop function public.finish_onboarding(text, date, integer, text, boolean, text, text);

create function public.finish_onboarding(
  goal text,
  start_day date,
  weekly_target integer,
  reward_zone text,
  signed boolean,
  intention text default '',
  sanctuary text default 'threshold',
  arrival text default null,
  age_band text default null,
  guardian_ack boolean default false,
  struggle_span text default null,
  last_episode text default null,
  urge_times text[] default '{}',
  urge_triggers text[] default '{}',
  aim text default null
) returns void language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  clean text := btrim(coalesce(intention, ''));
  theme text := coalesce(sanctuary, 'threshold');
  why text := nullif(arrival, '');
  band text := nullif(age_band, '');
  span text := nullif(struggle_span, '');
  recent text := nullif(last_episode, '');
  want text := nullif(aim, '');
  times text[] := pact_private.clean_focus(urge_times, array['morning','afternoon','evening','night','alone','changes']);
  cues text[] := pact_private.clean_focus(urge_triggers, array['bored','stress','alone','phone','place','feeling','unsure']);
begin
  if uid is null or not exists(select 1 from pg_catalog.pg_timezone_names where name = reward_zone) then
    raise exception 'Invalid account or zone';
  end if;
  if start_day > (now() at time zone reward_zone)::date then raise exception 'Invalid start date'; end if;
  if char_length(clean) > 280 then raise exception 'Invalid intention'; end if;
  if theme not in ('threshold', 'summit', 'stillwater', 'garden') then raise exception 'Invalid sanctuary'; end if;
  if band in ('13_15','16_17') and not coalesce(guardian_ack, false) then
    raise exception 'A parent or guardian needs to agree';
  end if;
  if want is not null then
    goal := case when want in ('fewer','steadier') then 'reduction' else 'abstinence' end;
    weekly_target := case want when 'fewer' then 3 when 'steadier' then 5 when 'clearer' then 4 else 7 end;
  end if;
  insert into public.profiles (
    id, goal, start_day, weekly_target, reward_zone, sanctuary_theme,
    arrival, age_band, guardian_ack, struggle_span, last_episode, urge_times, urge_triggers, aim
  ) values (
    uid, goal, start_day, weekly_target, reward_zone, theme,
    why, band, coalesce(guardian_ack, false) and band in ('13_15','16_17'), span, recent, times, cues, want
  )
  on conflict do nothing;
  insert into public.commitments (id, signature_path, intention)
  values (uid, case when signed then uid::text || '/commitment.png' end, clean)
  on conflict do nothing;
end $$;

revoke all on function public.finish_onboarding(text, date, integer, text, boolean, text, text, text, text, boolean, text, text, text[], text[], text)
  from public, anon;
grant execute on function public.finish_onboarding(text, date, integer, text, boolean, text, text, text, text, boolean, text, text, text[], text[], text)
  to authenticated;

create function public.set_practice_focus(
  arrival text,
  age_band text,
  guardian_ack boolean,
  struggle_span text,
  last_episode text,
  urge_times text[],
  urge_triggers text[],
  aim text
) returns void language plpgsql security definer set search_path = '' as $$
declare
  p public.profiles;
  d date;
  why text := nullif(arrival, '');
  band text := nullif(age_band, '');
  span text := nullif(struggle_span, '');
  recent text := nullif(last_episode, '');
  want text := nullif(aim, '');
  times text[] := pact_private.clean_focus(urge_times, array['morning','afternoon','evening','night','alone','changes']);
  cues text[] := pact_private.clean_focus(urge_triggers, array['bored','stress','alone','phone','place','feeling','unsure']);
  next_goal text;
  next_target integer;
begin
  if why is null or want is null or cardinality(times) = 0 or cardinality(cues) = 0 then
    raise exception 'Incomplete answers';
  end if;
  if band in ('13_15','16_17') and not coalesce(guardian_ack, false) then
    raise exception 'A parent or guardian needs to agree';
  end if;
  select * into strict p from public.profiles where id = auth.uid() for update;
  d := (now() at time zone p.reward_zone)::date;
  next_goal := case when want in ('fewer','steadier') then 'reduction' else 'abstinence' end;
  next_target := case want when 'fewer' then 3 when 'steadier' then 5 when 'clearer' then 4 else 7 end;
  update public.profiles set
    arrival = why,
    age_band = band,
    guardian_ack = coalesce(guardian_ack, false) and band in ('13_15','16_17'),
    struggle_span = span,
    last_episode = recent,
    urge_times = times,
    urge_triggers = cues,
    aim = want,
    goal = next_goal,
    weekly_target = next_target,
    goal_since = case when p.goal <> next_goal then d else p.goal_since end
  where id = p.id;
end $$;

revoke all on function public.set_practice_focus(text, text, boolean, text, text, text[], text[], text) from public, anon;
grant execute on function public.set_practice_focus(text, text, boolean, text, text, text[], text[], text) to authenticated;

-- Prefer a category that matches the saved answers, and keep intense tasks off younger plans.
-- With no answers, ordering stays the per-day hash.
create or replace function pact_private.pick_daily_tasks(uid uuid, d date, excluded text[]) returns text[]
language sql stable set search_path = '' as $$
  with focus as (
    select coalesce(age_band, '') as age_band,
           coalesce(urge_times, '{}') as urge_times,
           coalesce(urge_triggers, '{}') as urge_triggers
    from public.profiles
    where id = uid
  ),
  ranked as (
    select l.task,
      case
        when f.age_band in ('13_15','16_17')
          and l.task in ('task.jumpingjacks','task.highknees','task.shadowbox','task.plank','task.stairs') then 2
        when (
          (f.urge_triggers && array['phone','alone'] or f.urge_times && array['night','evening'])
          and l.category = 'reset'
        ) or (
          (f.urge_triggers && array['stress','bored'] or f.urge_times && array['morning','afternoon'])
          and l.category = 'movement'
        ) or (
          f.urge_triggers && array['feeling','place'] and l.category in ('reset','creative')
        ) then 0
        else 1
      end as bias,
      md5(uid::text || ':' || d::text || ':' || l.task) as score
    from pact_private.daily_task_library() l
    left join focus f on true
  )
  select coalesce(array_agg(task order by bias, score), '{}')
  from (
    select task, bias, score
    from ranked
    where not (task = any(coalesce(excluded, '{}')))
    order by bias, score
    limit 3
  ) picked
$$;

notify pgrst, 'reload schema';
