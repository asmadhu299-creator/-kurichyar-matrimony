import 'package:flutter/material.dart';
import '../../../core/models/models.dart';
import '../../../core/widgets/interest_toggle_button.dart';
import '../../../core/services/call_service.dart';
import '../../../core/utils/mock_data.dart';
import '../../calls/secure_audio_call_screen.dart';
import '../../chat/chat_conversation_screen.dart';

class ProfileActionsWidget extends StatelessWidget {
  final UserProfile profile;
  final UserProfile? me;
  final bool isMutualMatch;
  final String? actionFetchError;
  final int actionRowsFetched;
  final List<String> profileMappingErrors;
  final VoidCallback onRetryFetch;
  final VoidCallback onRequestHouseVisit;
  final VoidCallback onCheckMutualMatchStatus;
  final Function(BuildContext, UserProfile) onContactViaAdmin;
  final Function(BuildContext, String) onOneTimePhotoView;

  const ProfileActionsWidget({
    super.key,
    required this.profile,
    required this.me,
    required this.isMutualMatch,
    required this.actionFetchError,
    required this.actionRowsFetched,
    required this.profileMappingErrors,
    required this.onRetryFetch,
    required this.onRequestHouseVisit,
    required this.onCheckMutualMatchStatus,
    required this.onContactViaAdmin,
    required this.onOneTimePhotoView,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (profile.confidentialPhotoUrl != null &&
            profile.confidentialPhotoUrl!.isNotEmpty &&
            me != null &&
            me!.id != profile.id) ...[
          Card(
            margin: const EdgeInsets.symmetric(horizontal: 20.0),
            elevation: 2,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            color: Colors.red.shade50,
            child: ListTile(
              leading: const Icon(Icons.remove_red_eye, color: Colors.red),
              title: const Text(
                'Confidential Photo (One-Time View)',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
              ),
              subtitle: const Text(
                'This photo can only be viewed once. Screenshots are disabled.',
                style: TextStyle(fontSize: 12),
              ),
              trailing: ElevatedButton(
                onPressed: () =>
                    onOneTimePhotoView(context, profile.confidentialPhotoUrl!),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  foregroundColor: Colors.white,
                ),
                child: const Text('View Now'),
              ),
            ),
          ),
          const SizedBox(height: 16),
        ],

        // ── PROFILE ACTIONS DEBUG & ERROR BANNER ──
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (actionFetchError != null || profileMappingErrors.isNotEmpty)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.shade400, width: 2),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.error_outline,
                            color: Colors.red,
                            size: 18,
                          ),
                          SizedBox(width: 6),
                          Text(
                            'Profile Action Error Container',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.red,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Error: ${actionFetchError ?? profileMappingErrors.join("; ")}',
                        style: const TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      ),
                      Text(
                        'Rows fetched: $actionRowsFetched',
                        style: const TextStyle(
                          color: Colors.black87,
                          fontSize: 11,
                        ),
                      ),
                      if (profileMappingErrors.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'Mapping Errors:\n${profileMappingErrors.join("\n")}',
                            style: const TextStyle(
                              color: Colors.red,
                              fontSize: 10,
                            ),
                          ),
                        ),
                      const SizedBox(height: 8),
                      ElevatedButton.icon(
                        onPressed: onRetryFetch,
                        icon: const Icon(Icons.refresh, size: 14),
                        label: const Text(
                          'Retry Fetch',
                          style: TextStyle(fontSize: 11),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ],
                  ),
                )
              else
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.green.shade300),
                  ),
                  child: Text(
                    'Loaded 1 profile actions successfully (Rows fetched: $actionRowsFetched)',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: Colors.green.shade900,
                    ),
                  ),
                ),
            ],
          ),
        ),

        // ADMIN MEDIATOR MODE: If female profile has it ON, show only Contact via Admin
        if (me != null &&
            me!.id != profile.id &&
            profile.gender == Gender.female &&
            profile.adminOnlyMediator)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 20.0,
              vertical: 8.0,
            ),
            child: ElevatedButton.icon(
              onPressed: () => onContactViaAdmin(context, profile),
              icon: const Icon(Icons.admin_panel_settings),
              label: const Text('അഡ്മിൻ വഴി ബന്ധപ്പെടുക'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(50),
                backgroundColor: Colors.purple.shade700,
                foregroundColor: Colors.white,
              ),
            ),
          )
        else if (me != null && me!.id != profile.id) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20.0),
            child: Column(
              children: [
                if (isMutualMatch)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16.0),
                    child: ElevatedButton.icon(
                      onPressed: onRequestHouseVisit,
                      icon: const Icon(Icons.home_work),
                      label: const Text(
                        'വീട് സന്ദർശിക്കാൻ അനുമതി ചോദിക്കുക (Request House Visit)',
                      ),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(50),
                        backgroundColor: const Color(0xFF000080),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                // ── MUTUAL CONNECTION STATUS BADGE ──
                Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isMutualMatch
                        ? const Color(0xFF16A34A).withValues(alpha: 0.12)
                        : Colors.amber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isMutualMatch
                          ? const Color(0xFF16A34A).withValues(alpha: 0.4)
                          : Colors.amber.withValues(alpha: 0.5),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isMutualMatch
                            ? Icons.lock_open_rounded
                            : Icons.lock_outline_rounded,
                        size: 18,
                        color: isMutualMatch
                            ? const Color(0xFF16A34A)
                            : Colors.amber.shade900,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          isMutualMatch
                              ? '🎉 പരസ്പര പൊരുത്തം! ചാറ്റും കോളുകളും അൺലോക്ക് ചെയ്തിരിക്കുന്നു.'
                              : '🔒 പരസ്പരം താല്പര്യം സ്വീകരിച്ചാൽ മാത്രമേ ചാറ്റും കോളുകളും അൺലോക്ക് ആകൂ.',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: isMutualMatch
                                ? const Color(0xFF15803D)
                                : Colors.brown.shade800,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                InterestToggleButton(
                  targetProfile: profile,
                  onStateChanged: onCheckMutualMatchStatus,
                ),

                const SizedBox(height: 12),

                // ── DIRECT CHAT BUTTON ──
                ElevatedButton.icon(
                  onPressed: () {
                    if (!isMutualMatch) {
                      _showLockedNotice(context, 'ചാറ്റ് (Chat)');
                      return;
                    }
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatConversationScreen(
                          receiverId: profile.id,
                          receiverName: profile.name,
                          targetProfile: profile,
                        ),
                      ),
                    );
                  },
                  icon: Icon(
                    isMutualMatch ? Icons.chat_bubble : Icons.lock,
                    size: 18,
                  ),
                  label: Text(
                    isMutualMatch
                        ? 'സന്ദേശം അയക്കുക / ചാറ്റ് (Chat)'
                        : 'ചാറ്റ് (താല്പര്യം സ്വീകരിച്ച ശേഷം അൺലോക്ക് ആകും 🔒)',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                    backgroundColor: isMutualMatch
                        ? const Color(0xFF4F46E5)
                        : Colors.grey.shade600,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    elevation: isMutualMatch ? 2 : 0,
                  ),
                ),

                const SizedBox(height: 10),

                // ── MEDIATED SAFE CALL BUTTONS ──
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          if (!isMutualMatch) {
                            _showLockedNotice(context, 'ഓഡിയോ കോൾ (Audio Call)');
                            return;
                          }

                          final caller = me ?? MockData().currentUser;
                          final callerId = caller?.id ?? 'user';
                          final callerName = caller?.name ?? 'User';

                          final callId = await CallService.instance
                              .initiateCallSession(
                                callerId: callerId,
                                callerName: callerName,
                                targetUserId: profile.id,
                                targetUserName: profile.name,
                                callType: 'audio',
                              );

                          if (context.mounted) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SecureAudioCallScreen(
                                  currentUserId: callerId,
                                  targetUserId: profile.id,
                                  targetUserName: profile.name,
                                  callId: callId,
                                  callType: 'audio',
                                  isCaller: true,
                                  maxDurationMinutes: 15,
                                ),
                              ),
                            );
                          }
                        },
                        icon: Icon(
                          isMutualMatch ? Icons.phone : Icons.lock,
                          size: 18,
                        ),
                        label: Text(
                          isMutualMatch
                              ? 'ഓഡിയോ കോൾ'
                              : 'ഓഡിയോ കോൾ 🔒',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isMutualMatch
                              ? const Color(0xFF15803D)
                              : Colors.grey.shade600,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          elevation: isMutualMatch ? 2 : 0,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () async {
                          if (!isMutualMatch) {
                            _showLockedNotice(context, 'വീഡിയോ കോൾ (Video Call)');
                            return;
                          }

                          final caller = me ?? MockData().currentUser;
                          final callerId = caller?.id ?? 'user';
                          final callerName = caller?.name ?? 'User';

                          final callId = await CallService.instance
                              .initiateCallSession(
                                callerId: callerId,
                                callerName: callerName,
                                targetUserId: profile.id,
                                targetUserName: profile.name,
                                callType: 'video',
                              );

                          if (context.mounted) {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SecureAudioCallScreen(
                                  currentUserId: callerId,
                                  targetUserId: profile.id,
                                  targetUserName: profile.name,
                                  callId: callId,
                                  callType: 'video',
                                  isCaller: true,
                                  maxDurationMinutes: 15,
                                ),
                              ),
                            );
                          }
                        },
                        icon: Icon(
                          isMutualMatch ? Icons.videocam : Icons.lock,
                          size: 18,
                        ),
                        label: Text(
                          isMutualMatch
                              ? 'വീഡിയോ കോൾ'
                              : 'വീഡിയോ കോൾ 🔒',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: isMutualMatch
                              ? const Color(0xFF1E3A8A)
                              : Colors.grey.shade600,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          elevation: isMutualMatch ? 2 : 0,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  void _showLockedNotice(BuildContext context, String actionName) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        title: const Row(
          children: [
            Icon(Icons.lock_outline, color: Color(0xFFD97706), size: 24),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'കണക്ഷൻ ലോക്ക് ചെയ്തിരിക്കുന്നു',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: Text(
          'പരസ്പരം താല്പര്യം അക്സെപ്റ്റ് ചെയ്താൽ മാത്രമേ $actionName സാധ്യമാകൂ. രണ്ട് പേരും താല്പര്യം സ്വീകരിച്ച ശേഷം ചാറ്റും കോളുകളും സ്വയം അൺലോക്ക് ആകുന്നതാണ്.',
          style: const TextStyle(fontSize: 13, height: 1.4),
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF000080),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text('ശരി (OK)'),
          ),
        ],
      ),
    );
  }
}
