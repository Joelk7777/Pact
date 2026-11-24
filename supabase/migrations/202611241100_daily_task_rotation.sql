-- Today's three tasks are a fresh shuffle of the library. Yesterday's three are skipped,
-- and the same account sees the same three until the day changes.
create or replace function pact_private.pick_daily_tasks(uid uuid, d date, excluded text[]) returns text[]
language sql stable set search_path = '' as $$
  select coalesce(array_agg(task order by score), '{}') from (
    select task, md5(uid::text || ':' || d::text || ':' || task) as score
    from pact_private.daily_task_library()
    where not (task = any(coalesce(excluded, '{}')))
    order by score
    limit 3
  ) picked
$$;
