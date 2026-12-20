import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/models/models.dart';
import '../../core/utils/mock_data.dart';
import '../../core/services/verified_entitlement_registry.dart';
import '../../core/services/match_status_security_service.dart';
import 'chat_conversation_screen.dart';

class ChatTab extends StatefulWidget {
  const ChatTab({super.key});

  @override
  State<ChatTab> createState() => _ChatTabState();
}

class _ChatTabState extends State<ChatTab> {
  UserProfile? _activeChatCandidate;
  bool _isLoadingCandidates = true;
  List<UserProfile> _chatCandidates = [];
  final Map<String, String> _lastMessages = {};

  @override
  void initState() {
    super.initState();
    _fetchCandidates();
  }

  Future<void> _fetchCandidates() async {
    String? userId;
    try {
      userId = FirebaseAuth.instance.currentUser?.uid;
    } catch (_) {}
    userId ??= MockData().currentUser?.id;
    if (userId == null) {
      if (mounted) setState(() => _isLoadingCandidates = false);
      return;
    }

    try {
      final shortlistsSnap = await FirebaseFirestore.instance
          .collection('user_shortlists')
          .where('user_id', isEqualTo: userId)
          .get();

      final profileIds = shortlistsSnap.docs
          .map((e) => e.data()['shortlisted_profile_id'] as String?)
          .whereType<String>()
          .toList();

      if (profileIds.isNotEmpty) {
        final candidates = <UserProfile>[];
        for (final pId in profileIds) {
          final doc = await FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .doc(pId)
              .get();
          if (doc.exists && doc.data() != null) {
            final data = Map<String, dynamic>.from(doc.data()!);
            data['id'] = doc.id;
            candidates.add(UserProfile.fromMap(data));
          }
        }

        // Fetch last messages
        for (var c in candidates) {
          final lastMsgSnap = await FirebaseFirestore.instance
              .collection('chat_messages')
              .where('sender_id', isEqualTo: userId)
              .where('receiver_id', isEqualTo: c.id)
              .limit(1)
              .get();
          if (lastMsgSnap.docs.isNotEmpty) {
            _lastMessages[c.id] = (lastMsgSnap.docs.first.data()['message'] ??
                lastMsgSnap.docs.first.data()['content'] ?? '') as String;
          }
        }

        if (mounted) {
          setState(() {
            _chatCandidates = candidates;
            _isLoadingCandidates = false;
          });
        }
      } else {
        // Fallback: use mock profiles as candidates if none shortlisted yet
        final mockList = MockData().profiles.where((p) => p.id != userId).toList();
        if (mounted) {
          setState(() {
            _chatCandidates = mockList.take(5).toList();
            _isLoadingCandidates = false;
          });
        }
      }
    } catch (e) {
      debugPrint("Error fetching shortlists: $e");
      if (mounted) {
        setState(() => _isLoadingCandidates = false);
      }
    }
  }

