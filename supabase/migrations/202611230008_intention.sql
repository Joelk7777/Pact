-- The private onboarding reflection lives on the existing commitment row.
alter table public.commitments
  add column intention text not null default ''
  check (char_length(intention) <= 280 and intention = btrim(intention));

drop function public.finish_onboarding(text, date, integer, text, boolean);

create function public.finish_onboarding(
  goal text,
  start_day date,
  weekly_target integer,
  reward_zone text,
  signed boolean,
  intention text default ''
) returns void language plpgsql security definer set search_path = '' as $$
declare
  uid uuid := auth.uid();
  clean text := btrim(coalesce(intention, ''));
begin
  if uid is null or not exists(select 1 from pg_catalog.pg_timezone_names where name = reward_zone) then
    raise exception 'Invalid account or zone';
  end if;
  if start_day > (now() at time zone reward_zone)::date then raise exception 'Invalid start date'; end if;
  if char_length(clean) > 280 then raise exception 'Invalid intention'; end if;
  insert into public.profiles (id, goal, start_day, weekly_target, reward_zone)
  values (uid, goal, start_day, weekly_target, reward_zone)
  on conflict do nothing;
  insert into public.commitments (id, signature_path, intention)
  values (uid, case when signed then uid::text || '/commitment.png' end, clean)
  on conflict do nothing;
end $$;

revoke all on function public.finish_onboarding(text, date, integer, text, boolean, text) from public, anon;
grant execute on function public.finish_onboarding(text, date, integer, text, boolean, text) to authenticated;

notify pgrst, 'reload schema';
