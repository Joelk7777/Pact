alter function pact_private.messaging_enabled() set search_path='';

-- Membership removal invalidates old links. A departing DM participant closes the room.
create function pact_private.member_departed() returns trigger
language plpgsql security definer set search_path='' as $$
begin
 delete from public.conversations where id=old.room and pair is not null;
 update public.conversations set invite_hash=null, expires=null
 where id=old.room and invite_hash is not null;
 return null;
end $$;
revoke all on function pact_private.member_departed() from public,anon,authenticated;
create trigger member_departed after delete on public.conversation_members
for each row execute function pact_private.member_departed();
