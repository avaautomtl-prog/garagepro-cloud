-- Tighten explicit table grants for privacy records.
REVOKE ALL ON TABLE public.privacy_settings FROM anon, authenticated;
REVOKE ALL ON TABLE public.privacy_requests FROM anon, authenticated;
REVOKE ALL ON TABLE public.privacy_incidents FROM anon, authenticated;
REVOKE ALL ON TABLE public.privacy_consent_records FROM anon, authenticated;
REVOKE ALL ON TABLE public.privacy_assessments FROM anon, authenticated;

GRANT SELECT, INSERT, UPDATE ON TABLE public.privacy_settings TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.privacy_requests TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.privacy_incidents TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.privacy_consent_records TO authenticated;
GRANT SELECT, INSERT, UPDATE ON TABLE public.privacy_assessments TO authenticated;
