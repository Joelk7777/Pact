-- Disposable fixtures. Run as a development database owner in a single transaction.
begin;
insert into auth.users (id) values ('b07abf11-9a61-4e46-9089-633039710001'),('b07abf11-9a61-4e46-9089-633039710002');
set local role authenticated;
select set_config('request.jwt.claim.sub','b07abf11-9a61-4e46-9089-633039710001',true);
select public.finish_onboarding('reduction',current_date-10,4,'America/New_York',false,'  Keep my mornings  ');
do $$
begin
  if (select intention from public.commitments where id = auth.uid()) <> 'Keep my mornings' then
    raise exception 'Intention not saved';
  end if;
  if (select sanctuary_theme from public.profiles where id = auth.uid()) <> 'threshold' then
    raise exception 'Default sanctuary missing';
  end if;
  if (select completed_at from public.commitments where id = auth.uid()) is null then
    raise exception 'Completion date missing';
  end if;
  perform public.finish_onboarding('abstinence', current_date, 7, 'America/New_York', true, 'A different pact');
  if (select count(*) from public.commitments where id = auth.uid()) <> 1 then raise exception 'Duplicate pact'; end if;
  if (select intention from public.commitments where id = auth.uid()) <> 'Keep my mornings'
     or (select goal from public.profiles where id = auth.uid()) <> 'reduction' then
    raise exception 'Duplicate onboarding changed the pact';
  end if;
  begin
    perform public.finish_onboarding('reduction', current_date, 4, 'America/New_York', false, repeat('x', 281));
    raise exception 'Long intention accepted';
  exception when raise_exception then
    if sqlerrm = 'Long intention accepted' then raise; end if;
  end;
  begin
    perform public.finish_onboarding('reduction', current_date, 4, 'America/New_York', false, 'Keep my mornings', 'neon');
    raise exception 'Invalid sanctuary accepted';
  exception when raise_exception then
    if sqlerrm = 'Invalid sanctuary accepted' then raise; end if;
  end;
end $$;
do $$
declare d date := (now() at time zone 'America/New_York')::date; a uuid := gen_random_uuid(); s jsonb;
begin
 perform public.practice_save('walk',d,a);
 perform public.practice_save('walk',d,a);
 perform public.practice_save('walk',d,gen_random_uuid());
 perform public.practice_save('checkin',d,gen_random_uuid(),'Private note','aligned');
 perform public.practice_save('journal',d-1,gen_random_uuid(),'Yesterday','setback');
 s := public.practice_state();
 if (s->>'coins')::int<>15 or (s->>'progress')::int<>2 or (s->>'streak')::int<>1 or (s->>'goalDays')::int<>1 then raise exception 'Unexpected state %',s; end if;
 begin
  perform public.practice_save('walk',d-1,gen_random_uuid()); raise exception 'Backdating accepted' using errcode='22000';
 exception when raise_exception then null; end;
 begin
  perform public.practice_save('custom',d,gen_random_uuid()); raise exception 'Unknown task accepted' using errcode='22000';
 exception when raise_exception then null; end;
end $$;
-- Calendar-day streaks: tasks do not count, a gap is not a relapse, a relapse keeps the personal best.
select set_config('pact.today', ((now() at time zone 'America/New_York')::date)::text, true);
reset role;
update public.daily_entries set outcome = 'unknown'
 where owner = 'b07abf11-9a61-4e46-9089-633039710001' and day = current_setting('pact.today')::date - 1;
insert into public.activity_completions(owner, day, activity, coins, request_id)
select 'b07abf11-9a61-4e46-9089-633039710001', current_setting('pact.today')::date - g, 'checkin', 10, gen_random_uuid()
from generate_series(1, 6) g;
set local role authenticated;
select set_config('request.jwt.claim.sub','b07abf11-9a61-4e46-9089-633039710001',true);
do $$
declare s jsonb; d date := current_setting('pact.today')::date; expected int;
begin
  s := public.practice_state();
  if (s->>'today')::date <> d then raise exception 'Account day mismatch %', s->>'today'; end if;
  if (s->>'streak')::int <> 7 or (s->>'longest')::int <> 7 or (s->>'milestone')::int <> 14 or (s->>'remaining')::int <> 7 then
    raise exception 'Seven-day boundary %', s; end if;
  select count(*)::int into expected from public.activity_completions c
   where c.owner = 'b07abf11-9a61-4e46-9089-633039710001' and c.activity = 'checkin'
     and c.day between greatest((select start_day from public.profiles where id = 'b07abf11-9a61-4e46-9089-633039710001'), d - 29) and d
     and not exists (select 1 from public.daily_entries e where e.owner = c.owner and e.day = c.day and e.outcome = 'setback');
  if (s->>'confirmed')::int <> expected or (s->>'window')::int < 7 then raise exception 'Consistency % expected %', s, expected; end if;
  if (s->>'reported')::int <> (s->>'confirmed')::int then raise exception 'Open days counted as reported %', s; end if;
  if (s->>'tasksCompleted')::int <> 0 then raise exception 'Non-task counted as a daily task %', s; end if;
end $$;
reset role;
delete from public.activity_completions
 where owner = 'b07abf11-9a61-4e46-9089-633039710001' and day = current_setting('pact.today')::date - 3 and activity = 'checkin';
