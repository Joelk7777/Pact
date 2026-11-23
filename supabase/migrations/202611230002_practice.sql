create table public.activity_completions (
 id uuid primary key default gen_random_uuid(), owner uuid not null references public.profiles on delete cascade,
 day date not null, activity text not null, coins int not null check(coins>=0), request_id uuid not null,
 unique(owner,day,activity), unique(owner,request_id)
);
create table public.daily_entries (
 id uuid primary key default gen_random_uuid(), owner uuid not null references public.profiles on delete cascade,
 day date not null, note text not null check(length(note)<=4000),
 outcome text not null check(outcome in ('unknown','aligned','setback')), goal text not null, unique(owner,day)
);
alter table public.activity_completions enable row level security;
alter table public.daily_entries enable row level security;
revoke all on public.activity_completions, public.daily_entries from public, anon, authenticated;
grant select on public.activity_completions, public.daily_entries to authenticated;
create policy own_activities on public.activity_completions for select to authenticated using(owner=(select auth.uid()));
create policy own_entries on public.daily_entries for select to authenticated using(owner=(select auth.uid()));

create function public.practice_save(activity_key text, entry_day date, request_key uuid, journal text default null, behavior text default null)
returns void language plpgsql security definer set search_path='' as $$
declare p public.profiles; today date; reward int;
begin
 select * into strict p from public.profiles where id=auth.uid() for update;
 today := (now() at time zone p.reward_zone)::date;
 if entry_day is null or entry_day>today then raise exception 'Invalid day'; end if;
 if activity_key <> 'journal' then
   if exists(select 1 from public.activity_completions where owner=p.id and request_id=request_key) then return; end if;
   if entry_day<>today then raise exception 'The account day has changed'; end if;
   reward := case activity_key when 'checkin' then 10 when 'walk' then 5 when 'mindful' then 5 when 'reflect' then 5 when 'routine' then 5 end;
   if reward is null then raise exception 'Unknown activity'; end if;
   insert into public.activity_completions(owner,day,activity,coins,request_id) values(p.id,today,activity_key,reward,request_key) on conflict do nothing;
 end if;
 if activity_key in ('journal','checkin') then
   insert into public.daily_entries(owner,day,note,outcome,goal) values(p.id,entry_day,journal,behavior,p.goal)
   on conflict(owner,day) do update set note=excluded.note,outcome=excluded.outcome;
 end if;
end $$;

create function public.practice_state(month_day date default null) returns jsonb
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
 select max(day) into last_setback from public.daily_entries where owner=p.id and outcome='setback' and goal=p.goal;
 return jsonb_build_object('today',today,'zone',p.reward_zone,'goal',p.goal,'target',p.weekly_target,
 'reset',((today+1)::timestamp at time zone p.reward_zone),'streak',streak,
 'goalDays',case when p.goal='abstinence' then today-greatest(p.start_day,last_setback)
 else (select count(*) from public.daily_entries where owner=p.id and goal=p.goal and outcome='aligned' and day between date_trunc('week',today)::date and today) end,
 'coins',(select coalesce(sum(coins),0) from public.activity_completions where owner=p.id),
 'progress',(select count(*) from public.activity_completions where owner=p.id),
 'done',coalesce((select jsonb_agg(activity) from public.activity_completions where owner=p.id and day=today),'[]'),
 'entries',coalesce((select jsonb_agg(jsonb_build_object('day',day,'note',note,'outcome',outcome)) from public.daily_entries where owner=p.id and day>=first_day and day<first_day+interval '1 month'),'[]'),
 'marks',coalesce((select jsonb_agg(jsonb_build_object('day',day,'activity',activity)) from public.activity_completions where owner=p.id and day>=first_day and day<first_day+interval '1 month'),'[]'));
end $$;
revoke all on function public.practice_save(text,date,uuid,text,text),public.practice_state(date) from public,anon;
grant execute on function public.practice_save(text,date,uuid,text,text),public.practice_state(date) to authenticated;
