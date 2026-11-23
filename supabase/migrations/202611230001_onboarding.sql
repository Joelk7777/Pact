create table public.profiles (
  id uuid primary key references auth.users on delete cascade,
  goal text not null check (goal in ('abstinence','reduction')),
  start_day date not null,
  weekly_target smallint not null check (weekly_target between 1 and 7),
  reward_zone text not null
);
create table public.commitments (
  id uuid primary key references public.profiles on delete cascade,
  version smallint not null default 1,
  signature_path text check (signature_path is null or signature_path = id::text || '/commitment.png'),
  completed_at timestamptz not null default now()
);
alter table public.profiles enable row level security;
alter table public.commitments enable row level security;
revoke all on public.profiles, public.commitments from public, anon, authenticated;
grant select on public.profiles, public.commitments to authenticated;
create policy own_profile on public.profiles for select to authenticated using (id = (select auth.uid()));
create policy own_commitment on public.commitments for select to authenticated using (id = (select auth.uid()));
insert into storage.buckets (id,name,public,file_size_limit,allowed_mime_types)
values ('signatures','signatures',false,1048576,array['image/png']);
create policy signature_read on storage.objects for select to authenticated using (bucket_id='signatures' and name=(select auth.uid())::text || '/commitment.png');
create policy signature_insert on storage.objects for insert to authenticated with check (bucket_id='signatures' and name=(select auth.uid())::text || '/commitment.png');
create policy signature_retry on storage.objects for update to authenticated using (bucket_id='signatures' and name=(select auth.uid())::text || '/commitment.png') with check (bucket_id='signatures' and name=(select auth.uid())::text || '/commitment.png');
create function public.finish_onboarding(goal text, start_day date, weekly_target integer, reward_zone text, signed boolean)
returns void language plpgsql security definer set search_path = '' as $$
declare uid uuid := auth.uid();
begin
  if uid is null or not exists(select 1 from pg_catalog.pg_timezone_names where name = reward_zone) then raise exception 'Invalid account or zone'; end if;
  if start_day > (now() at time zone reward_zone)::date then raise exception 'Invalid start date'; end if;
  insert into public.profiles values(uid,goal,start_day,weekly_target,reward_zone) on conflict do nothing;
  insert into public.commitments(id,signature_path) values(uid,case when signed then uid::text || '/commitment.png' end) on conflict do nothing;
end $$;
revoke all on function public.finish_onboarding(text,date,integer,text,boolean) from public,anon;
grant execute on function public.finish_onboarding(text,date,integer,text,boolean) to authenticated;
