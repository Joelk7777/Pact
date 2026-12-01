-- All conversations remain private. Metadata never enables discovery or messaging.
alter table public.conversations
  add column description text not null default '' check(char_length(description) <= 180),
  add column icon text not null default 'person.2.fill' check(icon in ('person.2.fill','leaf','mountain.2','moon','sun.max','heart'));

create function public.create_private_group(group_name text, group_description text, group_icon text)
returns uuid language plpgsql security definer set search_path='' as $$
declare response jsonb; r uuid;
begin
  if auth.uid() is null then raise exception 'Sign in required'; end if;
  if group_description is null or char_length(group_description)>180 or group_icon is null
     or group_icon not in ('person.2.fill','leaf','mountain.2','moon','sun.max','heart') then raise exception 'Invalid group'; end if;
  response := public.pact_social('create', '', group_name);
  if response->>'error' is not null then raise exception 'Please wait a minute'; end if;
  r := (response->>'room')::uuid;
  update public.conversations set description=btrim(group_description), icon=group_icon where id=r and owner=auth.uid();
  return r;
end $$;

-- An invite grants a preview only while valid. Full member identities require membership.
create function public.private_group_details(room_id uuid default null, invite_code text default null)
returns jsonb language plpgsql stable security definer set search_path='' as $$
declare c public.conversations; member boolean;
begin
  if auth.uid() is null then raise exception 'Sign in required'; end if;
  if room_id is not null then
    select * into c from public.conversations where id=room_id and pair is null and pact_private.member(id, auth.uid());
  elsif invite_code is not null then
    select * into c from public.conversations where pair is null and expires>now()
      and invite_hash=sha256(convert_to(btrim(invite_code),'UTF8')) and not pact_private.blocked(owner, auth.uid());
  end if;
  if c.id is null then raise exception 'Group unavailable or invite expired'; end if;
  member := pact_private.member(c.id,auth.uid());
  return jsonb_build_object('id', c.id, 'title', c.title, 'description', c.description, 'icon', c.icon,
    'count', (select count(*) from public.conversation_members where room=c.id),
    'people', case when member then (select coalesce(jsonb_agg(p.pact_id order by p.pact_id),'[]') from public.conversation_members m join public.profiles p on p.id=m.person where m.room=c.id) else '[]'::jsonb end);
end $$;
revoke all on function public.create_private_group(text,text,text), public.private_group_details(uuid,text) from public, anon;
grant execute on function public.create_private_group(text,text,text), public.private_group_details(uuid,text) to authenticated;

create or replace function public.pact_inbox() returns jsonb language sql stable security definer set search_path='' as $$
select jsonb_build_object('identity',p.pact_id,'enabled',pact_private.messaging_enabled(),
'people',coalesce((select jsonb_agg(jsonb_build_object('id',q.pact_id,'state',case when f.accepted then 'friend' when f.recipient=p.id then 'incoming' else 'sent' end) order by q.pact_id)
 from public.friendships f join public.profiles q on q.id=case when f.sender=p.id then f.recipient else f.sender end where p.id in(f.sender,f.recipient)),'[]'),
'rooms',coalesce((select jsonb_agg(jsonb_build_object('id',c.id,'title',coalesce(c.title,dm.pact_id),'group',c.title is not null,'owner',coalesce(c.owner=p.id,false),'icon',c.icon,'description',c.description,'members',(select count(*) from public.conversation_members where room=c.id),'preview',last.body,'time',last.sent_at,'unread',coalesce(last.author<>p.id and last.sent_at>coalesce(m.seen_at,'-infinity'),false)) order by last.sent_at desc nulls last)
 from public.conversation_members m join public.conversations c on c.id=m.room
 left join lateral(select q.pact_id,q.id from public.conversation_members other join public.profiles q on q.id=other.person where other.room=c.id and other.person<>p.id and c.pair is not null limit 1) dm on true
 left join lateral(select * from public.messages msg where msg.room=c.id and not pact_private.blocked(p.id,msg.author) order by sent_at desc,id desc limit 1) last on true
 where m.person=p.id and (c.pair is null or (dm.id is not null and not pact_private.blocked(p.id,dm.id)))),'[]'))
 from public.profiles p where p.id=auth.uid() $$;
