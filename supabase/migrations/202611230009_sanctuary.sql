-- The chosen Sanctuary lives on the caller's existing profile row.
alter table public.profiles
  add column sanctuary_theme text not null default 'threshold'
  check (sanctuary_theme in ('threshold', 'summit', 'stillwater', 'garden'));

grant update (sanctuary_theme) on table public.profiles to authenticated;

drop function public.finish_onboarding(text, date, integer, text, boolean, text);

create function public.finish_onboarding(
  goal text,
  start_day date,
  weekly_target integer,
  reward_zone text,
  signed boolean,
  intention text default '',
  sanctuary text default 'threshold'
) returns void language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  clean text := btrim(coalesce(intention, ''));
  theme text := coalesce(sanctuary, 'threshold');
begin
  if uid is null or not exists(select 1 from pg_catalog.pg_timezone_names where name = reward_zone) then
    raise exception 'Invalid account or zone';
  end if;
  if start_day > (now() at time zone reward_zone)::date then raise exception 'Invalid start date'; end if;
  if char_length(clean) > 280 then raise exception 'Invalid intention'; end if;
  if theme not in ('threshold', 'summit', 'stillwater', 'garden') then raise exception 'Invalid sanctuary'; end if;
  insert into public.profiles (id, goal, start_day, weekly_target, reward_zone, sanctuary_theme)
  values (uid, goal, start_day, weekly_target, reward_zone, theme)
  on conflict do nothing;
  insert into public.commitments (id, signature_path, intention)
  values (uid, case when signed then uid::text || '/commitment.png' end, clean)
  on conflict do nothing;
end $$;

revoke all on function public.finish_onboarding(text, date, integer, text, boolean, text, text) from public, anon;
grant execute on function public.finish_onboarding(text, date, integer, text, boolean, text, text) to authenticated;

notify pgrst, 'reload schema';