  Future<void> _openChat(UserProfile candidate) async {
    final userId =
        FirebaseAuth.instance.currentUser?.uid ?? MockData().currentUser?.id ?? '';

    // Mutual Acceptance Guard
    final isMutual =
        await MatchStatusSecurityService.isMutualAcceptedWithApproval(
      currentUserId: userId,
      targetProfileId: candidate.id,
    );

    if (!isMutual) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.lock_rounded, color: Color(0xFF000080)),
                SizedBox(width: 8),
                Expanded(child: Text('ചാറ്റ് ലോക്ക് ചെയ്തിരിക്കുന്നു')),
              ],
            ),
            content: Text(
              '${candidate.name}-മായി ചാറ്റ് ചെയ്യുന്നതിനായി നിങ്ങൾ ഇരുവരും പരസ്പരം താല്പര്യം സ്വീകരിക്കേണ്ടതുണ്ട് (Mutual Acceptance Required).\n\nതാല്പര്യം പരസ്പരം അംഗീകരിച്ച ശേഷം മാത്രമേ ചാറ്റ് വിൻഡോ അൺലോക്ക് ആകുകയുള്ളൂ.',
              style: const TextStyle(height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text(
                  'ശരി (OK)',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF000080),
                  ),
                ),
              ),
            ],
          ),
        );
      }
      return;
    }

    if (mounted) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ChatConversationScreen(
            receiverId: candidate.id,
            receiverName: candidate.name,
            targetProfile: candidate,
          ),
        ),
      );
    }
  }

  Widget _buildUpgradeOverlay(BuildContext context, ThemeData theme) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Premium Secure Inbox"),
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
      ),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.amber.shade300, width: 2),
                ),
                child: Icon(
                  Icons.workspace_premium_rounded,
                  size: 64,
                  color: Colors.amber.shade800,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                "പ്രീമിയം ഇൻബോക്സ് ലോക്ക് ചെയ്തിരിക്കുന്നു",
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF000080),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                "മറ്റ് അംഗങ്ങളുമായി സുരക്ഷിതമായി സന്ദേശങ്ങൾ അയക്കാനും ചാറ്റ് ചെയ്യാനും പ്രീമിയം അംഗത്വം ആവശ്യമാണ്.",
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade700,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),

              // ബെനിഫിറ്റുകൾ
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Column(
                  children: [
                    Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.green, size: 18),
                        SizedBox(width: 8),
                        Text("നേരിട്ടുള്ള കുടുംബ സന്ദേശങ്ങൾ"),
                      ],
                    ),
                    SizedBox(height: 8),
                    Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.green, size: 18),
                        SizedBox(width: 8),
                        Text("തത്സമയ മെസ്സേജ് അലേർട്ടുകൾ"),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 30),

              // അപ്ഗ്രേഡ് ബട്ടൺ
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber.shade800,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () {
                    // സബ്സ്ക്രിപ്ഷൻ പ്ലാൻ പേജിലേക്ക് പോകാൻ
                    Navigator.pushNamed(context, '/subscription_plans');
                  },
                  icon: const Icon(Icons.star, color: Colors.white),
                  label: const Text(
                    "പ്ലാൻ അപ്ഗ്രേഡ് ചെയ്യുക",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildChatWindow(
    UserProfile candidate,
    MockData mockData,
    ThemeData theme,
  ) {
    return ChatConversationScreen(
      receiverId: candidate.id,
      receiverName: candidate.name,
      targetProfile: candidate,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: MockData(),
      builder: (context, child) {
        final mockData = MockData();
        final me = mockData.currentUser;

        if (me == null) {
          return const Center(child: Text('Please sign in first'));
        }

        // Access Control Check: Premium is required
        if (!VerifiedEntitlementRegistry.isActiveFor(me)) {
          return _buildUpgradeOverlay(context, theme);
        }

        // If a chat is active, show the conversation window
        if (_activeChatCandidate != null) {
          return _buildChatWindow(_activeChatCandidate!, mockData, theme);
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(16.0),
              child: Text(
                'Premium Secure Inbox',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF5C3E00),
                ),
              ),
            ),
            Expanded(
              child: _isLoadingCandidates
                  ? const Center(child: CircularProgressIndicator())
                  : _chatCandidates.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32.0),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.chat_bubble_outline,
                              size: 64,
                              color: Colors.grey.shade400,
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Your Secure Inbox is empty.',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Shortlist candidates from your matching pool to initiate secure family-to-family messages.',
                              style: TextStyle(color: Colors.grey),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: _chatCandidates.length,
                      itemBuilder: (context, index) {
                        final candidate = _chatCandidates[index];
                        final lastMsgText =
                            _lastMessages[candidate.id] ??
                            'Click to start chatting securely';

                        return Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: ListTile(
                            onTap: () => _openChat(candidate),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            leading: CircleAvatar(
                              radius: 26,
                              backgroundImage: NetworkImage(candidate.photoUrl),
                            ),
                            title: Text(
                              candidate.name,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            subtitle: Text(
                              lastMsgText,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Colors.grey),
                            ),
                            trailing: const Icon(
                              Icons.arrow_forward_ios,
                              size: 14,
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
