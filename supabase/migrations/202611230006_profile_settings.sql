-- Name, motivation, and reminder choices can be updated only on the caller's row.
-- Goal, partner, and pact id stay on their existing RPCs.
alter table public.profiles
  add column display_name text not null default '' check (char_length(display_name) <= 40 and display_name = btrim(display_name) and display_name !~ '[[:cntrl:]]'),
  add column motivation text not null default '' check (char_length(motivation) <= 400 and motivation = btrim(motivation)),
  add column remind_checkin boolean not null default false,
  add column remind_tasks boolean not null default false,
  add column remind_minutes smallint not null default 1200 check (remind_minutes between 0 and 1439);

revoke update on table public.profiles from public, anon, authenticated;
grant update (display_name, motivation, remind_checkin, remind_tasks, remind_minutes) on table public.profiles to authenticated;
create policy own_profile_update on public.profiles for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

create or replace function public.finish_onboarding(goal text, start_day date, weekly_target integer, reward_zone text, signed boolean)
returns void language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid();
begin
  if uid is null or not exists(select 1 from pg_catalog.pg_timezone_names where name = reward_zone) then raise exception 'Invalid account or zone'; end if;
  if start_day > (now() at time zone reward_zone)::date then raise exception 'Invalid start date'; end if;
  insert into public.profiles (id, goal, start_day, weekly_target, reward_zone)
  values (uid, goal, start_day, weekly_target, reward_zone)
  on conflict do nothing;
  insert into public.commitments (id, signature_path) values (uid, case when signed then uid::text || '/commitment.png' end) on conflict do nothing;
end $$;

notify pgrst, 'reload schema';
