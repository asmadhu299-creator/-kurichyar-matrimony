import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/models/models.dart';
import '../../core/utils/mock_data.dart';
import '../../core/config/admin_config.dart';
import '../clan_feed/tharavadu_list.dart';
import '../profile_detail/profile_detail_page.dart';
import 'widgets/admin_kinship_editor_widget.dart';

class ProfileReviewCard extends StatelessWidget {
  final UserProfile profile;

  const ProfileReviewCard({super.key, required this.profile});

  @override
  Widget build(BuildContext context) {
    final fatherClan = getClanById(profile.fatherClanId);
    final motherClan = getClanById(profile.motherClanId);
    final isOutCaste = profile.isOutOfCaste;

    final me = MockData().currentUser;
    final bool isAdmin = me != null &&
        (me.isAdmin ||
            me.role == 'admin' ||
            me.role == 'super_admin' ||
            AdminConfig.isSuperAdmin(
              phone: me.guardianPhone ?? me.publicDisplayNumber,
              email: me.email,
            ));

    return Scaffold(
      appBar: AppBar(
        title: Text(isAdmin ? 'Review Profile (Admin)' : 'Review Profile (Agent)'),
        backgroundColor: isAdmin ? const Color(0xFF000080) : Colors.indigo.shade900,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Photos Header
            SizedBox(
              height: 250,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _buildPhoto(profile.photoUrl),
                  ...profile.additionalPhotos.map((url) => _buildPhoto(url)),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Identity Section
            _buildSectionHeader('Identity & Basics'),
            _buildDetailRow('Name', profile.name),
            _buildDetailRow('Age', '${profile.age} years'),
            _buildDetailRow('Gender', profile.gender.name.toUpperCase()),
            _buildDetailRow('Contact', profile.email),

            const Divider(height: 32),

            // Lineage & Family Section
            _buildSectionHeader('Lineage & Family Details (ഗോത്രവും കുടുംബ വിവരങ്ങളും)'),
            _buildDetailRow(
              'അച്ഛൻ (Father)',
              profile.fatherName?.trim().isNotEmpty == true
                  ? profile.fatherName!.trim()
                  : (profile.rawProfileData?['father_name']?.toString().trim().isNotEmpty == true
                      ? profile.rawProfileData!['father_name'].toString().trim()
                      : 'N/A'),
            ),
            _buildDetailRow(
              'Father Clan',
              '${fatherClan?.nameMl ?? ""} (${fatherClan?.name ?? profile.fatherTharavadu ?? "Unknown"}) - ${fatherClan?.type ?? "PANDI"}',
            ),
            _buildDetailRow(
              'അമ്മ (Mother)',
              profile.motherName?.trim().isNotEmpty == true
                  ? profile.motherName!.trim()
                  : (profile.rawProfileData?['mother_name']?.toString().trim().isNotEmpty == true
                      ? profile.rawProfileData!['mother_name'].toString().trim()
                      : 'N/A'),
            ),
            _buildDetailRow(
              'Mother Clan',
              '${motherClan?.nameMl ?? ""} (${motherClan?.name ?? profile.motherTharavadu ?? "Unknown"}) - ${motherClan?.type ?? "BANDHU"}',
            ),
            if (isOutCaste)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.warning, color: Colors.red),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'WARNING: Out-of-Caste rules apply. Both clans belong to the same Moiety (PANDI/BANDHU).',
                        style: TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Lineage Valid: Cross-Moiety requirements met.',
                        style: TextStyle(
                          color: Colors.green,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            // 1. Conditional Rendering for Spouse & Children
            // Only show spouse and children sections if valid data exists (ഭർത്താവ് / പങ്കാളി ഉള്ളപ്പോൾ മാത്രം കാണിക്കുക)
            () {
              final String? husbandOrSpouse = (profile.spouseName?.trim().isNotEmpty == true)
                  ? profile.spouseName
                  : (profile.rawProfileData?['husband_name']?.toString() ??
                      profile.rawProfileData?['husband']?.toString() ??
                      profile.rawProfileData?['husbandName']?.toString() ??
                      profile.rawProfileData?['spouse_name']?.toString() ??
                      profile.rawProfileData?['spouseName']?.toString());
              final bool hasSpouse = husbandOrSpouse != null &&
                  husbandOrSpouse.trim().isNotEmpty &&
                  husbandOrSpouse != 'പങ്കാളി' &&
                  husbandOrSpouse != 'ഇല്ല';

              if (hasSpouse) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Divider(height: 32),
                    _buildSectionHeader('Spouse & Children (കുടുംബ വിവരങ്ങൾ)'),
                    _buildDetailRow(
                      profile.gender == Gender.female ? 'ഭർത്താവ് (Husband)' : 'ഭാര്യ (Wife)',
                      husbandOrSpouse.trim(),
                    ),
                    if (profile.hasChildren && profile.childrenCount > 0)
                      _buildDetailRow('മക്കൾ (Children)', '${profile.childrenCount} പേർ'),
                  ],
                );
              }
              // Hide completely if no spouse/husband exists
              return const SizedBox.shrink();
            }(),

            const Divider(height: 32),

            // Document Verification
            _buildSectionHeader('Submitted Documents'),
            if (profile.idDocumentUrl != null)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.badge, color: Colors.indigo),
                  title: const Text('Government ID'),
                  trailing: const Icon(Icons.open_in_new),
                  onTap: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Opening Document...')),
                    );
                  },
                ),
              )
            else
              const Text(
                'No documents attached',
                style: TextStyle(
                  color: Colors.grey,
                  fontStyle: FontStyle.italic,
                ),
              ),

            if (isAdmin) ...[
              const SizedBox(height: 24),
              AdminKinshipEditorWidget(
                profile: profile,
                onUpdated: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Admin changes saved successfully.'),
                      backgroundColor: Colors.green,
                    ),
                  );
                },
              ),
            ],

            const SizedBox(height: 40),

            // Action Buttons
            ElevatedButton.icon(
              icon: Icon(isAdmin ? Icons.check_circle : Icons.verified_user),
              label: Text(
                isAdmin ? 'Approve & Activate Profile' : 'Verify & Forward to Admin',
                style: const TextStyle(fontSize: 16),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green.shade700,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onPressed: () {
                _showConfirmDialog(context, isAdmin);
              },
            ),
            if (isAdmin) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.edit_note, color: Color(0xFF000080)),
                label: const Text(
                  'Edit Kinship / Tharavadu & Age',
                  style: TextStyle(color: Color(0xFF000080), fontWeight: FontWeight.bold),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: const BorderSide(color: Color(0xFF000080)),
                ),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProfileDetailPage(profileId: profile.id),
                    ),
                  );
                },
              ),
            ],
            const SizedBox(height: 12),
            Text(
              isAdmin
                  ? 'Note: Approving this profile will make it active and eligible for matching based on kinship compatibility.'
                  : 'Note: Only Central Admin can reject profiles. By forwarding this, you confirm that the Tharavadu details and Identity match reality.',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPhoto(String url) {
    return Padding(
      padding: const EdgeInsets.only(right: 12.0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Image.network(url, width: 200, fit: BoxFit.cover),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12.0),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
          color: Colors.indigo.shade900,
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Colors.black54,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  void _showConfirmDialog(BuildContext context, bool isAdmin) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAdmin ? 'Confirm Admin Approval' : 'Confirm Verification'),
        content: Text(
          isAdmin
              ? 'Are you sure you want to approve this profile? It will become ACTIVE and visible in the matrimony matches.'
              : 'Are you sure you want to verify this profile? It will be removed from your queue and forwarded to the Central Admin Panel for final activation.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (isAdmin) {
                MockData().adminApproveProfile(profile.id);
                try {
                  final update = {
                    'account_status': 'APPROVED',
                    'approval_status': 'APPROVED',
                    'is_approved': true,
                    'registration_status': 'APPROVED',
                    'updated_at': FieldValue.serverTimestamp(),
                  };
                  await FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(profile.id).set(update, SetOptions(merge: true));
                  await FirebaseFirestore.instance.collection('users').doc(profile.id).set(update, SetOptions(merge: true));
                  await FirebaseFirestore.instance.collection('profiles').doc(profile.id).set(update, SetOptions(merge: true));
                } catch (e) {
                  debugPrint('Admin approve firestore error: $e');
                }
              } else {
                MockData().agentForwardProfile(profile.id);
              }
              Navigator.pop(ctx);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    isAdmin
                        ? 'Profile successfully approved and activated'
                        : 'Profile successfully forwarded to Central Admin',
                  ),
                ),
              );
            },
            child: Text(isAdmin ? 'Approve & Activate' : 'Confirm Forward'),
          ),
        ],
      ),
    );
  }
}
