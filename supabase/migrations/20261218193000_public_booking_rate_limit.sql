-- GaragePro Cloud: server-side public booking rate limits.
-- Applied to production on 2026-12-18; this file records the change for reproducible environments.

create table if not exists private.booking_rate_limits (
  org_id uuid not null references public.garage_orgs(id) on delete cascade,
  bucket_key text not null,
  window_started_at timestamptz not null default now(),
  request_count integer not null default 0 check (request_count >= 0),
  updated_at timestamptz not null default now(),
  primary key (org_id, bucket_key)
);
alter table private.booking_rate_limits enable row level security;
revoke all on private.booking_rate_limits from public, anon, authenticated;

create index if not exists payment_entries_recorded_by_idx
  on public.payment_entries(recorded_by);
create index if not exists estimate_approvals_created_by_idx
  on public.estimate_approvals(created_by);

create or replace function public.submit_public_booking(
  p_org_id uuid,
  p_name text,
  p_phone text,
  p_email text,
  p_requested_date date,
  p_requested_time text,
  p_vehicle text,
  p_plate text,
  p_service text,
  p_notes text,
  p_website text default ''
)
returns text
language plpgsql
security definer
set search_path = ''
as $function$
declare
  v_id text;
  v_phone text;
  v_count integer;
begin
  if coalesce(trim(p_website), '') <> '' then
    raise exception 'Invalid request';
  end if;
  if p_org_id is null or not exists (
    select 1 from public.garage_orgs g where g.id = p_org_id
  ) then
    raise exception 'Garage not found';
  end if;
  if length(trim(coalesce(p_name,''))) < 2 or length(trim(coalesce(p_name,''))) > 100 then
    raise exception 'Enter a valid name';
  end if;
  if length(trim(coalesce(p_phone,''))) < 7 or length(trim(coalesce(p_phone,''))) > 30 then
    raise exception 'Enter a valid phone number';
  end if;
  if p_email is not null and length(trim(p_email)) > 254 then
    raise exception 'Email is too long';
  end if;
  if p_requested_date is null or p_requested_date < current_date or p_requested_date > current_date + 365 then
    raise exception 'Choose a date within the next 12 months';
  end if;
  if length(trim(coalesce(p_service,''))) < 2 or length(trim(coalesce(p_service,''))) > 120 then
    raise exception 'Choose a service';
  end if;
  if length(coalesce(p_vehicle,'')) > 120 or length(coalesce(p_plate,'')) > 30 or length(coalesce(p_notes,'')) > 2000 then
    raise exception 'One of the fields is too long';
  end if;
  if p_requested_time is not null and p_requested_time not in ('Morning','Afternoon','Any time') then
    raise exception 'Choose a valid time window';
  end if;

  v_phone := regexp_replace(coalesce(p_phone,''), '[^0-9]', '', 'g');
  if length(v_phone) < 7 then
    raise exception 'Enter a valid phone number';
  end if;

  -- Serialize requests per garage to prevent concurrent calls bypassing limits.
  perform pg_catalog.pg_advisory_xact_lock(pg_catalog.hashtextextended(p_org_id::text, 0));

  insert into private.booking_rate_limits(org_id,bucket_key,window_started_at,request_count,updated_at)
  values (p_org_id, 'phone:' || md5(p_org_id::text || ':' || v_phone), now(), 1, now())
  on conflict (org_id,bucket_key) do update
  set request_count = case
        when private.booking_rate_limits.window_started_at <= now() - interval '1 hour' then 1
        else private.booking_rate_limits.request_count + 1
      end,
      window_started_at = case
        when private.booking_rate_limits.window_started_at <= now() - interval '1 hour' then now()
        else private.booking_rate_limits.window_started_at
      end,
      updated_at = now()
  returning request_count into v_count;

  if v_count > 5 then
    raise exception 'Too many booking requests for this phone number. Please try again later.';
  end if;

  insert into private.booking_rate_limits(org_id,bucket_key,window_started_at,request_count,updated_at)
  values (p_org_id, 'garage:global', now(), 1, now())
  on conflict (org_id,bucket_key) do update
  set request_count = case
        when private.booking_rate_limits.window_started_at <= now() - interval '1 hour' then 1
        else private.booking_rate_limits.request_count + 1
      end,
      window_started_at = case
        when private.booking_rate_limits.window_started_at <= now() - interval '1 hour' then now()
        else private.booking_rate_limits.window_started_at
      end,
      updated_at = now()
  returning request_count into v_count;

  if v_count > 300 then
    raise exception 'This garage has received too many booking requests. Please try again later.';
  end if;

  v_id := 'web-' || gen_random_uuid()::text;
  insert into public.booking_requests
    (org_id, id, requested_date, status, record, created_at, updated_at)
  values
    (p_org_id, v_id, p_requested_date, 'New',
     jsonb_build_object(
       'id', v_id,
       'name', trim(p_name),
       'phone', trim(p_phone),
       'email', nullif(trim(coalesce(p_email,'')), ''),
       'date', p_requested_date::text,
       'time', coalesce(p_requested_time, 'Any time'),
       'vehicle', trim(coalesce(p_vehicle,'')),
       'plate', trim(coalesce(p_plate,'')),
       'service', trim(p_service),
       'notes', trim(coalesce(p_notes,'')),
       'status', 'New',
       'createdAt', now(),
       'source', 'public_web'
     ),
     now(), now());
  return v_id;
end;
$function$;

revoke execute on function public.submit_public_booking(uuid,text,text,text,date,text,text,text,text,text,text) from public;
revoke execute on function public.submit_public_booking(uuid,text,text,text,date,text,text,text,text,text,text) from anon, authenticated;
grant execute on function public.submit_public_booking(uuid,text,text,text,date,text,text,text,text,text,text) to anon, authenticated;
