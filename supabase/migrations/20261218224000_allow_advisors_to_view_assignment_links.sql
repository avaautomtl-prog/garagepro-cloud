drop policy if exists employee_user_links_select on public.employee_user_links;
create policy employee_user_links_select on public.employee_user_links
for select to authenticated
using (
  user_id = (select auth.uid())
  or private.garage_user_has_role(org_id, array['owner','admin','manager','service_advisor']::text[])
);