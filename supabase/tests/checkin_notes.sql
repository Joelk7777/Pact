-- Isolated fixtures; all changes roll back.
begin;
insert into auth.users(id) values ('b07abf11-9a61-4e46-9089-633039719901'), ('b07abf11-9a61-4e46-9089-633039719902');
set local role authenticated;
select set_config('request.jwt.claim.sub', 'b07abf11-9a61-4e46-9089-633039719901', true);
select public.finish_onboarding('abstinence', current_date, 7, 'America/New_York', false, 'A day at a time');
do $$
declare d date := (now() at time zone 'America/New_York')::date; s jsonb; key uuid := gen_random_uuid();
begin
  perform public.save_day_note(d, 'Keep this note');
  perform public.daily_checkin(d, true, 'A quiet victory', key);
  perform public.daily_checkin(d, true, 'Duplicate', key);
  perform public.daily_checkin(d, false, 'Different device', gen_random_uuid());
  if not public.confirm_daily_checkin(d, false, 'Retry from another device', gen_random_uuid()) then raise exception 'Retry returned conflicting response'; end if;
  s := public.practice_state();
  if (s->>'coins')::int <> 10 or (s->>'progress')::int <> 1 then raise exception 'Duplicate reward'; end if;
  if s->'todayEntry'->>'note' <> 'Keep this note' or s->'todayEntry'->>'reflection' <> 'A quiet victory' or s->'todayEntry'->>'outcome' <> 'aligned' then raise exception 'Check-in overwrote data'; end if;
  perform public.save_day_note(d, '');
  s := public.practice_state();
  if s->'todayEntry'->>'reflection' <> 'A quiet victory' or (s->>'streak')::int <> 1 then raise exception 'Note deletion changed history'; end if;
  begin
    perform public.daily_checkin(d - 1, true, '', gen_random_uuid());
    raise exception 'Backdated check-in accepted' using errcode = '22000';
  exception when raise_exception then null; end;
  begin
    perform public.save_day_note(d, repeat('x', 4001));
    raise exception 'Oversize note accepted' using errcode = '22000';
  exception when raise_exception then null; end;
end $$;
select set_config('request.jwt.claim.sub', 'b07abf11-9a61-4e46-9089-633039719902', true);
select public.finish_onboarding('abstinence', current_date, 7, 'America/New_York', false, 'Keep going');
do $$
declare d date := (now() at time zone 'America/New_York')::date; s jsonb;
begin
  if exists(select 1 from public.daily_entries where owner <> auth.uid()) then raise exception 'Private history leaked'; end if;
  perform public.daily_checkin(d, false, 'Tomorrow is a new day', gen_random_uuid());
  perform public.save_day_note(d, 'A separate note');
  perform public.save_day_note(d, '');
  s := public.practice_state();
  if s->'todayEntry'->>'outcome' <> 'setback' or s->'todayEntry'->>'reflection' <> 'Tomorrow is a new day' or (s->>'coins')::int <> 0 then raise exception 'Setback history changed'; end if;
end $$;
rollback;
