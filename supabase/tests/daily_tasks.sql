-- Disposable fixtures for daily tasks. Run as a development database owner; everything rolls back.
begin;
insert into auth.users (id) values ('d417a5c0-0000-4000-8000-000000000001'), ('d417a5c0-0000-4000-8000-000000000002');
set local role authenticated;
select set_config('request.jwt.claim.sub', 'd417a5c0-0000-4000-8000-000000000001', true);
select public.finish_onboarding('abstinence', current_date - 3, 4, 'America/New_York', false);
select set_config('request.jwt.claim.sub', 'd417a5c0-0000-4000-8000-000000000002', true);
select public.finish_onboarding('reduction', current_date - 3, 4, 'America/New_York', false);

-- A plan for yesterday is excluded from today.
reset role;
insert into public.daily_task_plans (owner, day, tasks) values
  ('d417a5c0-0000-4000-8000-000000000002', (now() at time zone 'America/New_York')::date - 1,
   pact_private.pick_daily_tasks('d417a5c0-0000-4000-8000-000000000002', (now() at time zone 'America/New_York')::date, '{}'));
set local role authenticated;

do $$
declare
  s jsonb; again jsonb; t text[]; y text[];
  d date := (now() at time zone 'America/New_York')::date;
  uid text := 'd417a5c0-0000-4000-8000-000000000002';
begin
  perform set_config('request.jwt.claim.sub', uid, true);
  s := public.daily_tasks(array['task.pushups','task.wallpushups','task.jumpingjacks','task.squats','task.highknees','task.jog','task.march','task.calfraises','task.lunges','task.shadowbox','task.walk','task.reach','task.fold','task.armcircles','task.shoulderrolls','task.plank','task.sidestretch','task.stairs']);
  again := public.daily_tasks();
  t := array(select jsonb_array_elements_text(s->'tasks'));
  if cardinality(t) <> 3 or s->'tasks' <> again->'tasks' then raise exception 'Plan not stable: % vs %', s, again; end if;
  if t && array['task.pushups','task.wallpushups','task.jumpingjacks','task.squats','task.highknees','task.jog','task.march','task.calfraises','task.lunges','task.shadowbox','task.walk','task.reach','task.fold','task.armcircles','task.shoulderrolls','task.plank','task.sidestretch','task.stairs'] then raise exception 'Avoided task assigned: %', t; end if;
  select tasks into y from public.daily_task_plans where owner = uid::uuid and day = d - 1;
  if t && y then raise exception 'Repeated yesterday: % / %', t, y; end if;
  if (select count(*) from public.daily_task_plans) <> 2 then raise exception 'Plans from another account are visible'; end if;
  perform set_config('pact.user2_tasks', s->>'tasks', true);
end $$;

reset role;
do $$ begin
  if jsonb_array_length(current_setting('pact.user2_tasks')::jsonb) <> 3 then
    raise exception 'Expected three daily tasks';
  end if;
  if (select count(*) from pact_private.daily_task_library()) <> 57 then raise exception 'Unexpected library size'; end if;
end $$;
set local role authenticated;

do $$
declare
  s jsonb; t text[]; other text; a uuid := gen_random_uuid(); swapped jsonb; n text[];
  uid text := 'd417a5c0-0000-4000-8000-000000000001';
begin
  perform set_config('request.jwt.claim.sub', uid, true);
  s := public.daily_tasks();
  t := array(select jsonb_array_elements_text(s->'tasks'));

  -- Completing twice, or retrying, rewards once.
  perform public.complete_daily_task(t[1], a);
  perform public.complete_daily_task(t[1], a);
  s := public.complete_daily_task(t[1], gen_random_uuid());
  if jsonb_array_length(s->'done') <> 1 or (s->'done'->0->>'coins')::int <> 5 then raise exception 'Duplicate reward: %', s; end if;
  if (public.practice_state()->>'coins')::int <> 5 then raise exception 'Coins mismatch after completion'; end if;

  -- Unchecking removes the completion and the coins, and checking again rewards once more.
  s := public.reopen_daily_task(t[1]);
  if jsonb_array_length(s->'done') <> 0 then raise exception 'Task stayed done: %', s; end if;
  if (public.practice_state()->>'coins')::int <> 0 then raise exception 'Coins remained after uncheck'; end if;
  s := public.complete_daily_task(t[1], gen_random_uuid());
  if jsonb_array_length(s->'done') <> 1 or (s->'done'->0->>'coins')::int <> 5 then raise exception 'Recheck failed: %', s; end if;
  if (public.practice_state()->>'coins')::int <> 5 then raise exception 'Coins mismatch after recheck'; end if;

  -- Only assigned tasks can be completed.
  other := (select x from unnest(array['task.pushups','task.drink','task.sketch','task.makebed']) x where not (x = any(t)) limit 1);
  begin
    perform public.complete_daily_task(other, gen_random_uuid());
    raise exception 'Unassigned task accepted' using errcode = '22000';
  exception when raise_exception then null; end;

  -- Completed tasks cannot be swapped; open tasks swap to a new task.
  begin
    perform public.swap_daily_task(t[1]);
    raise exception 'Completed swap accepted' using errcode = '22000';
  exception when raise_exception then null; end;
  swapped := public.swap_daily_task(t[2]);
  n := array(select jsonb_array_elements_text(swapped->'tasks'));
  if cardinality(n) <> 3 or t[2] = any(n) or not (t[1] = any(n) and t[3] = any(n)) or (swapped->>'swaps')::int <> 1 then
    raise exception 'Unexpected swap: % -> %', t, n;
  end if;
  perform set_config('pact.user1_tasks', swapped->>'tasks', true);

  -- Direct writes and private helpers stay closed.
  begin
    insert into public.daily_task_plans (owner, day, tasks) values (uid::uuid, current_date + 5, t);
    raise exception 'Direct plan write accepted' using errcode = '22000';
  exception when insufficient_privilege then null; end;
  begin
    perform pact_private.ensure_task_plan(uid::uuid, current_date + 9, '{}');
    raise exception 'Private helper callable' using errcode = '22000';
  exception when insufficient_privilege then null; end;
