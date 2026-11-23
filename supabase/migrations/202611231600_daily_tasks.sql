-- Daily tasks: three activities per account day, stored so the set stays stable for the whole day.
-- Completions reuse activity_completions, whose unique (owner, day, activity) key rewards a task once.
-- A task completed while its private video exists earns 10 coins, otherwise 5. Pact never reviews video content.
-- Task ids must match TaskLibrary.swift.

create table public.daily_task_plans (
  owner uuid not null references public.profiles on delete cascade,
  day date not null,
  tasks text[] not null check (cardinality(tasks) = 3),
  swaps smallint not null default 0 check (swaps between 0 and 6),
  primary key (owner, day)
);
alter table public.daily_task_plans enable row level security;
revoke all on public.daily_task_plans from public, anon, authenticated;
grant select on public.daily_task_plans to authenticated;
create policy own_task_plans on public.daily_task_plans for select to authenticated using (owner = (select auth.uid()));

create function pact_private.daily_task_library() returns table(task text, category text)
language sql immutable set search_path = '' as $$
  values
    ('task.pushups','movement'),
    ('task.wallpushups','movement'),
    ('task.jumpingjacks','movement'),
    ('task.squats','movement'),
    ('task.highknees','movement'),
    ('task.jog','movement'),
    ('task.march','movement'),
    ('task.calfraises','movement'),
    ('task.lunges','movement'),
    ('task.shadowbox','movement'),
    ('task.walk','movement'),
    ('task.reach','movement'),
    ('task.fold','movement'),
    ('task.armcircles','movement'),
    ('task.shoulderrolls','movement'),
    ('task.plank','movement'),
    ('task.sidestretch','movement'),
    ('task.stairs','movement'),
    ('task.waterplant','productive'),
    ('task.makebed','productive'),
    ('task.putaway','productive'),
    ('task.wipedesk','productive'),
    ('task.foldclothes','productive'),
    ('task.shoes','productive'),
    ('task.nightstand','productive'),
    ('task.refill','productive'),
    ('task.dish','productive'),
    ('task.bin','productive'),
    ('task.shelf','productive'),
    ('task.laundry','productive'),
    ('task.sink','productive'),
    ('task.pockets','productive'),
    ('task.drink','reset'),
    ('task.washhands','reset'),
    ('task.splash','reset'),
    ('task.outside','reset'),
    ('task.changeroom','reset'),
    ('task.phoneaway','reset'),
    ('task.curtains','reset'),
    ('task.window','reset'),
    ('task.lights','reset'),
    ('task.neck','reset'),
    ('task.cold','reset'),
    ('task.newseat','reset'),
    ('task.lookfar','reset'),
    ('task.sketch','creative'),
    ('task.goal','creative'),
    ('task.doodle','creative'),
    ('task.stack','creative'),
    ('task.plane','creative'),
    ('task.toss','creative'),
    ('task.otherhand','creative'),
    ('task.goodthings','creative'),
    ('task.hum','creative'),
    ('task.pathead','creative'),
    ('task.star','creative'),
    ('task.letters','creative')

$$;

create function pact_private.clean_task_list(listed text[]) returns text[]
language sql immutable set search_path = '' as $$
  select coalesce(array_agg(distinct item), '{}')
  from unnest(coalesce(listed, '{}')) as item
  where item in (select task from pact_private.daily_task_library())
$$;

-- One task per category, ranked by a per-account, per-day hash.
create function pact_private.pick_daily_tasks(uid uuid, d date, excluded text[]) returns text[]
language sql stable set search_path = '' as $$
  select coalesce(array_agg(task order by score), '{}') from (
    select task, score from (
      select distinct on (category) task, md5(uid::text || ':' || d::text || ':' || task) as score
      from pact_private.daily_task_library()
      where not (task = any(coalesce(excluded, '{}')))
      order by category, score
    ) winners
    order by score
    limit 3
  ) picked
$$;

-- Yesterday's tasks are skipped first, then avoided tasks are relaxed if too few remain.
create function pact_private.ensure_task_plan(uid uuid, d date, avoid text[]) returns void
language plpgsql security definer set search_path = '' as $$
declare
  previous text[];
  chosen text[];
begin
  if exists (select 1 from public.daily_task_plans where owner = uid and day = d) then return; end if;
  select tasks into previous from public.daily_task_plans where owner = uid and day = d - 1;
  previous := coalesce(previous, '{}');
  chosen := pact_private.pick_daily_tasks(uid, d, avoid || previous);
  if cardinality(chosen) < 3 then chosen := pact_private.pick_daily_tasks(uid, d, previous); end if;
  if cardinality(chosen) < 3 then chosen := pact_private.pick_daily_tasks(uid, d, '{}'); end if;
  insert into public.daily_task_plans (owner, day, tasks) values (uid, d, chosen) on conflict do nothing;
end $$;

create function pact_private.task_plan_payload(uid uuid, d date) returns jsonb
language sql stable security definer set search_path = '' as $$
  select jsonb_build_object(
    'day', d,
    'tasks', to_jsonb(pl.tasks),
    'swaps', pl.swaps,
    'done', coalesce((
      select jsonb_agg(jsonb_build_object('task', c.activity, 'coins', c.coins))
      from public.activity_completions c
      where c.owner = uid and c.day = d and c.activity = any(pl.tasks)
    ), '[]'),
    'videos', coalesce((
      select jsonb_agg(t.task)
      from unnest(pl.tasks) as t(task)
      where exists (
        select 1 from storage.objects o
        where o.bucket_id = 'task-videos' and o.name = uid::text || '/' || d::text || '_' || t.task || '.mov'
      )
    ), '[]')
  )
  from public.daily_task_plans pl
  where pl.owner = uid and pl.day = d
