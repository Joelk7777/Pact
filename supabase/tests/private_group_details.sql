begin;
insert into auth.users(id) values ('b07abf11-9a61-4e46-9089-633039719921'),('b07abf11-9a61-4e46-9089-633039719922');
set local role authenticated;
select set_config('request.jwt.claim.sub','b07abf11-9a61-4e46-9089-633039719921',true);
select public.finish_onboarding('abstinence', current_date, 7, 'UTC', false, 'One day');
select set_config('pact.test_group',public.create_private_group('Quiet mornings','A small private circle','leaf')::text,true);
select set_config('pact.test_invite',public.pact_social('invite',current_setting('pact.test_group'))->>'result',true);
select set_config('request.jwt.claim.sub','b07abf11-9a61-4e46-9089-633039719922',true);
select public.finish_onboarding('abstinence', current_date, 7, 'UTC', false, 'One day');
do $$
declare g uuid := current_setting('pact.test_group')::uuid; info jsonb;
begin
  if jsonb_array_length(public.pact_inbox()->'rooms')<>0 then raise exception 'Private group leaked into discovery'; end if;
  begin
    perform public.private_group_details(g);
    raise exception 'Nonmember could read group' using errcode='22000';
  exception when raise_exception then null; end;
  info := public.private_group_details(invite_code => current_setting('pact.test_invite'));
  if info->>'description'<>'A small private circle' or info->>'icon'<>'leaf' or jsonb_array_length(info->'people')<>0 then raise exception 'Invite preview unsafe'; end if;
  perform public.pact_social('join',current_setting('pact.test_invite'));
  info := public.private_group_details(g);
  if (info->>'count')::int<>2 or jsonb_array_length(info->'people')<>2 then raise exception 'Membership failed'; end if;
  begin
    perform public.pact_social('remove',g::text,'anything');
    raise exception 'Nonowner removed member' using errcode='22000';
  exception when raise_exception then null; end;
end $$;
rollback;
