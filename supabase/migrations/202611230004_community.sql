alter table public.profiles add column pact_id text not null default upper(substr(replace(gen_random_uuid()::text,'-',''),1,12)) unique,
 add column social_window timestamptz, add column social_count int not null default 0;
create table public.friendships(id uuid primary key default gen_random_uuid(), sender uuid not null references public.profiles on delete cascade, recipient uuid not null references public.profiles on delete cascade, accepted boolean not null default false,check(sender<>recipient));
create unique index one_friend_pair on public.friendships(least(sender,recipient),greatest(sender,recipient));
create table public.user_blocks(id uuid primary key default gen_random_uuid(),owner uuid not null references public.profiles on delete cascade,peer uuid not null references public.profiles on delete cascade, unique(owner,peer), check(owner<>peer));
create table public.conversations(id uuid primary key default gen_random_uuid(), title text, owner uuid references public.profiles on delete cascade, pair text unique, invite_hash bytea unique, expires timestamptz,check((pair is null)=(title is not null)));
create table public.conversation_members(id uuid primary key default gen_random_uuid(),room uuid not null references public.conversations on delete cascade, person uuid not null references public.profiles on delete cascade, seen_at timestamptz, unique(room,person));
create index member_inbox on public.conversation_members(person,room);
create table public.messages(id uuid primary key default gen_random_uuid(),room uuid not null references public.conversations on delete cascade, author uuid not null references public.profiles on delete cascade, body text not null check(length(trim(body)) between 1 and 1600), sent_at timestamptz not null default clock_timestamp(), request_id uuid not null,unique(author,request_id));
create index message_history on public.messages(room,sent_at desc,id desc);
create table public.reports(id uuid primary key default gen_random_uuid(),reporter uuid references public.profiles on delete set null, peer uuid references public.profiles on delete set null, evidence text, reason text not null, created_at timestamptz not null default now(), reviewed boolean not null default false);
do $$ declare t text; begin foreach t in array array['friendships','user_blocks','conversations','conversation_members','messages','reports'] loop
 execute format('alter table public.%I enable row level security',t);
 execute format('revoke all on public.%I from public, anon, authenticated',t);
end loop; end $$;
grant select on public.messages to authenticated;
create schema if not exists pact_private;
revoke all on schema pact_private from public;
grant usage on schema pact_private to authenticated;
create function pact_private.messaging_enabled() returns boolean language sql stable as $$select false$$;
create function pact_private.blocked(a uuid,b uuid) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select from public.user_blocks where (owner=a and peer=b) or (owner=b and peer=a)) $$;
create function pact_private.member(r uuid,u uuid) returns boolean language sql stable security definer set search_path='' as $$
 select exists(select from public.conversation_members where room=r and person=u) $$;
revoke all on function pact_private.blocked(uuid,uuid),pact_private.member(uuid,uuid) from public;
create function pact_private.readable(r uuid,a uuid) returns boolean language sql stable security definer set search_path='' as $$
 select pact_private.member(r,auth.uid()) and not pact_private.blocked(a,auth.uid()) $$;
revoke all on function pact_private.readable(uuid,uuid) from public;
grant execute on function pact_private.readable(uuid,uuid) to authenticated;
create policy participant_messages on public.messages for select to authenticated using(pact_private.readable(room,author));
alter publication supabase_realtime add table public.messages;

