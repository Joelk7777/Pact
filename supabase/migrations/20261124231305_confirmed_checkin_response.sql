-- Return the confirmed response on retries, including a response saved on another device.
create function public.confirm_daily_checkin(entry_day date, kept boolean, reflection text, request_key uuid)
returns boolean language plpgsql security invoker set search_path='' as $$
begin
  perform public.daily_checkin(entry_day, kept, reflection, request_key);
  return (select e.outcome = 'aligned' from public.daily_entries e where e.owner=auth.uid() and e.day=entry_day);
end $$;
revoke all on function public.confirm_daily_checkin(date,boolean,text,uuid) from public, anon;
grant execute on function public.confirm_daily_checkin(date,boolean,text,uuid) to authenticated;