$$;

create function public.daily_tasks(avoid text[] default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  p public.profiles;
  today date;
begin
  select * into strict p from public.profiles where id = auth.uid();
  today := (now() at time zone p.reward_zone)::date;
  perform pact_private.ensure_task_plan(p.id, today, pact_private.clean_task_list(avoid));
  return pact_private.task_plan_payload(p.id, today);
end $$;

create function public.swap_daily_task(task_key text, avoid text[] default '{}') returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  p public.profiles;
  today date;
  plan public.daily_task_plans;
  previous text[];
  clean text[] := pact_private.clean_task_list(avoid);
  kept text[];
  replacement text;
begin
  select * into strict p from public.profiles where id = auth.uid();
  today := (now() at time zone p.reward_zone)::date;
  perform pact_private.ensure_task_plan(p.id, today, clean);
  select * into strict plan from public.daily_task_plans where owner = p.id and day = today for update;
  if not (task_key = any(plan.tasks)) then raise exception 'That task isn''t assigned today'; end if;
  if exists (select 1 from public.activity_completions where owner = p.id and day = today and activity = task_key) then
    raise exception 'Completed tasks can''t be swapped';
  end if;
  if plan.swaps >= 6 then raise exception 'No more swaps today'; end if;
  select tasks into previous from public.daily_task_plans where owner = p.id and day = today - 1;
  previous := coalesce(previous, '{}');
  select coalesce(array_agg(l.category), '{}') into kept
  from pact_private.daily_task_library() l where l.task = any(plan.tasks) and l.task <> task_key;
  select l.task into replacement
  from pact_private.daily_task_library() l
  where not (l.task = any(plan.tasks || previous || clean))
  order by (l.category = any(kept)), md5(p.id::text || ':' || today::text || ':' || l.task)
  limit 1;
  if replacement is null then
    select l.task into replacement
    from pact_private.daily_task_library() l
    where not (l.task = any(plan.tasks))
    order by md5(p.id::text || ':' || today::text || ':' || l.task)
    limit 1;
  end if;
  update public.daily_task_plans
  set tasks = array_replace(tasks, task_key, replacement), swaps = swaps + 1
  where owner = p.id and day = today;
  return pact_private.task_plan_payload(p.id, today);
end $$;

create function public.complete_daily_task(task_key text, request_key uuid) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  p public.profiles;
  today date;
  plan public.daily_task_plans;
  filmed boolean;
begin
  select * into strict p from public.profiles where id = auth.uid() for update;
  today := (now() at time zone p.reward_zone)::date;
  select * into plan from public.daily_task_plans where owner = p.id and day = today;
  if not found or not (task_key = any(plan.tasks)) then raise exception 'That task isn''t assigned today'; end if;
  if not exists (select 1 from public.activity_completions where owner = p.id and request_id = request_key) then
    filmed := exists (
      select 1 from storage.objects o
      where o.bucket_id = 'task-videos' and o.name = p.id::text || '/' || today::text || '_' || task_key || '.mov'
    );
    insert into public.activity_completions (owner, day, activity, coins, request_id)
    values (p.id, today, task_key, case when filmed then 10 else 5 end, request_key)
    on conflict do nothing;
  end if;
  return pact_private.task_plan_payload(p.id, today);
end $$;

-- Private task videos: <owner>/<day>_<task>.mov. Uploads are accepted only for today's open tasks,
-- so a completed task can't be resubmitted. Owners can read and delete their own files.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('task-videos', 'task-videos', false, 52428800, array['video/quicktime', 'video/mp4']);

create function pact_private.task_video_open(object_name text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1
    from public.profiles p
    join public.daily_task_plans pl on pl.owner = p.id and pl.day = (now() at time zone p.reward_zone)::date
    cross join lateral unnest(pl.tasks) as t(task)
    where p.id = auth.uid()
      and object_name = p.id::text || '/' || pl.day::text || '_' || t.task || '.mov'
      and not exists (
        select 1 from public.activity_completions c
        where c.owner = p.id and c.day = pl.day and c.activity = t.task
      )
  )
$$;

create policy task_video_read on storage.objects for select to authenticated
  using (bucket_id = 'task-videos' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy task_video_insert on storage.objects for insert to authenticated
  with check (bucket_id = 'task-videos' and pact_private.task_video_open(name));
create policy task_video_delete on storage.objects for delete to authenticated
  using (bucket_id = 'task-videos' and (storage.foldername(name))[1] = (select auth.uid())::text);

revoke all on function
  pact_private.daily_task_library(), pact_private.clean_task_list(text[]),
  pact_private.pick_daily_tasks(uuid, date, text[]), pact_private.ensure_task_plan(uuid, date, text[]),
  pact_private.task_plan_payload(uuid, date), pact_private.task_video_open(text),
  public.daily_tasks(text[]), public.swap_daily_task(text, text[]), public.complete_daily_task(text, uuid)
from public, anon, authenticated;
grant execute on function
  pact_private.task_video_open(text),
  public.daily_tasks(text[]), public.swap_daily_task(text, text[]), public.complete_daily_task(text, uuid)
to authenticated;

notify pgrst, 'reload schema';