create function public.pact_social(action text, target text default '', value text default '', token uuid default null)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); peer uuid; r uuid; cid uuid; code text; evidence text; k text; n int;
begin
 if u is null then raise exception 'Sign in required'; end if;
 update public.profiles set social_count=case when social_window>now()-interval '1 minute' then social_count+1 else 1 end,
 social_window=case when social_window>now()-interval '1 minute' then social_window else now() end where id=u returning social_count into strict n;
 if n>60 then return jsonb_build_object('error','Please wait a minute.'); end if;
 if action in ('lookup','request','accept','dm','block','report_user') then
  select id into peer from public.profiles where pact_id=upper(trim(target)) and id<>u;
  if peer is null or (action not in ('block','report_user') and pact_private.blocked(u,peer)) then return jsonb_build_object('error','No available Pact member with that ID.'); end if;
 end if;
 if action='lookup' then return jsonb_build_object('result',upper(trim(target)));
 elsif action='request' then insert into public.friendships(sender,recipient) values(u,peer) on conflict do nothing;
 elsif action='accept' then update public.friendships set accepted=true where sender=peer and recipient=u;
 elsif action='block' then insert into public.user_blocks(owner,peer) values(u,peer) on conflict do nothing; delete from public.friendships where (sender=u and recipient=peer) or (sender=peer and recipient=u);
 elsif action='dm' then
  if not exists(select from public.friendships where accepted and ((sender=u and recipient=peer) or (sender=peer and recipient=u))) then raise exception 'Friends only'; end if;
  k:=least(u,peer)::text||':'||greatest(u,peer)::text;
  insert into public.conversations(pair) values(k) on conflict(pair) do update set pair=excluded.pair returning id into r;
  insert into public.conversation_members(room,person) values(r,u),(r,peer) on conflict do nothing;
 elsif action='create' then
  if length(trim(value)) not between 1 and 60 then raise exception 'Invalid group name'; end if;
  insert into public.conversations(owner,title) values(u,trim(value)) returning id into r;
  insert into public.conversation_members(room,person) values(r,u);
 elsif action in ('invite','revoke','remove') then
  r:=target::uuid;
  if not exists(select from public.conversations where id=r and owner=u) then raise exception 'Owner only'; end if;
  if action='remove' then delete from public.conversation_members where room=r and person<>u and person=(select id from public.profiles where pact_id=upper(trim(value)));
  else
   if action='invite' then code:=replace(gen_random_uuid()::text,'-',''); end if;
   update public.conversations set invite_hash=sha256(convert_to(code,'UTF8')),expires=now()+interval '1 day' where id=r;
  end if;
 elsif action='join' then
  select id into r from public.conversations where invite_hash=sha256(convert_to(trim(target),'UTF8')) and expires>now() and not pact_private.blocked(owner,u);
  if r is null then return jsonb_build_object('error','Invite unavailable or expired.'); end if;
  insert into public.conversation_members(room,person) values(r,u) on conflict do nothing;
 elsif action in ('read','send','report_message') then
  r:=target::uuid;
  if not pact_private.member(r,u) then raise exception 'Members only'; end if;
  if action='read' then update public.conversation_members set seen_at=now() where room=r and person=u;
  elsif action='send' then
   if not pact_private.messaging_enabled() then raise exception 'Messaging is paused'; end if;
   if exists(select from public.conversations c join public.conversation_members m on m.room=c.id where c.id=r and c.pair is not null and pact_private.blocked(u,m.person)) then raise exception 'Conversation unavailable'; end if;
   insert into public.messages(room,author,body,request_id) values(r,u,trim(value),token) on conflict(author,request_id) do nothing;
  else
   select author,body into strict peer,evidence from public.messages where id=token and room=r and author<>u and not pact_private.blocked(u,author);
  end if;
 elsif action<>'report_user' then raise exception 'Unknown action'; end if;
 if action in ('report_message','report_user') then
  if length(trim(value)) not between 1 and 500 then raise exception 'Reason required'; end if;
  insert into public.reports(reporter,peer,evidence,reason) values(u,peer,evidence,value);
 end if;
 return jsonb_build_object('room',r,'result',code);
end $$;

create function public.pact_inbox() returns jsonb language sql stable security definer set search_path='' as $$
select jsonb_build_object('identity',p.pact_id,'enabled',pact_private.messaging_enabled(),
'people',coalesce((select jsonb_agg(jsonb_build_object('id',q.pact_id,'state',case when f.accepted then 'friend' when f.recipient=p.id then 'incoming' else 'sent' end) order by q.pact_id)
 from public.friendships f join public.profiles q on q.id=case when f.sender=p.id then f.recipient else f.sender end where p.id in(f.sender,f.recipient)),'[]'),
'rooms',coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'title',coalesce(c.title,dm.pact_id),'group',c.title is not null,'owner',coalesce(c.owner=p.id,false),'preview',last.body,'time',last.sent_at,'unread',coalesce(last.author<>p.id and last.sent_at>coalesce(m.seen_at,'-infinity'),false)) order by last.sent_at desc nulls last)
 from public.conversation_members m join public.conversations c on c.id=m.room
 left join lateral(select q.pact_id,q.id from public.conversation_members other join public.profiles q on q.id=other.person where other.room=c.id and other.person<>p.id and c.pair is not null limit 1) dm on true
 left join lateral(select * from public.messages msg where msg.room=c.id and not pact_private.blocked(p.id,msg.author) order by sent_at desc,id desc limit 1) last on true
 where m.person=p.id and (c.pair is null or (dm.id is not null and not pact_private.blocked(p.id,dm.id)))),'[]'))
 from public.profiles p where p.id=auth.uid() $$;
create function public.pact_history(room_id uuid,before_id uuid default null) returns jsonb language sql stable security definer set search_path='' as $$
select coalesce(jsonb_agg(to_jsonb(item) order by item.time,item.id),'[]') from (
 select m.id,p.pact_id author,m.body,m.sent_at time,m.author=auth.uid() mine from public.messages m join public.profiles p on p.id=m.author
 where m.room=room_id and pact_private.readable(room_id,m.author) and (before_id is null or (m.sent_at,m.id)<(select sent_at,id from public.messages where id=before_id and room=room_id))
 order by m.sent_at desc,m.id desc limit 40) item $$;
revoke all on function public.pact_social(text,text,text,uuid),public.pact_inbox(),public.pact_history(uuid,uuid) from public,anon;
grant execute on function public.pact_social(text,text,text,uuid),public.pact_inbox(),public.pact_history(uuid,uuid) to authenticated;
