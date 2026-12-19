-- GaragePro Cloud: Quebec Law 25 privacy governance workspace.
-- Each garage remains responsible for its own compliance; these records support governance.
create table if not exists public.privacy_settings (
  org_id uuid primary key references public.garage_orgs(id) on delete cascade,
  officer_name text not null default '',
  officer_email text not null default '',
  officer_phone text not null default '',
  public_policy_url text not null default '',
  retention_schedule text not null default '',
  privacy_notice_version text not null default '1.0',
  updated_at timestamptz not null default now(),
  updated_by uuid references auth.users(id)
);

create table if not exists public.privacy_requests (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.garage_orgs(id) on delete cascade,
  request_type text not null check (request_type in ('access','correction','portability','deletion','complaint','other')),
  requester_name text not null,
  requester_email text not null,
  received_at timestamptz not null default now(),
  due_at timestamptz not null default (now() + interval '30 days'),
  status text not null default 'received' check (status in ('received','identity_verification','in_review','responded','completed','refused')),
  request_details text not null default '',
  response_summary text not null default '',
  completed_at timestamptz,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists privacy_requests_org_received_idx on public.privacy_requests(org_id, received_at desc);

create table if not exists public.privacy_incidents (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.garage_orgs(id) on delete cascade,
  occurred_at timestamptz,
  discovered_at timestamptz not null default now(),
  incident_description text not null,
  information_categories text[] not null default '{}',
  affected_people_count integer check (affected_people_count is null or affected_people_count >= 0),
  risk_assessment text not null default '',
  serious_injury_risk boolean not null default false,
  cai_notified_at timestamptz,
  people_notified_at timestamptz,
  containment_actions text not null default '',
  closed_at timestamptz,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists privacy_incidents_org_discovered_idx on public.privacy_incidents(org_id, discovered_at desc);

create table if not exists public.privacy_consent_records (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.garage_orgs(id) on delete cascade,
  person_name text not null,
  person_email text not null default '',
  purpose text not null,
  consent_text text not null,
  consent_status text not null check (consent_status in ('granted','withdrawn','refused')),
  collection_method text not null default 'written',
  obtained_at timestamptz not null default now(),
  withdrawn_at timestamptz,
  recorded_by uuid references auth.users(id),
  created_at timestamptz not null default now()
);
create index if not exists privacy_consents_org_obtained_idx on public.privacy_consent_records(org_id, obtained_at desc);

create table if not exists public.privacy_assessments (
  id uuid primary key default gen_random_uuid(),
  org_id uuid not null references public.garage_orgs(id) on delete cascade,
  project_name text not null,
  assessment_date date not null default current_date,
  purposes text not null default '',
  information_categories text not null default '',
  systems_and_providers text not null default '',
  outside_quebec boolean not null default false,
  safeguards text not null default '',
  risks_and_mitigations text not null default '',
  status text not null default 'draft' check (status in ('draft','in_review','approved','rejected')),
  reviewed_by uuid references auth.users(id),
  reviewed_at timestamptz,
  created_by uuid references auth.users(id),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);
create index if not exists privacy_assessments_org_date_idx on public.privacy_assessments(org_id, assessment_date desc);

alter table public.privacy_settings enable row level security;
alter table public.privacy_requests enable row level security;
alter table public.privacy_incidents enable row level security;
alter table public.privacy_consent_records enable row level security;
alter table public.privacy_assessments enable row level security;

drop policy if exists privacy_settings_manager_select on public.privacy_settings;
create policy privacy_settings_manager_select on public.privacy_settings for select to authenticated
using (private.garage_user_has_role(org_id, array['owner','admin','manager']::text[]));
drop policy if exists privacy_settings_owner_write on public.privacy_settings;
create policy privacy_settings_owner_write on public.privacy_settings for all to authenticated
using (private.garage_user_has_role(org_id, array['owner','admin']::text[]))
with check (private.garage_user_has_role(org_id, array['owner','admin']::text[]));

drop policy if exists privacy_requests_manager_access on public.privacy_requests;
create policy privacy_requests_manager_access on public.privacy_requests for all to authenticated
using (private.garage_user_has_role(org_id, array['owner','admin','manager']::text[]))
with check (private.garage_user_has_role(org_id, array['owner','admin','manager']::text[]));

drop policy if exists privacy_incidents_manager_access on public.privacy_incidents;
create policy privacy_incidents_manager_access on public.privacy_incidents for all to authenticated
using (private.garage_user_has_role(org_id, array['owner','admin','manager']::text[]))
with check (private.garage_user_has_role(org_id, array['owner','admin','manager']::text[]));

drop policy if exists privacy_consents_manager_access on public.privacy_consent_records;
create policy privacy_consents_manager_access on public.privacy_consent_records for all to authenticated
using (private.garage_user_has_role(org_id, array['owner','admin','manager','service_advisor']::text[]))
with check (private.garage_user_has_role(org_id, array['owner','admin','manager','service_advisor']::text[]));

drop policy if exists privacy_assessments_manager_access on public.privacy_assessments;
create policy privacy_assessments_manager_access on public.privacy_assessments for all to authenticated
using (private.garage_user_has_role(org_id, array['owner','admin','manager']::text[]))
with check (private.garage_user_has_role(org_id, array['owner','admin','manager']::text[]));

grant select, insert, update on public.privacy_settings to authenticated;
grant select, insert, update on public.privacy_requests to authenticated;
grant select, insert, update on public.privacy_incidents to authenticated;
grant select, insert, update on public.privacy_consent_records to authenticated;
grant select, insert, update on public.privacy_assessments to authenticated;
