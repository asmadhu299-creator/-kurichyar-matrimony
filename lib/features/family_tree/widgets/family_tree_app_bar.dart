import 'package:flutter/material.dart';
import '../branch_navigation_node.dart';
import '../services/family_link_service.dart';
import 'family_tree_node_card.dart';

/// ⚡ ടോപ്പ് ആപ്പ്ബാർ (Top AppBar with Profile Avatar, Lifetime Pass, My QR & Scanner)
class FamilyTreeAppBar extends StatelessWidget implements PreferredSizeWidget {
  final bool isNavigatingBranch;
  final BranchNavigationNode? activeNode;
  final Map<String, dynamic>? viewedSiblingData;
  final VoidCallback onPopBranch;
  final String uid;
  final bool isLifetimeUnlocked;
  final VoidCallback onSubscriptionCheckout;
  final VoidCallback onShowMyQr;
  final VoidCallback onOpenQrScanner;
  final String? cachedLocalPhone;
  final Map<String, dynamic> latestCombinedUserData;
  final Set<String> promptedRequestIds;
  final void Function(FamilyLinkRequest request, Map<String, dynamic> currentUserData) onCheckAndPromptPendingRequest;
  final void Function(List<FamilyLinkRequest> requests) onShowLinkRequestsDrawer;
  final Map<String, dynamic> selfData;
  final VoidCallback onEditProfile;
  final bool isExternalViewer;

