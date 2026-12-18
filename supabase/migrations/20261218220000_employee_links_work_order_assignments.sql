-- Normalized employee account links and work-order assignments.
-- Additive foundation only: work_orders RLS is intentionally not narrowed until
-- the app can redact financial fields from work_orders.record and filter sync safely.

create table if not exists public.employee_user_links (
  org_id uuid not null references public.garage_orgs(id) on delete cascade,
  employee_id text not null,
  user_id uuid not null references auth.users(id) on delete cascade,
  linked_by uuid not null default auth.uid() references auth.users(id),
  linked_at timestamptz not null default now(),
  primary key (org_id, employee_id),
  unique (org_id, user_id),
  constraint employee_user_links_employee_fk
    foreign key (org_id, employee_id)
    references public.employees(org_id, id) on delete cascade
);
alter table public.employee_user_links enable row level security;
revoke all on public.employee_user_links from public, anon;
grant select, insert, update, delete on public.employee_user_links to authenticated;
drop policy if exists employee_user_links_select on public.employee_user_links;
create policy employee_user_links_select on public.employee_user_links
for select to authenticated
using (
  user_id = (select auth.uid())
  or private.garage_user_has_role(org_id, array['owner','admin','manager']::text[])
);
drop policy if exists employee_user_links_manager_insert on public.employee_user_links;
create policy employee_user_links_manager_insert on public.employee_user_links
for insert to authenticated
with check (
  linked_by = (select auth.uid())
  and private.garage_user_has_role(org_id, array['owner','admin','manager']::text[])
);
drop policy if exists employee_user_links_manager_update on public.employee_user_links;
create policy employee_user_links_manager_update on public.employee_user_links
for update to authenticated
using (private.garage_user_has_role(org_id, array['owner','admin','manager']::text[]))
with check (private.garage_user_has_role(org_id, array['owner','admin','manager']::text[]));
drop policy if exists employee_user_links_manager_delete on public.employee_user_links;
create policy employee_user_links_manager_delete on public.employee_user_links
for delete to authenticated
using (private.garage_user_has_role(org_id, array['owner','admin','manager']::text[]));

create table if not exists public.work_order_assignments (
  org_id uuid not null references public.garage_orgs(id) on delete cascade,
  work_order_id text not null,
  assigned_user_id uuid not null,
  assigned_by uuid not null default auth.uid() references auth.users(id),
  assigned_at timestamptz not null default now(),
  primary key (org_id, work_order_id),
  constraint work_order_assignments_order_fk
    foreign key (org_id, work_order_id)
    references public.work_orders(org_id, id) on delete cascade,
  constraint work_order_assignments_employee_link_fk
    foreign key (org_id, assigned_user_id)
    references public.employee_user_links(org_id, user_id) on delete cascade
);
create index if not exists work_order_assignments_user_idx
  on public.work_order_assignments(org_id, assigned_user_id);
alter table public.work_order_assignments enable row level security;
revoke all on public.work_order_assignments from public, anon;
grant select, insert, update, delete on public.work_order_assignments to authenticated;
drop policy if exists work_order_assignments_select on public.work_order_assignments;
create policy work_order_assignments_select on public.work_order_assignments
for select to authenticated
using (
  assigned_user_id = (select auth.uid())
  or private.garage_user_has_role(org_id, array['owner','admin','manager','service_advisor']::text[])
);
drop policy if exists work_order_assignments_manager_insert on public.work_order_assignments;
create policy work_order_assignments_manager_insert on public.work_order_assignments
for insert to authenticated
with check (
  assigned_by = (select auth.uid())
  and private.garage_user_has_role(org_id, array['owner','admin','manager','service_advisor']::text[])
);
drop policy if exists work_order_assignments_manager_update on public.work_order_assignments;
create policy work_order_assignments_manager_update on public.work_order_assignments
for update to authenticated
using (private.garage_user_has_role(org_id, array['owner','admin','manager','service_advisor']::text[]))
with check (private.garage_user_has_role(org_id, array['owner','admin','manager','service_advisor']::text[]));
drop policy if exists work_order_assignments_manager_delete on public.work_order_assignments;
create policy work_order_assignments_manager_delete on public.work_order_assignments
for delete to authenticated
using (private.garage_user_has_role(org_id, array['owner','admin','manager','service_advisor']::text[]));