end $$;

-- Videos: an open task accepts one upload; a completed task accepts none; the video doubles the reward.
do $$
declare
  t text[] := array(select jsonb_array_elements_text(current_setting('pact.user1_tasks')::jsonb));
  d date := (now() at time zone 'America/New_York')::date;
  uid text := 'd417a5c0-0000-4000-8000-000000000001';
  done_task text; open_task text; s jsonb;
begin
  perform set_config('request.jwt.claim.sub', uid, true);
  s := public.daily_tasks();
  done_task := s->'done'->0->>'task';
  open_task := (select x from unnest(t) x where x <> done_task limit 1);
  if not pact_private.task_video_open(uid || '/' || d || '_' || open_task || '.mov') then raise exception 'Open task rejects video'; end if;
  if pact_private.task_video_open(uid || '/' || d || '_' || done_task || '.mov') then raise exception 'Completed task accepts video'; end if;
  if pact_private.task_video_open('d417a5c0-0000-4000-8000-000000000002/' || d || '_' || open_task || '.mov') then raise exception 'Another folder accepted'; end if;
  if pact_private.task_video_open(uid || '/' || d || '_task.notreal.mov') then raise exception 'Unknown task accepted'; end if;
  perform set_config('pact.open_path', uid || '/' || d || '_' || open_task || '.mov', true);
  perform set_config('pact.open_task', open_task, true);
end $$;

reset role;
insert into storage.objects (bucket_id, name, owner) values ('task-videos', current_setting('pact.open_path'), 'd417a5c0-0000-4000-8000-000000000001');
set local role authenticated;

do $$
declare s jsonb; open_task text := current_setting('pact.open_task'); k int;
begin
  perform set_config('request.jwt.claim.sub', 'd417a5c0-0000-4000-8000-000000000001', true);
  s := public.daily_tasks();
  if not (s->'videos' ? open_task) then raise exception 'Video not reported: %', s; end if;
  s := public.complete_daily_task(open_task, gen_random_uuid());
  select (x->>'coins')::int into k from jsonb_array_elements(s->'done') x where x->>'task' = open_task;
  if k <> 10 then raise exception 'Video reward expected 10, got %', k; end if;
  if pact_private.task_video_open(current_setting('pact.open_path')) then raise exception 'Resubmission accepted'; end if;
  if (public.practice_state()->>'coins')::int <> 15 then raise exception 'Coin total mismatch'; end if;
  if (select count(*) from storage.objects where bucket_id = 'task-videos') <> 1 then raise exception 'Own video not readable'; end if;
  perform set_config('request.jwt.claim.sub', 'd417a5c0-0000-4000-8000-000000000002', true);
  if (select count(*) from storage.objects where bucket_id = 'task-videos') <> 0 then raise exception 'Another account can read the video'; end if;
end $$;

-- Six swaps a day.
do $$
declare s jsonb; open_task text;
begin
  perform set_config('request.jwt.claim.sub', 'd417a5c0-0000-4000-8000-000000000002', true);
  for i in 1..6 loop
    s := public.daily_tasks();
    open_task := s->'tasks'->>0;
    perform public.swap_daily_task(open_task);
  end loop;
  begin
    perform public.swap_daily_task(public.daily_tasks()->'tasks'->>0);
    raise exception 'Seventh swap accepted' using errcode = '22000';
  exception when raise_exception then
    if sqlerrm <> 'No more swaps today' then raise; end if;
  end;
end $$;
select 'daily tasks ok' as result;
rollback;
