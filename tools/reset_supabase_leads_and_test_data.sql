-- =============================================================================
-- SUPABASE CLEANUP: Test Registrations, Leads, Abandoned Signups & Feeds
-- Preserves schema, RLS policies, triggers, master clans, & Admin accounts.
-- Run inside Supabase SQL Editor (postgres / service_role).
-- =============================================================================
BEGIN;

DO $$
DECLARE
  tbl TEXT;
  user_tbl TEXT;
  where_parts TEXT[];
  cond TEXT;
  del_sql TEXT;
  lead_and_test_tables TEXT[] := ARRAY[
    'admin_live_leads_tracker', 'incomplete_registrations', 'registration_leads',
    'draft_registrations', 'story_views', 'story_interactions', 'stories',
    'tharavadu_likes', 'tharavadu_posts', 'clan_post_likes', 'clan_post_comments',
    'clan_posters', 'user_express_interests', 'profile_interests', 'user_shortlists',
    'profile_edit_requests', 'payments', 'user_payments', 'support_messages',
    'chat_messages', 'messages', 'app_error_logs'
  ];
  profile_tables TEXT[] := ARRAY['kurichiyar_profiles', 'profiles', 'users'];
BEGIN
  FOREACH tbl IN ARRAY lead_and_test_tables LOOP
    IF EXISTS (
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'public' AND table_name = tbl AND table_type = 'BASE TABLE'
    ) THEN
      EXECUTE format('DELETE FROM public.%I', tbl);
      RAISE NOTICE 'Cleared public.%', tbl;
    END IF;
  END LOOP;

  FOREACH user_tbl IN ARRAY profile_tables LOOP
    IF EXISTS (
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'public' AND table_name = user_tbl AND table_type = 'BASE TABLE'
    ) THEN
      where_parts := ARRAY['FALSE'];
      IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name=user_tbl AND column_name='role') THEN
        where_parts := array_append(where_parts, 'LOWER(COALESCE(role, '''')) IN (''admin'', ''super_admin'', ''administrator'')');
      END IF;
      IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name=user_tbl AND column_name='is_admin') THEN
        where_parts := array_append(where_parts, 'COALESCE(is_admin, FALSE) = TRUE');
      END IF;
      IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name=user_tbl AND column_name='email') THEN
        where_parts := array_append(where_parts, 'LOWER(COALESCE(email, '''')) IN (''kurichar8@gmail.com'', ''story_user@kurichiyarmatrimony.in'')');
      END IF;
      IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name=user_tbl AND column_name='phone') THEN
        where_parts := array_append(where_parts, 'RIGHT(REGEXP_REPLACE(COALESCE(phone, ''''), ''[^0-9]'', '''', ''g''), 10) IN (''8129057934'', ''8606415174'')');
      END IF;
      IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name=user_tbl AND column_name='phone_number') THEN
        where_parts := array_append(where_parts, 'RIGHT(REGEXP_REPLACE(COALESCE(phone_number, ''''), ''[^0-9]'', '''', ''g''), 10) IN (''8129057934'', ''8606415174'')');
      END IF;
      IF EXISTS (SELECT 1 FROM information_schema.columns WHERE table_schema='public' AND table_name=user_tbl AND column_name='guardian_phone') THEN
        where_parts := array_append(where_parts, 'RIGHT(REGEXP_REPLACE(COALESCE(guardian_phone, ''''), ''[^0-9]'', '''', ''g''), 10) IN (''8129057934'', ''8606415174'')');
      END IF;
      cond := array_to_string(where_parts, ' OR ');
      del_sql := format('DELETE FROM public.%I WHERE NOT (%s)', user_tbl, cond);
      EXECUTE del_sql;
      RAISE NOTICE 'Cleared non-admin test rows from public.%', user_tbl;
    END IF;
  END LOOP;
END $$;

COMMIT;
