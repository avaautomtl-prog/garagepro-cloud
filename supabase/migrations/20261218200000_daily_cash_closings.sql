create table if not exists public.cash_closings (
  org_id uuid not null references public.garage_orgs(id) on delete cascade,
  id text not null,
  business_date date not null,
  closed_by uuid not null default auth.uid() references auth.users(id),
  tender_totals jsonb not null default '{}'::jsonb,
  payment_count integer not null default 0 check (payment_count >= 0),
  total_collected numeric(12,2) not null default 0,
  cash_expected numeric(12,2) not null default 0,
  cash_counted numeric(12,2) not null default 0,
  cash_variance numeric(12,2) not null default 0,
  note text,
  closed_at timestamptz not null default now(),
  primary key (org_id,id),
  unique (org_id,business_date)
);
alter table public.cash_closings enable row level security;
revoke all on public.cash_closings from public, anon;
revoke update, delete on public.cash_closings from authenticated;
grant select, insert on public.cash_closings to authenticated;
drop policy if exists cash_closings_select_member on public.cash_closings;
create policy cash_closings_select_member on public.cash_closings
for select to authenticated
using (private.garage_user_has_role(org_id, null::text[]));
drop policy if exists cash_closings_insert_manager on public.cash_closings;
create policy cash_closings_insert_manager on public.cash_closings
for insert to authenticated
with check (
  closed_by = auth.uid()
  and private.garage_user_has_role(org_id, array['owner','admin','manager']::text[])
  and length(coalesce(note,'')) <= 1000
);
create index if not exists cash_closings_date_idx on public.cash_closings(org_id,business_date desc);
