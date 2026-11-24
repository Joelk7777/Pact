-- Onboarding answers stay coded, minors need a guardian acknowledgement, and tasks follow the codes.
begin;
insert into auth.users (id) values
  ('f0c15a00-0000-4000-8000-000000000001'),
  ('f0c15a00-0000-4000-8000-000000000002');

set local role authenticated;
select set_config('request.jwt.claim.sub', 'f0c15a00-0000-4000-8000-000000000001', true);
select public.finish_onboarding(
  'abstinence', current_date, 7, 'America/New_York', false, '', 'threshold',
  'quit', '18_24', false, null, 'week',
  array['night'], array['phone'], 'fewer');

do $$
declare g text; t int; band text;
begin
  select goal, weekly_target, age_band into g, t, band
  from public.profiles where id = 'f0c15a00-0000-4000-8000-000000000001';
  if g <> 'reduction' or t <> 3 or band <> '18_24' then
    raise exception 'Focus did not set the starting goal: % % %', g, t, band;
  end if;
end $$;

select set_config('request.jwt.claim.sub', 'f0c15a00-0000-4000-8000-000000000002', true);
do $$
begin
  begin
    perform public.finish_onboarding(
      'abstinence', current_date, 7, 'America/New_York', false, '', 'threshold',
      'quit', '13_15', false, null, null, array['morning'], array['stress'], 'stop');
    raise exception 'Minor continued without a guardian';
  exception when others then
    if sqlerrm not like '%guardian%' then raise; end if;
  end;
end $$;

select public.finish_onboarding(
  'abstinence', current_date, 7, 'America/New_York', false, '', 'threshold',
  'understand', '16_17', true, 'months', null,
  array['evening'], array['stress'], 'stop');

do $$
begin
  if exists (
    select 1 from public.profiles
    where id = 'f0c15a00-0000-4000-8000-000000000001'
  ) then raise exception 'Another account''s answers were visible'; end if;
end $$;

reset role;
do $$
declare picked text[];
begin
  picked := pact_private.pick_daily_tasks('f0c15a00-0000-4000-8000-000000000002', current_date, '{}');
  if cardinality(picked) <> 3 then raise exception 'Expected three tasks, got %', picked; end if;
  if picked && array['task.jumpingjacks','task.highknees','task.shadowbox','task.plank','task.stairs'] then
    raise exception 'Intense task assigned to a younger plan: %', picked;
  end if;
end $$;

reset role;
do $$
begin
  update public.profiles set age_band = 'under13' where id = 'f0c15a00-0000-4000-8000-000000000001';
  raise exception 'Exact or ineligible age was stored';
exception when check_violation then
  null;
end $$;

rollback;
