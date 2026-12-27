import 'package:flutter/material.dart';
import '../../core/backend/canonical_identity.dart';
import '../../core/models/models.dart';
import '../../core/utils/mock_data.dart';
import '../../core/utils/photo_helper.dart';
import '../../core/config/admin_config.dart';
import '../clan_feed/tharavadu_list.dart';
import 'widgets/admin_kinship_editor_widget.dart';
import 'widgets/profile_review_actions.dart';
import 'widgets/profile_review_details_section.dart';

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
            _buildDetailRow(
              'Profile ID',
              CanonicalIdentity.resolveEmailUid(
                email: profile.email,
                fallbackUid: profile.id,
                rawData: profile.rawProfileData,
              ),
            ),
            _buildDetailRow('Name', profile.name),
            _buildDetailRow('Age', '${profile.age} years'),
            _buildDetailRow('Gender', profile.gender.name.toUpperCase()),
            _buildDetailRow('Email', profile.email),
            _buildDetailRow('Phone', profile.publicDisplayNumber ?? profile.guardianPhone ?? 'N/A'),

            ProfileReviewDetailsSection(profile: profile),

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

            // Action Buttons (Approve / Edit / Delete)
            ProfileReviewActions(profile: profile, isAdmin: isAdmin),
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
    final safeUrl = resolveGsUrl(url);
    return Padding(
      padding: const EdgeInsets.only(right: 12.0),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: safeUrl.startsWith('http')
            ? Image.network(safeUrl, width: 200, fit: BoxFit.cover)
            : Container(
                width: 200,
                color: Colors.grey.shade200,
                child: const Icon(Icons.person, size: 48, color: Colors.grey),
              ),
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
      child: LayoutBuilder(
        builder: (context, constraints) {
          final labelText = Text(label, style: const TextStyle(
            fontWeight: FontWeight.w600, color: Colors.black54));
          final valueText = Text(value,
            style: const TextStyle(fontWeight: FontWeight.w500));
          if (constraints.maxWidth < 360) {
            return Column(crossAxisAlignment: CrossAxisAlignment.start,
              children: [labelText, valueText]);
          }
          return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 120, child: labelText),
            Expanded(child: valueText),
          ]);
        },
      ),
    );
  }
}
