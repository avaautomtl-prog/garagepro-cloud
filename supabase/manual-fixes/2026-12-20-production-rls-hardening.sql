-- Applied manually on 2026-12-20 to the production app database:
-- Supabase project ref: dfppzxfwqcbijlswymgp (AVA AUTO, us-east-1).
-- This is an audit/replay record, not a Supabase migration-history entry.
-- Do not apply to another project without confirming its active app connection.

BEGIN;

DROP POLICY IF EXISTS employees_manager_select ON public.employees;
DROP POLICY IF EXISTS time_entries_manager_select ON public.time_entries;

DROP POLICY IF EXISTS privacy_settings_owner_write ON public.privacy_settings;
CREATE POLICY privacy_settings_owner_insert
  ON public.privacy_settings FOR INSERT TO authenticated
  WITH CHECK (private.garage_user_has_role(org_id, ARRAY['owner','admin']::text[]));
CREATE POLICY privacy_settings_owner_update
  ON public.privacy_settings FOR UPDATE TO authenticated
  USING (private.garage_user_has_role(org_id, ARRAY['owner','admin']::text[]))
  WITH CHECK (private.garage_user_has_role(org_id, ARRAY['owner','admin']::text[]));
CREATE POLICY privacy_settings_owner_delete
  ON public.privacy_settings FOR DELETE TO authenticated
  USING (private.garage_user_has_role(org_id, ARRAY['owner','admin']::text[]));

DROP POLICY IF EXISTS time_entries_employee_insert ON public.time_entries;
DROP POLICY IF EXISTS time_entries_manager_insert ON public.time_entries;
CREATE POLICY time_entries_insert_employee_or_manager
  ON public.time_entries FOR INSERT TO authenticated
  WITH CHECK (
    (
      user_id = (SELECT auth.uid())
      AND EXISTS (
        SELECT 1 FROM public.employee_user_links l
        WHERE l.org_id = time_entries.org_id
          AND l.employee_id = time_entries.employee_id
          AND l.user_id = (SELECT auth.uid())
      )
    )
    OR private.garage_user_has_role(org_id, ARRAY['owner','admin','manager']::text[])
  );

DROP POLICY IF EXISTS time_entries_employee_update ON public.time_entries;
DROP POLICY IF EXISTS time_entries_manager_update ON public.time_entries;
CREATE POLICY time_entries_update_employee_or_manager
  ON public.time_entries FOR UPDATE TO authenticated
  USING (
    (
      user_id = (SELECT auth.uid())
      AND clock_out IS NULL
    )
    OR private.garage_user_has_role(org_id, ARRAY['owner','admin','manager']::text[])
  )
  WITH CHECK (
    (
      user_id = (SELECT auth.uid())
      AND EXISTS (
        SELECT 1 FROM public.employee_user_links l
        WHERE l.org_id = time_entries.org_id
          AND l.employee_id = time_entries.employee_id
          AND l.user_id = (SELECT auth.uid())
      )
    )
    OR private.garage_user_has_role(org_id, ARRAY['owner','admin','manager']::text[])
  );

ALTER POLICY cash_closings_insert_manager ON public.cash_closings
  WITH CHECK (
    closed_by = (SELECT auth.uid())
    AND private.garage_user_has_role(org_id, ARRAY['owner','admin','manager']::text[])
    AND length(COALESCE(note, '')) <= 1000
  );

REVOKE EXECUTE ON FUNCTION public.submit_public_booking(uuid,text,text,text,date,text,text,text,text,text,text) FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.submit_public_booking(uuid,text,text,text,date,text,text,text,text,text,text) FROM authenticated;
GRANT EXECUTE ON FUNCTION public.submit_public_booking(uuid,text,text,text,date,text,text,text,text,text,text) TO anon;

COMMIT;
