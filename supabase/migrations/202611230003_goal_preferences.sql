alter table public.profiles add column goal_since date;
create function public.set_practice_goal(new_goal text, new_start date, new_target integer) returns void
language plpgsql security definer set search_path='' as $$
declare p public.profiles; d date;
begin
 select * into strict p from public.profiles where id=auth.uid() for update;
 d := (now() at time zone p.reward_zone)::date;
 if new_start>d then raise exception 'Invalid start day'; end if;
 update public.profiles set goal=new_goal,start_day=new_start,weekly_target=new_target,
 goal_since=case when goal<>new_goal then d else goal_since end where id=p.id;
end $$;
revoke all on function public.set_practice_goal(text,date,integer) from public,anon;
grant execute on function public.set_practice_goal(text,date,integer) to authenticated;
create or replace function public.practice_state(month_day date default null) returns jsonb
language plpgsql stable security invoker set search_path='' as $$
declare p public.profiles; today date; first_day date; streak int := 0; cursor_day date; last_setback date;
begin
 select * into strict p from public.profiles where id=auth.uid();
 today := (now() at time zone p.reward_zone)::date;
 first_day := date_trunc('month',coalesce(month_day,today))::date;
 cursor_day := today;
 if not exists(select from public.activity_completions where owner=p.id and day=today and activity='checkin') then cursor_day:=today-1; end if;
 while exists(select from public.activity_completions where owner=p.id and day=cursor_day and activity='checkin') loop
   streak:=streak+1; cursor_day:=cursor_day-1;
 end loop;
 select max(day) into last_setback from public.daily_entries where owner=p.id and outcome='setback' and goal=p.goal and day>=coalesce(p.goal_since,'-infinity'::date);
 return jsonb_build_object('today',today,'zone',p.reward_zone,'goal',p.goal,'target',p.weekly_target,'start',p.start_day,
 'reset',((today+1)::timestamp at time zone p.reward_zone),'streak',streak,
 'goalDays',case when p.goal='abstinence' then today-greatest(p.start_day,last_setback,p.goal_since)
 else (select count(*) from public.daily_entries where owner=p.id and goal=p.goal and day>=coalesce(p.goal_since,'-infinity'::date) and outcome='aligned' and day between date_trunc('week',today)::date and today) end,
 'coins',(select coalesce(sum(coins),0) from public.activity_completions where owner=p.id),
 'progress',(select count(*) from public.activity_completions where owner=p.id),
 'done',coalesce((select jsonb_agg(activity) from public.activity_completions where owner=p.id and day=today),'[]'),
 'todayEntry',(select jsonb_build_object('day',day,'note',note,'outcome',outcome) from public.daily_entries where owner=p.id and day=today),
 'entries',coalesce((select jsonb_agg(jsonb_build_object('day',day,'note',note,'outcome',outcome)) from public.daily_entries where owner=p.id and day>=first_day and day<first_day+interval '1 month'),'[]'),
 'marks',coalesce((select jsonb_agg(jsonb_build_object('day',day,'activity',activity)) from public.activity_completions where owner=p.id and day>=first_day and day<first_day+interval '1 month'),'[]'));
end $$;
