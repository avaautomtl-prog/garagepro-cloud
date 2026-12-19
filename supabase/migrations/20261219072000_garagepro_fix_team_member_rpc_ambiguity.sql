-- Fix ambiguous PL/pgSQL references in team-member RPCs.
-- RETURNS TABLE output columns are PL/pgSQL variables, so qualify all table columns.

CREATE OR REPLACE FUNCTION public.list_garage_members(p_org_id uuid)
RETURNS TABLE(email text, role text, created_at timestamp with time zone)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL OR NOT EXISTS (
    SELECT 1
    FROM public.garage_members AS gm
    WHERE gm.org_id = p_org_id
      AND gm.user_id = v_uid
      AND gm.role IN ('owner', 'admin', 'manager')
  ) THEN
    RAISE EXCEPTION 'Garage manager access required';
  END IF;

  RETURN QUERY
  SELECT u.email::text, gm.role, gm.created_at
  FROM public.garage_members AS gm
  JOIN auth.users AS u ON u.id = gm.user_id
  WHERE gm.org_id = p_org_id
  ORDER BY gm.created_at;
END
$function$;

CREATE OR REPLACE FUNCTION public.list_garage_members_detailed(p_org_id uuid)
RETURNS TABLE(user_id uuid, email text, role text, created_at timestamp with time zone)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_uid uuid := auth.uid();
BEGIN
  IF v_uid IS NULL OR NOT EXISTS (
    SELECT 1
    FROM public.garage_members AS gm
    WHERE gm.org_id = p_org_id
      AND gm.user_id = v_uid
      AND gm.role IN ('owner', 'admin', 'manager')
  ) THEN
    RAISE EXCEPTION 'Garage manager access required';
  END IF;

  RETURN QUERY
  SELECT gm.user_id, u.email::text, gm.role, gm.created_at
  FROM public.garage_members AS gm
  JOIN auth.users AS u ON u.id = gm.user_id
  WHERE gm.org_id = p_org_id
  ORDER BY gm.created_at;
END
$function$;