  const FamilyTreeAppBar({
    super.key,
    required this.isNavigatingBranch,
    this.activeNode,
    this.viewedSiblingData,
    required this.onPopBranch,
    required this.uid,
    required this.isLifetimeUnlocked,
    required this.onSubscriptionCheckout,
    required this.onShowMyQr,
    required this.onOpenQrScanner,
    this.cachedLocalPhone,
    required this.latestCombinedUserData,
    required this.promptedRequestIds,
    required this.onCheckAndPromptPendingRequest,
    required this.onShowLinkRequestsDrawer,
    required this.selfData,
    required this.onEditProfile,
    this.isExternalViewer = false,
  });

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  Widget _buildTopLeftProfileAvatar(BuildContext context) {
    final photoUrl = (selfData['image_url'] ??
            selfData['photo_url'] ??
            selfData['photoUrl'] ??
            selfData['profile_photo'] ??
            '')
        .toString();
    final name = (selfData['name'] ?? selfData['full_name'] ?? 'ഞാൻ').toString();

    return Padding(
      padding: const EdgeInsets.only(left: 10, top: 8, bottom: 8, right: 2),
      child: Tooltip(
        message: 'പ്രൊഫൈൽ വിവരങ്ങൾ തിരുത്തുക ($name)',
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onEditProfile,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0xFFF7D070), width: 1.8),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFF7D070).withValues(alpha: 0.3),
                      blurRadius: 4,
                      spreadRadius: 0.5,
                    ),
                  ],
                ),
                child: ClipOval(
                  child: photoUrl.isNotEmpty && photoUrl.startsWith('http')
                      ? Image.network(
                          photoUrl,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => FamilyTreeNodeCard.buildAvatarFallback(name),
                        )
                      : FamilyTreeNodeCard.buildAvatarFallback(name),
                ),
              ),
              Positioned(
                bottom: -1,
                right: -1,
                child: Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7D070),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF0F1E36), width: 1.5),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.edit,
                      size: 8,
                      color: Color(0xFF0F1E36),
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

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: const Color(0xFF0F1E36),
      leadingWidth: isNavigatingBranch ? 48 : 52,
      leading: isNavigatingBranch
          ? IconButton(
              icon: const Icon(Icons.arrow_back, color: Color(0xFFF7D070)),
              tooltip: 'മുൻപിലേക്ക് മടങ്ങുക',
              onPressed: onPopBranch,
            )
          : (isExternalViewer
              ? IconButton(
                  icon: const Icon(Icons.arrow_back, color: Color(0xFFF7D070)),
                  tooltip: 'തിരികെ പോകുക',
                  onPressed: () => Navigator.maybePop(context),
                )
              : _buildTopLeftProfileAvatar(context)),
      title: Text(
        isNavigatingBranch
            ? (activeNode != null
                ? '${activeNode!.relationshipTitle}-യുടെ കുടുംബ ശാഖ'
                : (viewedSiblingData?['gender'] == 'male' || viewedSiblingData?['role']?.toString().contains('ആങ്ങള') == true
                    ? 'ആങ്ങളയുടെ കുടുംബ ശാഖ'
                    : 'പെങ്ങളുടെ കുടുംബ ശാഖ'))
            : (isExternalViewer
                ? '${(selfData['name'] != null && selfData['name'] != 'ഞാൻ' && selfData['name'] != 'Self') ? selfData['name'] : 'കുടുംബാംഗം'} എന്നവരുടെ കുടുംബവൃക്ഷം'
                : 'കുടുംബവൃക്ഷം (തത്സമയം)'),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: Color(0xFFF7D070),
          fontWeight: FontWeight.bold,
          fontSize: 16,
          letterSpacing: 0.5,
        ),
      ),
      centerTitle: true,
      actions: [
        // 1. 👑 പേയ്മെന്റ് / പ്രീമിയം ബട്ടൺ (Dedicated ₹51 Lifetime Access)
        TextButton.icon(
          style: TextButton.styleFrom(
            backgroundColor: isLifetimeUnlocked
                ? const Color(0xFF2E7D32).withValues(alpha: 0.18)
                : const Color(0xFFD4AF37).withValues(alpha: 0.18),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          ),
          icon: Icon(
            isLifetimeUnlocked ? Icons.verified_rounded : Icons.workspace_premium,
            color: isLifetimeUnlocked ? const Color(0xFF4CAF50) : const Color(0xFFF7D070),
            size: 16,
          ),
          label: Text(
            isLifetimeUnlocked ? 'അൺലോക്ക്ഡ്' : 'ലൈഫ് ടൈം ₹51',
            style: TextStyle(
              color: isLifetimeUnlocked ? const Color(0xFF4CAF50) : const Color(0xFFF7D070),
              fontWeight: FontWeight.bold,
              fontSize: 11,
            ),
          ),
          onPressed: onSubscriptionCheckout,
        ),
        const SizedBox(width: 4),

        // 2. 📱 സ്വന്തം QR കോഡ് കാണിക്കാൻ
        IconButton(
          icon: const Icon(Icons.qr_code, color: Color(0xFFF7D070), size: 21),
          tooltip: 'എന്റെ QR കോഡ്',
          onPressed: onShowMyQr,
        ),

        // 3. 📷 മറ്റൊരാളെ സ്കാൻ ചെയ്യാൻ (QR Scanner & Quick Linker)
        IconButton(
          icon: const Icon(Icons.qr_code_scanner, color: Color(0xFFF7D070), size: 21),
          tooltip: 'മറ്റൊരാളെ സ്കാൻ ചെയ്യുക',
          onPressed: onOpenQrScanner,
        ),
        const SizedBox(width: 4),

        // 4. 🔔 കുടുംബ ലിങ്കിംഗ് ചാനൽ & അറിയിപ്പുകൾ (Family Link Notification Channel)
        StreamBuilder<List<FamilyLinkRequest>>(
          stream: FamilyLinkService().getPendingRequestsStream(
            currentUid: uid,
            currentPhone: cachedLocalPhone,
          ),
          builder: (context, snap) {
            final requests = snap.data ?? [];
            final count = requests.length;

            if (requests.isNotEmpty && !promptedRequestIds.contains(requests.first.id)) {
              onCheckAndPromptPendingRequest(requests.first, latestCombinedUserData);
            }

            return Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: Icon(
                    count > 0 ? Icons.notifications_active_rounded : Icons.notifications_none_rounded,
                    color: count > 0 ? const Color(0xFFF7D070) : Colors.white70,
                    size: 21,
                  ),
                  tooltip: 'കുടുംബ ലിങ്കിംഗ് അറിയിപ്പുകൾ ($count)',
                  onPressed: () => onShowLinkRequestsDrawer(requests),
                ),
                if (count > 0)
                  Positioned(
                    right: 6,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      decoration: const BoxDecoration(
                        color: Color(0xFFE53935),
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                      child: Text(
                        '$count',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(width: 4),
      ],
    );
  }
}
