import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/utils/mock_data.dart';
import '../../core/widgets/clan_display_widget.dart';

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

  Future<void> _approveProfile(
    BuildContext context,
    String docId,
    String profileName,
  ) async {
    if (_processingIds.contains(docId)) return;

    setState(() => _processingIds.add(docId));

    try {
      final batch = FirebaseFirestore.instance.batch();
      final kurichiyarRef = FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(docId);
      final usersRef =
          FirebaseFirestore.instance.collection('users').doc(docId);
      final profilesRef =
          FirebaseFirestore.instance.collection('profiles').doc(docId);

      final Map<String, dynamic> updateData = {
        'status': 'approved',
        'isApproved': true,
        'is_approved': true,
        'approval_status': 'approved',
        'account_status': 'approved',
        'verification_status': 'approved',
        'registration_status': 'approved',
        'approved_at': FieldValue.serverTimestamp(),
        'updated_at': FieldValue.serverTimestamp(),
      };

      batch.set(kurichiyarRef, updateData, SetOptions(merge: true));
      batch.set(usersRef, updateData, SetOptions(merge: true));
      batch.set(profilesRef, updateData, SetOptions(merge: true));

      await batch.commit();

      // Update in-memory MockData state if loaded
      MockData().adminApproveProfile(docId);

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

      final batch = FirebaseFirestore.instance.batch();
      final kurichiyarRef = FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(docId);
      final usersRef =
          FirebaseFirestore.instance.collection('users').doc(docId);
      final profilesRef =
          FirebaseFirestore.instance.collection('profiles').doc(docId);

      final Map<String, dynamic> updateData = {
        'status': 'rejected',
        'isApproved': false,
        'is_approved': false,
        'approval_status': 'rejected',
        'account_status': 'rejected',
        'rejection_reason': reason,
        'updated_at': FieldValue.serverTimestamp(),
      };

      batch.set(kurichiyarRef, updateData, SetOptions(merge: true));
      batch.set(usersRef, updateData, SetOptions(merge: true));
      batch.set(profilesRef, updateData, SetOptions(merge: true));

      await batch.commit();

      MockData().adminRejectProfile(docId, reason: reason);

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
      ),
      body: Column(
        children: [
          // Search & Filter Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Colors.white,
            child: TextField(
              decoration: InputDecoration(
                hintText: 'പേര്, ഫോൺ നമ്പർ, ഗോത്രം തിരയുക...',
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

          // Real-time Stream of Pending Profiles
          Expanded(
            child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('kurichiyar_profiles')
                  .where('status', whereIn: ['pending', 'PENDING'])
                  .limit(widget.streamLimit)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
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

                final allDocs = snapshot.data?.docs ?? [];

                // Filter by local search query
                final docs = allDocs.where((doc) {
                  if (_searchFilter.isEmpty) return true;
                  final data = doc.data();
                  final q = _searchFilter.toLowerCase();
                  final name = (data['name'] ?? data['full_name'] ?? '')
                      .toString()
                      .toLowerCase();
                  final phone = (data['phone'] ?? '').toString().toLowerCase();
                  final fatherClan = (data['father_clan'] ??
                          data['father_tharavadu'] ??
                          '')
                      .toString()
                      .toLowerCase();
                  final motherClan = (data['mother_clan'] ??
                          data['mother_tharavadu'] ??
                          '')
                      .toString()
                      .toLowerCase();
                  return name.contains(q) ||
                      phone.contains(q) ||
                      fatherClan.contains(q) ||
                      motherClan.contains(q);
                }).toList();

                if (docs.isEmpty) {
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

                return ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final doc = docs[index];
                    final data = doc.data();
                    final docId = doc.id;
                    final name = (data['name'] ?? data['full_name'] ?? 'അജ്ഞാതൻ')
                        .toString();
                    final age = data['age']?.toString() ??
                        data['exact_age']?.toString() ??
                        '';
                    final gender = (data['gender'] ?? '').toString();
                    final phone = (data['phone'] ?? '').toString();
                    final email = (data['email'] ?? '').toString();
                    final fatherClan = (data['father_clan'] ??
                            data['father_tharavadu'] ??
                            '')
                        .toString();
                    final motherClan = (data['mother_clan'] ??
                            data['mother_tharavadu'] ??
                            '')
                        .toString();
                    final district = (data['district'] ?? '').toString();
                    final job = (data['job'] ?? data['career'] ?? '').toString();
                    final photoUrl = (data['photo_url'] ?? '').toString();
                    final idDocUrl = (data['id_document_url'] ?? '').toString();
                    final isProcessing = _processingIds.contains(docId);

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
                            // Header Row: Avatar, Name, Status Badge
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
                                // Status Pill
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.shade100,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: Colors.amber.shade700,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.hourglass_top,
                                        size: 13,
                                        color: Colors.amber.shade900,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        'PENDING',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.amber.shade900,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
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
                );
              },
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
