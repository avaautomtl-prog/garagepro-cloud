-- Secure self-service employee time clock.
alter table public.time_entries add column if not exists user_id uuid references auth.users(id) on delete set null;
alter table public.time_entries add column if not exists note text;

drop policy if exists time_entries_employee_select on public.time_entries;
create policy time_entries_employee_select on public.time_entries
for select to authenticated
using (
  user_id = (select auth.uid())
  or private.garage_user_has_role(org_id, array['owner','admin','manager']::text[])
);
drop policy if exists time_entries_employee_insert on public.time_entries;
create policy time_entries_employee_insert on public.time_entries
for insert to authenticated
with check (
  user_id = (select auth.uid())
  and exists (
    select 1 from public.employee_user_links l
    where l.org_id = time_entries.org_id
      and l.employee_id = time_entries.employee_id
      and l.user_id = (select auth.uid())
  )
);
drop policy if exists time_entries_employee_update on public.time_entries;
create policy time_entries_employee_update on public.time_entries
for update to authenticated
using (user_id = (select auth.uid()) and clock_out is null)
with check (
  user_id = (select auth.uid())
  and exists (
    select 1 from public.employee_user_links l
    where l.org_id = time_entries.org_id
      and l.employee_id = time_entries.employee_id
      and l.user_id = (select auth.uid())
  )
);
create unique index if not exists time_entries_one_open_per_user_idx
  on public.time_entries(org_id,user_id) where user_id is not null and clock_out is null;

drop policy if exists employees_employee_select on public.employees;
create policy employees_employee_select on public.employees
for select to authenticated
using (
  private.garage_user_has_role(org_id, array['owner','admin','manager']::text[])
  or exists (
    select 1 from public.employee_user_links l
    where l.org_id = employees.org_id
      and l.employee_id = employees.id
      and l.user_id = (select auth.uid())
  )
);

create or replace function private.guard_employee_time_entry_update()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if old.user_id = auth.uid()
     and not private.garage_user_has_role(old.org_id, array['owner','admin','manager']::text[]) then
    if new.user_id is distinct from old.user_id
       or new.employee_id is distinct from old.employee_id
       or new.clock_in is distinct from old.clock_in
       or new.note is distinct from old.note
       or new.record is distinct from old.record
       or old.clock_out is not null
       or new.clock_out is null then
      raise exception 'Employees may only clock out their own open time entry.';
    end if;
  end if;
  return new;
end;
$$;
drop trigger if exists guard_employee_time_entry_update on public.time_entries;
create trigger guard_employee_time_entry_update
before update on public.time_entries
for each row execute function private.guard_employee_time_entry_update();
