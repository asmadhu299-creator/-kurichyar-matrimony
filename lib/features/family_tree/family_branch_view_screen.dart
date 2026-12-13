import 'package:flutter/material.dart';
import 'family_branch_model.dart';

/// 🌿 കുടുംബ ശാഖാ കാഴ്ച സ്ക്രീൻ (Family Branch View Screen)
/// ബഹുനില നാവിഗേഷനും (Level 0 Self, Level 1 In-law, Level 2 Distant)
/// പരമ്പരാഗത പ്രൈവസി ലോക്ക് ഗാർഡും സഹിതം.
class FamilyBranchViewScreen extends StatefulWidget {
  final String currentUserName;
  final String? currentUserId;
  final String? currentTharavadu;

  const FamilyBranchViewScreen({
    super.key,
    required this.currentUserName,
    this.currentUserId,
    this.currentTharavadu,
  });

  @override
  State<FamilyBranchViewScreen> createState() => _FamilyBranchViewScreenState();
}

class _FamilyBranchViewScreenState extends State<FamilyBranchViewScreen> {
  // നാവിഗേഷൻ വഴി ട്രാക്ക് ചെയ്യാൻ (Breadcrumbs)
  final List<BranchNavigationNode> _navigationStack = [];
  // ക്യുആർ സ്കാൻ വഴി അൺലോക്ക് ചെയ്ത വ്യക്തികളുടെ ഐഡി ലിസ്റ്റ്
  final Set<String> _qrUnlockedPersonIds = {};

  @override
  void initState() {
    super.initState();
    // തുടക്കത്തിൽ സ്വന്തം പ്രൊഫൈൽ (Level 0)
    _navigationStack.add(
      BranchNavigationNode(
        personId: widget.currentUserId ?? "self_001",
        personName: widget.currentUserName,
        relationshipTitle: "ഞാൻ (Self)",
        depthLevel: 0,
        tharavadu: widget.currentTharavadu ?? "പൂച്ചേരി ചായിമ്മൽ",
      ),
    );
  }

  // അടുത്ത കുടുംബ ശാഖയിലേക്ക് പോകുന്ന ഫംഗ്ഷൻ
  void _navigateToBranch(BranchNavigationNode targetNode) {
    if (targetNode.canNavigateWithoutQR || _qrUnlockedPersonIds.contains(targetNode.personId)) {
      setState(() {
        _navigationStack.add(targetNode);
      });
    } else {
      // പ്രൈവസി ലോക്ക് മുന്നറിയിപ്പ് കാണിക്കുക
      _showPrivacyLockDialog(targetNode);
    }
  }

  // തിരികെ മുൻപത്തെ കുടുംബ ശാഖയിലേക്ക് വരാൻ
  void _popBranch() {
    if (_navigationStack.length > 1) {
      setState(() {
        _navigationStack.removeLast();
      });
    }
  }

  // നിർദ്ദിഷ്ട ലെവലിലേക്ക് നേരിട്ട് ജമ്പ് ചെയ്യാൻ
  void _jumpToBranchLevel(int index) {
    if (index >= 0 && index < _navigationStack.length - 1) {
      setState(() {
        _navigationStack.removeRange(index + 1, _navigationStack.length);
      });
    }
  }

