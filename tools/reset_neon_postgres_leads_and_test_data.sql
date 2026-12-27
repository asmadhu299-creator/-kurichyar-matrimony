-- =============================================================================
-- NEON POSTGRESQL CLEANUP: Realtime Leads, Abandoned Signups & Test Entries
-- Preserves schema, views, auth.users, app_config, system_settings, tharavad_master.
-- =============================================================================
BEGIN;

DO $$
DECLARE
  tbl TEXT;
  target_tables TEXT[] := ARRAY[
    'admin_live_leads_tracker', 'incomplete_registrations',
    'admin_alerts', 'admin_notifications',
    'agent_cashout_requests', 'agent_notices', 'agent_reward_history',
    'agent_rewards', 'agent_success_logs', 'agents',
    'announcements', 'app_error_logs', 'blocks', 'chat_messages',
    'clan_post_views_demographics', 'clan_poster_suggestions', 'clan_posts',
    'express_interests', 'feed_media', 'hide_profile_subscriptions',
    'liveness_videos', 'manual_payments', 'matches',
    'motivation_messages_queue', 'mutual_matches', 'notifications',
    'one_time_photo_views', 'parent_confirmations', 'payments',
    'phone_reveals', 'post_reports', 'profile_matches', 'profile_photos',
    'profile_views_history', 'profile_views_history_explicit', 'push_logs',
    'reported_profiles', 'reports', 'secure_call_requests', 'status_views',
    'statuses', 'subscriptions', 'success_stories', 'success_story_drafts',
    'support_messages', 'support_tickets', 'tharavadu_add_requests',
    'tharavadu_exclusions', 'tharavadu_houses', 'tharavadu_photo_requests',
    'tharavadu_statuses', 'user_activity_logs', 'user_consent_logs',
    'user_documents', 'user_identity_documents', 'user_shortlists', 'webrtc_calls'
  ];
BEGIN
  FOREACH tbl IN ARRAY target_tables LOOP
    IF EXISTS (
      SELECT 1 FROM information_schema.tables
      WHERE table_schema = 'public' AND table_name = tbl AND table_type = 'BASE TABLE'
    ) THEN
      EXECUTE format('DELETE FROM public.%I', tbl);
    END IF;
  END LOOP;

  IF EXISTS (
    SELECT 1 FROM information_schema.tables
    WHERE table_schema = 'public' AND table_name = 'kurichiyar_profiles' AND table_type = 'BASE TABLE'
  ) THEN
    DELETE FROM public.kurichiyar_profiles
    WHERE NOT (
      LOWER(COALESCE(role, '')) IN ('admin', 'super_admin', 'administrator')
      OR LOWER(COALESCE(email, '')) = 'kurichar8@gmail.com'
      OR RIGHT(REGEXP_REPLACE(COALESCE(phone, ''), '[^0-9]', '', 'g'), 10) IN ('8129057934', '8606415174')
      OR RIGHT(REGEXP_REPLACE(COALESCE(guardian_phone, ''), '[^0-9]', '', 'g'), 10) IN ('8129057934', '8606415174')
    );
  END IF;
END $$;

COMMIT;
