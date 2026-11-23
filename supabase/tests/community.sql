begin;
insert into auth.users(id) values ('b07abf11-9a61-4e46-9089-633039710001'),('b07abf11-9a61-4e46-9089-633039710002'),('b07abf11-9a61-4e46-9089-633039710003');
insert into public.profiles(id,goal,start_day,weekly_target,reward_zone,pact_id)
select id,'abstinence',current_date,4,'UTC','TEST'||right(id::text,1) from auth.users where id in ('b07abf11-9a61-4e46-9089-633039710001','b07abf11-9a61-4e46-9089-633039710002','b07abf11-9a61-4e46-9089-633039710003');
set local role authenticated;
select set_config('request.jwt.claim.sub','b07abf11-9a61-4e46-9089-633039710001',true);
select public.pact_social('request','TEST2');
select set_config('request.jwt.claim.sub','b07abf11-9a61-4e46-9089-633039710002',true);
select public.pact_social('accept','TEST1');
select set_config('pact.test_dm',public.pact_social('dm','TEST1')->>'room',true);
do $$ begin
 begin perform public.pact_social('send',current_setting('pact.test_dm'),'paused',gen_random_uuid()); raise exception 'gate failed' using errcode='22000'; exception when raise_exception then if sqlerrm <> 'Messaging is paused' then raise; end if; end;
end $$;
reset role;
-- Only this transaction sees the test moderator gate.
create or replace function pact_private.messaging_enabled() returns boolean language sql stable as $$select true$$;
set local role authenticated;
do $$ declare dm text:=current_setting('pact.test_dm'); g text; invitation text; msg uuid:=gen_random_uuid();
begin
 perform public.pact_social('send',dm,'Hello',msg);
 perform public.pact_social('send',dm,'Hello',msg);
 if jsonb_array_length(public.pact_history(dm::uuid))<>1 then raise exception 'Send retry failed';end if;
 g:=public.pact_social('create','','Quiet mornings')->>'room';
 invitation:=public.pact_social('invite',g)->>'result';
 perform set_config('request.jwt.claim.sub','b07abf11-9a61-4e46-9089-633039710003',true);
 if public.pact_history(dm::uuid)<>'[]'::jsonb or exists(select from public.messages where room=dm::uuid) then raise exception 'Unauthorized history'; end if;
 perform public.pact_social('join',invitation);perform public.pact_social('send',g,'Group note',gen_random_uuid());
 perform set_config('request.jwt.claim.sub','b07abf11-9a61-4e46-9089-633039710002',true);
 perform public.pact_social('remove',g,'TEST3');perform public.pact_social('revoke',g);
 perform set_config('request.jwt.claim.sub','b07abf11-9a61-4e46-9089-633039710003',true);
 if public.pact_history(g::uuid)<>'[]'::jsonb or public.pact_social('join',invitation)->>'error' is null then raise exception 'Revocation failed';end if;
 perform set_config('request.jwt.claim.sub','b07abf11-9a61-4e46-9089-633039710001',true);
 perform public.pact_social('report_message',dm,'Review', (public.pact_history(dm::uuid)->0->>'id')::uuid);
 perform public.pact_social('block','TEST2');
 if public.pact_history(dm::uuid)<>'[]'::jsonb or jsonb_array_length(public.pact_inbox()->'rooms')<>0 then raise exception 'Blocked peer visible'; end if;
 for i in 1..60 loop perform public.pact_social('lookup','TEST3');end loop;
 if public.pact_social('lookup','TEST3')->>'error' is null then raise exception 'Throttle failed';end if;
end $$;
rollback;
