import 'package:flutter/material.dart';
import '../../core/backend/canonical_identity.dart';
import '../../core/models/models.dart';
import '../../core/services/admin_profile_approval_service.dart';
import '../../core/widgets/clan_display_widget.dart';
import '../agent_dashboard/services/admin_queue_service.dart';
import 'widgets/admin_access_control_bar.dart';
import 'widgets/admin_live_control_bar.dart';
import 'widgets/admin_shadow_hide_bar.dart';

class AdminPendingApprovalsScreen extends StatefulWidget {
  final int streamLimit;
  const AdminPendingApprovalsScreen({super.key, this.streamLimit = 50});

  @override
  State<AdminPendingApprovalsScreen> createState() =>
      _AdminPendingApprovalsScreenState();
}

class _AdminPendingApprovalsScreenState
    extends State<AdminPendingApprovalsScreen> {
  final Set<String> _processingIds = {};
  String _searchFilter = '';
  late Stream<List<UserProfile>> _pendingStream;

  @override
  void initState() {
    super.initState();
    _pendingStream = _createStream();
  }

  Stream<List<UserProfile>> _createStream() => AdminQueueService.watchForUser(
        forwardedOnly: false,
        assumeAdmin: true,
      );

  void _refreshQueue() {
    if (mounted) {
      setState(() => _pendingStream = _createStream());
    }
  }

  Future<void> _approveProfile(
    BuildContext context,
    UserProfile profile,
    String docId,
    String profileName,
  ) async {
    if (_processingIds.contains(docId)) return;

    setState(() => _processingIds.add(docId));

    try {
      final ok = await AdminProfileApprovalService.approveProfile(
        profile: profile,
        overrideEmail: profile.email,
      );
      if (!ok) {
        throw Exception('Approval sync failed');
      }
      _refreshQueue();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle, color: Colors.white),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '$profileName പ്രൊഫൈൽ വിജയകരമായി അപ്രൂവ് ചെയ്തു!',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            backgroundColor: const Color(0xFF2E7D32),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('അപ്രൂവൽ പരാജയപ്പെട്ടു: $e'),
            backgroundColor: Colors.red.shade700,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _processingIds.remove(docId));
      }
    }
  }

  Future<void> _rejectProfile(
    BuildContext context,
    UserProfile profile,
    String docId,
    String profileName,
  ) async {
    final reasonController = TextEditingController();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$profileName - നിരസിക്കുക (Reject)'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'ഈ പ്രൊഫൈൽ നിരസിക്കാനുള്ള കാരണം വ്യക്തമാക്കുക:',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: reasonController,
                decoration: const InputDecoration(
                  hintText: 'ഉദാ: ഫോട്ടോ വ്യക്തമല്ല / വിവരങ്ങൾ അപൂർണ്ണമാണ്',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('റദ്ദാക്കുക'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'നിരസിക്കുക',
              style: TextStyle(color: Colors.white),
            ),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _processingIds.add(docId));

    try {
      final reason = reasonController.text.trim().isNotEmpty
          ? reasonController.text.trim()
          : 'അഡ്മിൻ പരിശോധനയിൽ നിരസിക്കപ്പെട്ടു';

      final ok = await AdminProfileApprovalService.rejectProfile(
        profile: profile,
        docId: docId,
        reason: reason,
      );
      if (!ok) {
        throw Exception('Rejection sync failed');
      }
      _refreshQueue();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$profileName പ്രൊഫൈൽ നിരസിച്ചു.'),
            backgroundColor: Colors.orange.shade800,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('എറർ: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _processingIds.remove(docId));
      }
    }
  }

  void _showImagePreview(BuildContext context, String imageUrl, String title) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) => Container(
                    padding: const EdgeInsets.all(20),
                    color: Colors.white,
                    child: const Text('ചിത്രം ലോഡ് ചെയ്യാൻ കഴിഞ്ഞില്ല'),
                  ),
                ),
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, color: Colors.white, size: 30),
              onPressed: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6F9),
      appBar: AppBar(
        title: const Text(
          'അഡ്മിൻ അപ്രൂവൽ പാനൽ (Pending Profiles)',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: const Color(0xFF00154F),
        foregroundColor: Colors.white,
        elevation: 2,
        actions: [
          IconButton(
            tooltip: 'പുതുക്കുക (Refresh)',
            onPressed: _refreshQueue,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          // Search & Filter Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Colors.white,
            child: TextField(
              decoration: InputDecoration(
                hintText: 'പേര്, ഇ-മെയിൽ, ഫോൺ നമ്പർ, ഗോത്രം തിരയുക...',
                prefixIcon: const Icon(Icons.search, color: Color(0xFF00154F)),
                suffixIcon: _searchFilter.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(() => _searchFilter = ''),
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                filled: true,
                fillColor: const Color(0xFFF1F3F6),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(10),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (val) => setState(() => _searchFilter = val.trim()),
            ),
          ),

          // Real-time Merged Stream of Pending Profiles (Newest First across collections)
          Expanded(
            child: StreamBuilder<List<UserProfile>>(
              stream: _pendingStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(16.0),
                      child: Text(
                        'ഡാറ്റ ലോഡ് ചെയ്യുന്നതിൽ പിശക്: ${snapshot.error}',
                        style: const TextStyle(color: Colors.red),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }

                final allProfiles = snapshot.data ?? [];

                // Filter by local search query
                final profiles = allProfiles.where((p) {
                  if (_searchFilter.isEmpty) return true;
                  final q = _searchFilter.toLowerCase();
                  final raw = p.rawProfileData ?? const <String, dynamic>{};
                  final phoneStr = p.phone.isNotEmpty
                      ? p.phone
                      : (p.guardianPhone ?? raw['phone'] ?? '').toString();
                  final phone = phoneStr.toLowerCase();
                  return p.name.toLowerCase().contains(q) ||
                      p.email.toLowerCase().contains(q) ||
                      p.id.toLowerCase().contains(q) ||
                      phone.contains(q) ||
                      (p.fatherTharavadu ?? '').toLowerCase().contains(q) ||
                      (p.motherTharavadu ?? '').toLowerCase().contains(q);
                }).take(widget.streamLimit).toList();

                if (profiles.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: 70,
                          color: Colors.green.shade400,
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'പെൻഡിങ് പ്രൊഫൈലുകൾ ലഭ്യമല്ല',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _searchFilter.isNotEmpty
                              ? 'തിരഞ്ഞ വിവരങ്ങളുള്ള പെൻഡിങ് പ്രൊഫൈലുകൾ ഇല്ല.'
                              : 'എല്ലാ പ്രൊഫൈലുകളും അപ്രൂവ് ചെയ്യപ്പെട്ടു കഴിഞ്ഞു!',
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return RefreshIndicator(
                  onRefresh: () async => _refreshQueue(),
                  child: ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: profiles.length,
                  itemBuilder: (context, index) {
                    final profile = profiles[index];
                    final data = profile.rawProfileData ?? const <String, dynamic>{};
                    final canonicalProfileId = CanonicalIdentity.resolveEmailUid(
                      email: profile.email,
                      fallbackUid: profile.id,
                      rawData: data,
                    );
                    final docId = canonicalProfileId.isNotEmpty
                        ? canonicalProfileId
                        : profile.id;
                    final name = profile.name.isNotEmpty ? profile.name : 'അജ്ഞാതൻ';
                    final age = profile.age > 0 ? profile.age.toString() : '';
                    final gender = profile.gender.name;
                    final phone = (profile.guardianPhone ?? profile.publicDisplayNumber ?? data['phone'] ?? '').toString();
                    final email = profile.email.isNotEmpty
                        ? profile.email
                        : (data['email_uid'] ?? '').toString();
                    final fatherClan = profile.fatherTharavadu ?? '';
                    final motherClan = profile.motherTharavadu ?? '';
                    final district = (data['district'] ?? profile.region).toString();
                    final job = profile.occupation ?? '';
                    final photoUrl = profile.photoUrl;
                    final idDocUrl = (data['id_document_url'] ?? data['idDocumentUrl'] ?? '').toString();
                    final bool hasWaitingConsent =
                        CanonicalIdentity.hasWaitingConsentAccepted(data);
                    final isProcessing = _processingIds.contains(docId);

                    List<String> parseList(dynamic raw) {
                      if (raw is Iterable) {
                        return raw
                            .map((e) => e.toString().trim())
                            .where((e) => e.isNotEmpty)
                            .toList();
                      }
                      if (raw is String && raw.trim().isNotEmpty) {
                        return raw
                            .split(',')
                            .map((e) => e.trim())
                            .where((e) => e.isNotEmpty)
                            .toList();
                      }
                      return const <String>[];
                    }
                    final curatedList = parseList(
                      data['curated_match_uids'] ?? data['curatedMatchUids'],
                    );
                    final photoList = parseList(
                      data['photo_allowed_uids'] ?? data['photoAllowedUids'],
                    );

                    final rawLiveScreen =
                        (data['live_screen'] ?? data['liveScreen'] ?? '')
                            .toString()
                            .toLowerCase()
                            .trim();
                    final bool isBlockedDoc = data['is_blocked'] == true ||
                        data['is_blocked']?.toString().toLowerCase() == 'true' ||
                        data['is_banned'] == true ||
                        (data['approval_status'] ?? '').toString().toLowerCase() ==
                            'blocked';
                    final bool isApprovedDoc =
                        CanonicalIdentity.isApprovedMap(data);

                    String activeLiveMode = 'pending';
                    if (rawLiveScreen.isNotEmpty) {
                      activeLiveMode = rawLiveScreen;
                    } else if (isBlockedDoc) {
                      activeLiveMode = 'blocked';
                    } else if (isApprovedDoc) {
                      activeLiveMode = 'main';
                    }

                    return Card(
                      elevation: 2,
                      margin: const EdgeInsets.only(bottom: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: Colors.amber.shade300,
                          width: 1.2,
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Header Row: Avatar, Name, Live Badge
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                GestureDetector(
                                  onTap: photoUrl.isNotEmpty
                                      ? () => _showImagePreview(
                                            context,
                                            photoUrl,
                                            name,
                                          )
                                      : null,
                                  child: CircleAvatar(
                                    radius: 32,
                                    backgroundColor:
                                        const Color(0xFF00154F).withValues(alpha: 0.1),
                                    backgroundImage: photoUrl.isNotEmpty
                                        ? NetworkImage(photoUrl)
                                        : null,
                                    child: photoUrl.isEmpty
                                        ? const Icon(
                                            Icons.person,
                                            size: 34,
                                            color: Color(0xFF00154F),
                                          )
                                        : null,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        name,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF00154F),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      if (docId.isNotEmpty)
                                        Padding(
                                          padding: const EdgeInsets.only(bottom: 4),
                                          child: Text(
                                            'ID: $docId',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF475569),
                                            ),
                                          ),
                                        ),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        children: [
                                          if (age.isNotEmpty)
                                            _buildPill(
                                              '$age വയസ്സ്',
                                              Colors.blueGrey.shade100,
                                              Colors.blueGrey.shade800,
                                            ),
                                          if (gender.isNotEmpty)
                                            _buildPill(
                                              gender,
                                              Colors.indigo.shade50,
                                              Colors.indigo.shade800,
                                            ),
                                          if (district.isNotEmpty)
                                            _buildPill(
                                              district,
                                              Colors.teal.shade50,
                                              Colors.teal.shade800,
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                // Real-Time LIVE Badge
                                _buildLiveBadge(activeLiveMode),
                              ],
                            ),

                            const Divider(height: 22),

                            // Detail Rows
                            if (phone.isNotEmpty || email.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.phone,
                                      size: 16,
                                      color: Colors.black54,
                                    ),
                                    const SizedBox(width: 8),
                                    Flexible(
                                      child: Text(
                                        phone,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 13,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    if (email.isNotEmpty) ...[
                                      const SizedBox(width: 14),
                                      const Icon(
                                        Icons.email_outlined,
                                        size: 16,
                                        color: Colors.black54,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          email,
                                          style: const TextStyle(fontSize: 12),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),

                            if (fatherClan.isNotEmpty || motherClan.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Wrap(
                                  spacing: 12,
                                  runSpacing: 4,
                                  children: [
                                    if (fatherClan.isNotEmpty)
                                      ClanDisplayWidget(
                                        clanName: fatherClan,
                                        label: 'പിതൃ ഗോത്രം: ',
                                        isFatherClan: true,
                                        showMoietyBadge: true,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF334155),
                                        ),
                                      ),
                                    if (motherClan.isNotEmpty)
                                      ClanDisplayWidget(
                                        clanName: motherClan,
                                        label: 'മാതൃ ഗോത്രം: ',
                                        isMotherClan: true,
                                        showMoietyBadge: true,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF334155),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                            if (job.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 6),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.work_outline,
                                      size: 16,
                                      color: Colors.black54,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        'തൊഴിൽ: $job',
                                        style: const TextStyle(fontSize: 12),
                                        overflow: TextOverflow.ellipsis,
                                        softWrap: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                            // ID Document Link if uploaded
                            if (idDocUrl.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              InkWell(
                                onTap: () => _showImagePreview(
                                  context,
                                  idDocUrl,
                                  '$name - ID രേഖ',
                                ),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: Colors.blue.shade200,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.badge_outlined,
                                        size: 16,
                                        color: Colors.blue.shade800,
                                      ),
                                      const SizedBox(width: 6),
                                      Flexible(
                                        child: Text(
                                          'തിരിച്ചറിയൽ രേഖ കാണുക (View ID Proof)',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.blue.shade800,
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],

                            const SizedBox(height: 14),

                            if (hasWaitingConsent)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: _buildPill(
                                  'സമ്മതപത്രം ടിക്ക് ചെയ്തു ✓',
                                  const Color(0xFFECFDF5),
                                  const Color(0xFF065F46),
                                ),
                              ),

                            // Real-time Live Screen Control Bar (Main, Pending, Guest, Blocked)
                            AdminLiveControlBar(
                              profile: profile,
                              docId: docId,
                              activeMode: activeLiveMode,
                              isProcessing: isProcessing,
                              onStateChanged: _refreshQueue,
                            ),

                            const SizedBox(height: 10),

                            // Shadow Hide Bar (Public / Selected Only)
                            AdminShadowHideBar(
                              docId: docId,
                              name: name,
                              visibilityMode: (data['visibility_mode'] ?? data['visibilityMode'] ?? 'public').toString(),
                              allowedViewerUids: parseList(data['allowed_viewer_uids'] ?? data['allowedViewerUids']),
                              isProcessing: isProcessing,
                              onStateChanged: _refreshQueue,
                            ),

                            const SizedBox(height: 10),

                            // Curated Matches & Photo Access Control Bar
                            AdminAccessControlBar(
                              docId: docId,
                              name: name,
                              curatedList: curatedList,
                              photoList: photoList,
                              isProcessing: isProcessing,
                              onStateChanged: _refreshQueue,
                            ),

                            const SizedBox(height: 12),

                            // Action Buttons: Approve & Reject
                            Row(
                              children: [
                                Expanded(
                                  flex: 2,
                                  child: ElevatedButton.icon(
                                    onPressed: isProcessing
                                        ? null
                                        : () => _approveProfile(
                                              context,
                                              profile,
                                              docId,
                                              name,
                                            ),
                                    icon: isProcessing
                                        ? const SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.white,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.check,
                                            color: Colors.white,
                                          ),
                                    label: const FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        'അപ്രൂവ് ചെയ്യുക (Approve)',
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: const Color(0xFF2E7D32),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: isProcessing
                                        ? null
                                        : () => _rejectProfile(
                                              context,
                                              profile,
                                              docId,
                                              name,
                                            ),
                                    icon: const Icon(
                                      Icons.close,
                                      color: Colors.red,
                                      size: 16,
                                    ),
                                    label: const Text(
                                      'നിരസിക്കുക',
                                      style: TextStyle(
                                        color: Colors.red,
                                        fontSize: 12,
                                      ),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      side: const BorderSide(color: Colors.red),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(10),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveBadge(String mode) {
    Color bg = Colors.amber.shade100;
    Color border = Colors.amber.shade700;
    Color text = Colors.amber.shade900;
    IconData icon = Icons.hourglass_top;

    switch (mode.toLowerCase().trim()) {
      case 'main':
        bg = const Color(0xFFDCFCE7);
        border = const Color(0xFF16A34A);
        text = const Color(0xFF15803D);
        icon = Icons.sensors_rounded;
        break;
      case 'guest':
        bg = const Color(0xFFE0F2FE);
        border = const Color(0xFF0284C7);
        text = const Color(0xFF0369A1);
        icon = Icons.person_outline_rounded;
        break;
      case 'blocked':
        bg = const Color(0xFFFEE2E2);
        border = const Color(0xFFDC2626);
        text = const Color(0xFFB91C1C);
        icon = Icons.block_rounded;
        break;
      case 'pending':
      default:
        bg = Colors.amber.shade100;
        border = Colors.amber.shade700;
        text = Colors.amber.shade900;
        icon = Icons.hourglass_top;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: border, width: 1.2),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: text),
          const SizedBox(width: 4),
          Text(
            'LIVE: ${mode.toUpperCase()}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: text,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPill(String text, Color bg, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }
}
