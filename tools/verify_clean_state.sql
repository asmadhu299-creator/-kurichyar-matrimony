-- =============================================================================
-- READ-ONLY VERIFICATION: Confirms empty counts (0) after test/lead cleanup.
-- Safe to run in Supabase SQL Editor or Neon PostgreSQL console.
-- =============================================================================
DO $$
DECLARE
  tbl TEXT;
  cnt BIGINT;
  check_tables TEXT[] := ARRAY[
    'admin_live_leads_tracker',
    'incomplete_registrations',
    'registration_leads',
    'draft_registrations',
    'kurichiyar_profiles',
    'profiles',
    'users',
    'payments',
    'user_payments',
    'stories',
    'tharavadu_posts',
    'support_messages',
    'tharavad_master',
    'system_settings',
    'app_config'
  ];
BEGIN
  FOREACH tbl IN ARRAY check_tables LOOP
    IF EXISTS (
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'public' AND table_name = tbl AND table_type = 'BASE TABLE'
    ) THEN
      EXECUTE format('SELECT COUNT(*) FROM public.%I', tbl) INTO cnt;
      RAISE NOTICE 'public.% => % row(s)', tbl, cnt;
    END IF;
  END LOOP;
END $$;
