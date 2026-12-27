const ADMIN_PHONES = ['8129057934', '8606415174'];
const ADMIN_EMAILS = ['kurichar8@gmail.com', 'story_user@kurichiyarmatrimony.in'];
const PROTECTED_USER_COLS = new Set(['users', 'kurichiyar_profiles', 'profiles', 'users_core', 'agents']);

const TEST_COLLECTIONS = [
  'registration_leads', 'admin_leads', 'incomplete_registrations', 'draft_registrations',
  'registrations', 'pending_approvals', 'matrimony_profiles', 'admin_verifications',
  'users_core', 'users', 'kurichiyar_profiles', 'profiles', 'verifications', 'liveness_checks',
  'family_registrations', 'agent_registrations', 'qr_scan_sessions', 'email_otps',
  'phone_verifications', 'mail', 'payments', 'user_payments', 'manual_payments',
  'parent_confirmations', 'match_escrow', 'transaction_logs', 'subscriptions',
  'unlocked_contacts', 'tharavadu_posts', 'status_posts', 'statuses', 'user_statuses',
  'tharavadu_statuses', 'stories', 'tharavad_stories', 'tharavadu_stories', 'clan_feed',
  'clan_feed_posts', 'clan_posts', 'post_likes', 'post_comments', 'post_interactions',
  'profile_card_likes', 'profile_card_comments', 'profile_vouches', 'story_views',
  'story_interactions', 'status_views', 'announcements', 'admin_announcements',
  'broadcast_notifications', 'system_announcements', 'community_history', 'community_events',
  'events', 'admin_popups', 'admin_custom_ads', 'custom_ads', 'coin_ad_slots',
  'coin_promo_bookings', 'success_stories', 'agent_notices', 'agent_clients',
  'agent_applications', 'agents', 'agent_rewards', 'agent_reward_history',
  'agent_cashout_requests', 'admin_approval_requests', 'post_reports', 'kurichiyar_reports',
  'profile_edit_requests', 'profile_change_requests', 'family_change_requests',
  'tharavadu_change_requests', 'pending_tharavadus', 'tharavadu_requests',
  'new_tharavadu_requests', 'tharavadu_add_requests', 'tharavadu_photo_requests',
  'matches', 'profile_matches', 'match_deals', 'match_requests', 'proposals', 'interests',
  'profile_interests', 'user_shortlists', 'visitors', 'profile_views', 'profile_views_history',
  'notifications', 'notifications_queue', 'admin_notifications', 'activity_logs',
  'app_error_logs', 'user_consent_logs', 'terms_agreements', 'agreements', 'messages',
  'user_messages', 'chat_messages', 'chats', 'chat_rooms', 'support_chats', 'support_messages',
  'admin_support_rooms', 'calls', 'call_logs', 'call_requests', 'call_rooms', 'call_sessions',
  'call_sos_alerts', 'direct_calls', 'webrtc_calls', 'active_support_calls',
  'incoming_call_signals', 'screen_visits', 'pending_sync_actions',
];

const PRESERVED_COLLECTIONS = new Set([
  'admin_config', 'admin_users', 'admin_settings', 'admin_app_settings',
  'app_config', 'app_configs', 'app_settings', 'feature_settings', 'feature_toggles',
  'system_config', 'system_settings', 'registration_fee_settings',
  'tharavads', 'tharavadus', 'kurichiyar_clans', 'tharavadu_master', 'master_clans',
  'kinship_rules', 'kinship_settings', 'kinship_tharavadu', 'legal_information',
  'screen_registry', 'app_updates', 'moiety_dialogues', 'moiety_voice_prompts',
  'match_audio_pool', 'match_punchlines', 'thug_dialogues',
  'family_tree', 'family_members', 'ft_members', 'ft_ancestors', 'ft_notices',
  'family_tree_members', 'family_tree_registrations', 'lineage_records', 'shared_ancestors',
]);

function isPreservedAdminDoc(col, docId, data = {}) {
  if (!PROTECTED_USER_COLS.has(col)) return false;
  const role = String(data.role || '').trim().toLowerCase();
  if (role === 'admin' || role === 'super_admin' || role === 'administrator') return true;
  if (data.isAdmin === true || data.is_admin === true) return true;
  const email = String(data.email || '').trim().toLowerCase();
  if (ADMIN_EMAILS.includes(email)) return true;
  const rawPhone = String(
    data.phone || data.phone_number || data.guardian_phone || data.public_display_number || ''
  ).replace(/\D/g, '');
  if (ADMIN_PHONES.some((p) => rawPhone.endsWith(p))) return true;
  return String(docId || '').toLowerCase().includes('admin');
}

module.exports = { TEST_COLLECTIONS, PRESERVED_COLLECTIONS, isPreservedAdminDoc };
