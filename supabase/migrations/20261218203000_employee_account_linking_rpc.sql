create or replace function public.list_garage_members_detailed(p_org_id uuid)
returns table(user_id uuid,email text,role text,created_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $function$
declare v_uid uuid := auth.uid();
begin
  if v_uid is null or not exists (
    select 1 from public.garage_members
    where org_id = p_org_id and user_id = v_uid
      and role in ('owner','admin','manager')
  ) then
    raise exception 'Garage manager access required';
  end if;
  return query
  select m.user_id,u.email::text,m.role,m.created_at
  from public.garage_members m
  join auth.users u on u.id=m.user_id
  where m.org_id=p_org_id
  order by m.created_at;
end
$function$;
revoke all on function public.list_garage_members_detailed(uuid) from public,anon;
grant execute on function public.list_garage_members_detailed(uuid) to authenticated;
