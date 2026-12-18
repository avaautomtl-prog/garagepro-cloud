drop policy if exists payment_entries_member_select on public.payment_entries;
create policy payment_entries_finance_select
on public.payment_entries
for select
to authenticated
using (private.garage_user_has_role(org_id, array['owner','admin','manager','service_advisor']::text[]));

drop policy if exists cash_closings_select_member on public.cash_closings;
create policy cash_closings_manager_select
on public.cash_closings
for select
to authenticated
using (private.garage_user_has_role(org_id, array['owner','admin','manager']::text[]));