  // സ്വകാര്യതാ മുന്നറിയിപ്പ് ഡയലോഗ്
  void _showPrivacyLockDialog(BranchNavigationNode targetNode) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.lock, color: Colors.amber),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                "സ്വകാര്യതാ സംരക്ഷണം",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.amber.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Row(
                children: [
                  const Icon(Icons.person, color: Color(0xFF0F1E36)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "${targetNode.relationshipTitle}: ${targetNode.personName}",
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.red.shade100,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      "Level ${targetNode.depthLevel}",
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.red.shade900),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              "${targetNode.personName} ഇവരുടെ കുടുംബ വിവരങ്ങൾ കാണാൻ നേരിട്ട് അനുവാദമില്ല.\n\nഅവരുടെ ക്യുആർ കോഡ് നേരിട്ട് സ്കാൻ ചെയ്തോ അല്ലെങ്കിൽ അനുമതി (Link Request) വഴിയോ മാത്രമേ ഈ ശാഖയിലേക്ക് പ്രവേശിക്കാൻ സാധിക്കൂ.",
              style: const TextStyle(fontSize: 13.5, height: 1.4),
            ),
            ],
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        actions: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0F1E36),
                        side: const BorderSide(color: Color(0xFFD4AF37)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.send_rounded, size: 14, color: Color(0xFF8C6D32)),
                      label: const Text('ലിങ്ക് റിക്വസ്റ്റ്', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                      onPressed: () {
                        Navigator.pop(ctx);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text("📨 ${targetNode.personName}-യുടെ കുടുംബത്തിലേക്ക് ലിങ്ക് റിക്വസ്റ്റ് വിജയകരമായി അയച്ചു!"),
                            backgroundColor: const Color(0xFF1B5E20),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD4AF37),
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _handleQrUnlockFlow(targetNode);
                      },
                      icon: const Icon(Icons.qr_code_scanner, color: Colors.black, size: 16),
                      label: const Text(
                        "QR സ്കാൻ",
                        style: TextStyle(color: Colors.black, fontWeight: FontWeight.bold, fontSize: 11.5),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text("റദ്ദാക്കുക", style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // QR സ്കാൻ ചെയ്ത് അൺലോക്ക് ചെയ്യാനുള്ള പ്രക്രിയ
  void _handleQrUnlockFlow(BranchNavigationNode targetNode) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),
              const Icon(Icons.qr_code_scanner, size: 48, color: Color(0xFFD4AF37)),
              const SizedBox(height: 10),
              Text(
                "${targetNode.personName}-യുടെ QR കോഡ് സ്കാൻ ചെയ്യുക",
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                "തറവാട് കുടുംബനാഥന്റെ ആധികാരിക അനുമതി നൽകുന്നതോടെ ശാഖാ വിവരങ്ങൾ തുറക്കപ്പെടും.",
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F1E36),
                    foregroundColor: const Color(0xFFF7D070),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.check_circle_outline, color: Color(0xFFF7D070)),
                  label: const Text(
                    "അനുമതി സ്ഥിരീകരിക്കുക (QR Verified)",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onPressed: () {
                    Navigator.pop(sheetCtx);
                    setState(() {
                      _qrUnlockedPersonIds.add(targetNode.personId);
                      _navigationStack.add(targetNode);
                    });
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text("🎉 ${targetNode.personName}-യുടെ കുടുംബ ശാഖ വിജയകരമായി അൺലോക്ക് ചെയ്യപ്പെട്ടു!"),
                        backgroundColor: const Color(0xFF1B5E20),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentNode = _navigationStack.last;
    final isRoot = _navigationStack.length == 1;

    return PopScope(
      canPop: isRoot,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && !isRoot) {
          _popBranch();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            isRoot ? "എന്റെ കുടുംബവൃക്ഷം" : "${currentNode.personName}ന്റെ കുടുംബ ശാഖ",
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
          ),
          backgroundColor: const Color(0xFF1E1E2C),
          foregroundColor: Colors.white,
          leading: isRoot
              ? null
              : IconButton(
                  icon: const Icon(Icons.arrow_back),
                  onPressed: _popBranch,
                  tooltip: "മുൻപത്തെ ശാഖയിലേക്ക്",
                ),
        ),
        body: Column(
          children: [
            // മുകളിലെ നാവിഗേഷൻ ബാനർ (Breadcrumb Trail)
            if (!isRoot)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                color: Colors.amber.withValues(alpha: 0.15),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.account_tree, size: 20, color: Colors.amber),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            "കാണുന്നത്: ${currentNode.relationshipTitle} (${currentNode.personName})",
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD4AF37),
                            foregroundColor: const Color(0xFF0F1E36),
                            elevation: 1,
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                          ),
                          onPressed: () {
                            setState(() {
                              _navigationStack.removeRange(1, _navigationStack.length);
                            });
                          },
                          icon: const Icon(Icons.arrow_back, size: 14, color: Color(0xFF0F1E36)),
                          label: const Text(
                            "മടങ്ങുക",
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0F1E36)),
                          ),
                        )
                      ],
                    ),
                    const Divider(height: 12),
                    // മൾട്ടി-ലെവൽ ബ്രെഡ്ക്രംബ് ചിപ്പുകൾ
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (int i = 0; i < _navigationStack.length; i++) ...[
                            if (i > 0)
                              const Padding(
                                padding: EdgeInsets.symmetric(horizontal: 4),
                                child: Icon(Icons.chevron_right, size: 16, color: Colors.grey),
                              ),
                            InkWell(
                              onTap: i == _navigationStack.length - 1 ? null : () => _jumpToBranchLevel(i),
                              child: Chip(
                                visualDensity: VisualDensity.compact,
                                backgroundColor: i == _navigationStack.length - 1
                                    ? const Color(0xFF0F1E36)
                                    : Colors.grey.shade200,
                                label: Text(
                                  i == 0 ? "സ്വന്തം" : _navigationStack[i].personName,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: i == _navigationStack.length - 1 ? FontWeight.bold : FontWeight.normal,
                                    color: i == _navigationStack.length - 1 ? const Color(0xFFF7D070) : Colors.black87,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),

            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // നിലവിലെ നോഡ് കാർഡ്
                  _buildMemberCard(
                    name: currentNode.personName,
                    role: currentNode.relationshipTitle,
                    isCentral: true,
                    depthLevel: currentNode.depthLevel,
                    tharavadu: currentNode.tharavadu,
                  ),
                  const SizedBox(height: 24),

                  // ഡെമോ കാർഡുകൾ (ശാഖകൾ പരീക്ഷിക്കാൻ)
                  if (isRoot) ...[
                    const Text(
                      "സഹോദരങ്ങൾ:",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    _buildRelativeItem(
                      name: "സുലോചന",
                      relation: "പെങ്ങൾ",
                      depthBadge: "Level 1 (നേരിട്ട് കാണാം)",
                      badgeColor: Colors.green.shade700,
                      onExplore: () {
                        _navigateToBranch(
                          const BranchNavigationNode(
                            personId: "sister_01",
                            personName: "സുലോചന",
                            relationshipTitle: "പെങ്ങൾ",
                            depthLevel: 1, // പെങ്ങളുടെ കുടുംബത്തിലേക്ക് പോകാൻ അനുവാദമുണ്ട്
                            tharavadu: "പൂച്ചേരി ചായിമ്മൽ",
                          ),
                        );
                      },
                    ),
                    _buildRelativeItem(
                      name: "ചന്ദ്രൻ",
                      relation: "ആങ്ങള (ജ്യേഷ്ഠൻ)",
                      depthBadge: "Level 1 (നേരിട്ട് കാണാം)",
                      badgeColor: Colors.green.shade700,
                      onExplore: () {
                        _navigateToBranch(
                          const BranchNavigationNode(
                            personId: "brother_01",
                            personName: "ചന്ദ്രൻ",
                            relationshipTitle: "ആങ്ങള",
                            depthLevel: 1,
                            tharavadu: "പൂച്ചേരി ചായിമ്മൽ",
                          ),
                        );
                      },
                    ),
                  ] else if (currentNode.depthLevel == 1) ...[
                    const Text(
                      "പെങ്ങളുടെ കുടുംബം (ബന്ധുക്കൾ):",
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    _buildRelativeItem(
                      name: "ബാബു",
                      relation: "അളിയൻ (പെങ്ങളുടെ ഭർത്താവ്)",
                      depthBadge: "Level 1 (അളിയൻ)",
                      badgeColor: Colors.blue.shade700,
                      onExplore: null, // നിലവിൽ ഇവിടെയാണ് ഉള്ളത്
                    ),
                    _buildRelativeItem(
                      name: "അളിയന്റെ പെങ്ങൾ",
                      relation: "അളിയന്റെ സഹോദരി (Distant) • തറവാട്: കരിമ്പുച്ചി കൊടങ്ങേല",
                      depthBadge: "Level 2 (പ്രൈവസി ലോക്ക് 🔒)",
                      badgeColor: Colors.red.shade700,
                      matrimonyBadge: "💍 വിവാഹബന്ധത്തിന് അനുയോജ്യർ (മാതൃ തറവാട് വ്യത്യസ്തം)",
                      onExplore: () {
                        _navigateToBranch(
                          const BranchNavigationNode(
                            personId: "distant_01",
                            personName: "അളിയന്റെ പെങ്ങൾ",
                            relationshipTitle: "അളിയന്റെ സഹോദരി",
                            depthLevel: 2, // ലെവൽ 2 ആയതുകൊണ്ട് പ്രൈവസി ലോക്ക് വരും!
                            tharavadu: "കരിമ്പുച്ചി കൊടങ്ങേല",
                          ),
                        );
                      },
                    ),
                    _buildRelativeItem(
                      name: "വേലായുധൻ (കുട്ടികളില്ലാത്ത ദമ്പതികൾ)",
                      relation: "മക്കളില്ല • മരുമക്കളെ മക്കളായി ചേർക്കില്ല",
                      depthBadge: "ശാഖ അവസാനിക്കുന്നു",
                      badgeColor: Colors.brown.shade700,
                      onExplore: null,
                    ),
                  ] else if (currentNode.depthLevel >= 2) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.amber.shade300),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.verified, color: Colors.green),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              "Level ${currentNode.depthLevel} വിദൂര ശാഖ QR കോഡ് വഴി വിജയകരമായി അൺലോക്ക് ചെയ്യപ്പെട്ടതാണ്.",
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMemberCard({
    required String name,
    required String role,
    required bool isCentral,
    required int depthLevel,
    String? tharavadu,
  }) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isCentral ? const Color(0xFFD4AF37) : Colors.grey.shade300,
          width: isCentral ? 2 : 1,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: const Color(0xFF0F1E36),
              child: Text(
                name.isNotEmpty ? name[0] : 'ബ',
                style: const TextStyle(fontSize: 22, color: Color(0xFFF7D070), fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 8),
            Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            Text(role, style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
            if (tharavadu != null) ...[
              const SizedBox(height: 4),
              Text(
                "തറവാട്: $tharavadu",
                style: const TextStyle(fontSize: 12, color: Color(0xFF0F1E36), fontWeight: FontWeight.w500),
              ),
            ],
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: depthLevel == 0
                    ? Colors.blue.shade50
                    : (depthLevel == 1 ? Colors.green.shade50 : Colors.amber.shade50),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: depthLevel == 0
                      ? Colors.blue.shade300
                      : (depthLevel == 1 ? Colors.green.shade300 : Colors.amber.shade400),
                ),
              ),
              child: Text(
                depthLevel == 0
                    ? "സ്വന്തം കുടുംബം (Level 0)"
                    : (depthLevel == 1 ? "നേരിട്ടുള്ള ബന്ധു (Level 1)" : "വിദൂര ബന്ധു (Level $depthLevel)"),
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: depthLevel == 0
                      ? Colors.blue.shade900
                      : (depthLevel == 1 ? Colors.green.shade900 : Colors.brown.shade800),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRelativeItem({
    required String name,
    required String relation,
    required String depthBadge,
    required Color badgeColor,
    String? matrimonyBadge,
    VoidCallback? onExplore,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: const Color(0xFF0F1E36).withValues(alpha: 0.1),
          child: const Icon(Icons.person_outline, color: Color(0xFF0F1E36)),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                name,
                style: const TextStyle(fontWeight: FontWeight.bold),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: badgeColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                depthBadge,
                style: TextStyle(fontSize: 9.5, color: badgeColor, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("വിളിപ്പേര്: $relation", style: const TextStyle(fontSize: 12)),
            if (matrimonyBadge != null) ...[
              const SizedBox(height: 3),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.green.shade400, width: 0.8),
                ),
                child: Text(
                  matrimonyBadge,
                  style: const TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20)),
                ),
              ),
            ],
          ],
        ),
        trailing: onExplore != null
            ? ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFFF8E1),
                  foregroundColor: const Color(0xFF8C6D32),
                  elevation: 0,
                  side: const BorderSide(color: Color(0xFFD4AF37)),
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                ),
                onPressed: onExplore,
                icon: const Icon(Icons.arrow_forward, size: 14),
                label: const Text("കുടുംബം കാണുക", style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
              )
            : Chip(
                visualDensity: VisualDensity.compact,
                backgroundColor: Colors.grey.shade200,
                label: const Text("ഇവിടെയുണ്ട്", style: TextStyle(fontSize: 11)),
              ),
      ),
    );
  }
}