set local role authenticated;
select set_config('request.jwt.claim.sub','b07abf11-9a61-4e46-9089-633039710001',true);
do $$
declare s jsonb; d date := current_setting('pact.today')::date;
begin
  s := public.practice_state();
  if (s->>'streak')::int <> 3 or (s->>'longest')::int <> 3 or (s->>'milestone')::int <> 7 or (s->>'remaining')::int <> 4 then
    raise exception 'Gap should break the run %', s; end if;
  if exists (select 1 from public.daily_entries where owner = 'b07abf11-9a61-4e46-9089-633039710001' and day = d - 3 and outcome = 'setback') then
    raise exception 'Missed check-in stored as a relapse'; end if;
end $$;
reset role;
update public.daily_entries set outcome = 'setback'
 where owner = 'b07abf11-9a61-4e46-9089-633039710001' and day = current_setting('pact.today')::date - 1;
set local role authenticated;
select set_config('request.jwt.claim.sub','b07abf11-9a61-4e46-9089-633039710001',true);
do $$
declare s jsonb; d date := current_setting('pact.today')::date;
begin
  perform public.practice_save('checkin', d, gen_random_uuid(), 'Private note', 'aligned');
  if (select count(*) from public.activity_completions where owner = 'b07abf11-9a61-4e46-9089-633039710001' and day = d and activity = 'checkin') <> 1 then
    raise exception 'Duplicate check-in'; end if;
  s := public.practice_state();
  if (s->>'streak')::int <> 1 or (s->>'longest')::int <> 3 then raise exception 'Relapse should end the current streak only %', s; end if;
  perform public.practice_save('journal', d, gen_random_uuid(), 'Private note', 'setback');
  if (select count(*) from public.daily_entries where owner = 'b07abf11-9a61-4e46-9089-633039710001' and day = d) <> 1 then
    raise exception 'Duplicate daily record'; end if;
  s := public.practice_state();
  if (s->>'streak')::int <> 0 or (s->>'longest')::int <> 3 or (s->>'milestone')::int <> 7 or (s->>'remaining')::int <> 7 then
    raise exception 'Personal best not preserved %', s; end if;
  if (s->'todayEntry'->>'outcome') <> 'setback' then raise exception 'Today was not recorded as a relapse'; end if;
  begin
    perform public.practice_save('journal', d + 1, gen_random_uuid(), 'later', 'aligned');
    raise exception 'Future day accepted';
  exception when raise_exception then
    if sqlerrm = 'Future day accepted' then raise; end if;
  end;
  begin
    perform public.practice_save('checkin', d + 1, gen_random_uuid(), '', 'aligned');
    raise exception 'Future check-in accepted';
  exception when raise_exception then
    if sqlerrm = 'Future check-in accepted' then raise; end if;
  end;
  perform public.set_motivation('I want my time back');
  s := public.practice_state();
  if s->>'motivation' <> 'I want my time back' then raise exception 'Motivation not saved %', s->>'motivation'; end if;
  begin
    perform public.set_motivation(repeat('a', 401));
    raise exception 'Long reason accepted';
  exception when raise_exception then
    if sqlerrm = 'Long reason accepted' then raise; end if;
  end;
  begin
    perform public.set_partner('NOFRIEND0001');
    raise exception 'Unknown partner accepted';
  exception when raise_exception then
    if sqlerrm = 'Unknown partner accepted' then raise; end if;
  end;
  perform public.set_partner('');
  s := public.practice_state();
  if s->'partner' <> 'null'::jsonb or s->>'motivation' <> 'I want my time back' then raise exception 'Partner or reason changed %', s; end if;
  begin
    update public.profiles set goal = 'abstinence' where id = auth.uid();
    raise exception 'Goal update allowed';
  exception when insufficient_privilege then null;
  end;
  update public.profiles set motivation = 'direct' where id = auth.uid();
  if (public.practice_state()->>'motivation') <> 'direct' then raise exception 'Own motivation update failed'; end if;
  update public.profiles set display_name = 'Amina', remind_checkin = true, remind_tasks = false, remind_minutes = 480, sanctuary_theme = 'summit' where id = auth.uid();
  if not found then raise exception 'Profile settings update missed'; end if;
  if not exists (
    select 1 from public.profiles
    where id = auth.uid() and display_name = 'Amina' and remind_checkin and not remind_tasks and remind_minutes = 480 and sanctuary_theme = 'summit'
  ) then raise exception 'Profile settings did not persist'; end if;
  begin
    update public.profiles set sanctuary_theme = 'neon' where id = auth.uid();
    raise exception 'Invalid sanctuary stored';
  exception when check_violation then null;
  end;
  begin
    update public.profiles set display_name = repeat('n', 41) where id = auth.uid();
    raise exception 'Long name accepted';
  exception when check_violation then null;
  end;
end $$;
select set_config('request.jwt.claim.sub','b07abf11-9a61-4e46-9089-633039710002',true);
do $$ begin
 update public.profiles set motivation = 'stolen', display_name = 'stolen', sanctuary_theme = 'garden' where id = 'b07abf11-9a61-4e46-9089-633039710001';
 if found then raise exception 'Cross-account profile write'; end if;
 if exists(select from public.daily_entries) or exists(select from public.activity_completions) then raise exception 'Private activity visible'; end if;
 if exists(select from public.profiles where display_name = 'Amina') then raise exception 'Private profile visible'; end if;
end $$;
reset role;
do $$ begin
 if (select motivation from public.profiles where id = 'b07abf11-9a61-4e46-9089-633039710001') = 'stolen'
    or (select display_name from public.profiles where id = 'b07abf11-9a61-4e46-9089-633039710001') = 'stolen'
    or (select sanctuary_theme from public.profiles where id = 'b07abf11-9a61-4e46-9089-633039710001') <> 'summit' then
   raise exception 'Cross-account profile write';
 end if;
end $$;
rollback;
