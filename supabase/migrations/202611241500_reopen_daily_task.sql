-- Today's tasks can be unchecked. Removing the completion also removes its coins,
-- since the coin balance is the sum of activity_completions.

create function public.reopen_daily_task(task_key text) returns jsonb
language plpgsql security definer set search_path = '' as $$
declare
  p public.profiles;
  today date;
  plan public.daily_task_plans;
begin
  select * into strict p from public.profiles where id = auth.uid() for update;
  today := (now() at time zone p.reward_zone)::date;
  select * into plan from public.daily_task_plans where owner = p.id and day = today;
  if not found or not (task_key = any(plan.tasks)) then
    raise exception 'That task isn''t assigned today';
  end if;
  delete from public.activity_completions
  where owner = p.id and day = today and activity = task_key;
  return pact_private.task_plan_payload(p.id, today);
end $$;

revoke all on function public.reopen_daily_task(text) from public, anon, authenticated;
grant execute on function public.reopen_daily_task(text) to authenticated;

notify pgrst, 'reload schema';
