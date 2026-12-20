import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/models/models.dart';
import '../../core/backend/canonical_identity.dart';
import '../../models/person_model.dart';
import '../../screens/scan_result_screen.dart';
import '../subscriptions/subscription_page.dart';
import 'branch_navigation_node.dart';
import 'controllers/family_tree_controller.dart';
import 'widgets/qr_scanner_modal_sheet.dart';
import 'widgets/edit_member_bottom_sheet.dart';
import 'widgets/family_tree_app_bar.dart';
import 'widgets/family_tree_dialogs.dart';
import 'widgets/family_tree_content.dart';
import 'services/family_link_service.dart';
import '../../core/services/feature_toggle_service.dart';
import 'disabled_family_tree_placeholder.dart';

/// ⚡ ഏകീകൃത തത്സമയ കുടുംബവൃക്ഷ സ്ക്രീൻ (Realtime Family Tree Screen)
class RealtimeFamilyTreeScreen extends StatefulWidget {
  final String? currentUserId, currentUserRole;
  final bool isMotherAccount;
  final bool showAppBar;
  final PersonModel? viewingUser;
  final PersonModel? targetPerson;
  final Map<String, dynamic>? initialFamilyData;

  const RealtimeFamilyTreeScreen({
    super.key,
    this.currentUserId,
    this.currentUserRole,
    this.isMotherAccount = false,
    this.showAppBar = true,
    this.viewingUser,
    this.targetPerson,
    this.initialFamilyData,
  });

  static String getHusbandSisterKinshipTitle({
    DateTime? wifeDob,
    DateTime? sisterDob,
    int? wifeAge,
    int? sisterAge,
    bool isElder = false,
  }) =>
      FamilyTreeController.getHusbandSisterKinshipTitle(
        wifeDob: wifeDob,
        sisterDob: sisterDob,
        wifeAge: wifeAge,
        sisterAge: sisterAge,
        isElder: isElder,
      );

  @override
  State<RealtimeFamilyTreeScreen> createState() =>
      _RealtimeFamilyTreeScreenState();
}

class _RealtimeFamilyTreeScreenState extends State<RealtimeFamilyTreeScreen> {
  bool _isViewingRelativeUnit = false,
      _isLoading = true,
      _isLifetimeUnlocked = false;
  Map<String, dynamic>? _viewedSiblingData;
  final List<BranchNavigationNode> _branchNavigationStack = [];
  final Set<String> _qrUnlockedPersonIds = {},
      _initializedUids = {},
      _promptedRequestIds = {};
  String? _cachedLocalUid, _cachedLocalPhone;
  Map<String, dynamic> _latestCombinedUserData = {};
  String _viewPerspective = 'auto';
  Timer? _timeoutTimer;
  Map<String, dynamic>? _localSelfOverride,
      _localWifeOverride,
      _localFatherOverride,
      _localMotherOverride,
      _localWifeFatherOverride,
      _localWifeMotherOverride,
      _localStepMotherOverride;
  List<Map<String, dynamic>>? _localSiblingsOverride, _localChildrenOverride;

  @override
  void initState() {
    super.initState();
    try {
      _initTargetOverrides();
      _loadLocalUid();
      _timeoutTimer = Timer(const Duration(milliseconds: 2500), () {
        if (mounted && _isLoading) setState(() => _isLoading = false);
      });
    } catch (e) {
      debugPrint('[RealtimeFamilyTreeScreen] initState error: $e');
    }
  }

  void _initTargetOverrides() {
    if (widget.targetPerson != null) {
      final tp = widget.targetPerson!;
      _localSelfOverride = {
        'id': tp.id,
        'uid': tp.id,
        'name': tp.name,
        'fullName': tp.name,
        'full_name': tp.name,
        'gender': tp.gender,
        'tharavadu': tp.tharavadu,
        'mother_tharavadu': tp.motherTharavadu,
        'father_tharavadu': tp.fatherTharavadu,
        'age': tp.effectiveAge,
        'birth_year': tp.effectiveBirthYear?.toString(),
        'moiety': tp.moiety,
        'photo_url': tp.photoUrl,
        'photoUrl': tp.photoUrl,
        'isCurrentUser': false,
      };

      final fName = FamilyTreeController.findFirstValidString([
        tp.extraData['father_name'],
        tp.extraData['fatherName'],
        tp.extraData['father_full_name'],
        tp.extraData['fatherFullName'],
        if (tp.extraData['father'] is Map) tp.extraData['father']['name'],
        if (tp.extraData['father'] is String &&
            tp.extraData['father'] != 'അച്ഛൻ' &&
            tp.extraData['father'] != 'N/A')
          tp.extraData['father'],
        if (widget.initialFamilyData?['father_name'] != null) widget.initialFamilyData!['father_name'],
        if (widget.initialFamilyData?['father'] is Map) widget.initialFamilyData!['father']['name'],
      ]);
      final fTharavadu = FamilyTreeController.findFirstValidString([
        tp.fatherTharavadu,
        tp.extraData['father_tharavadu'],
        tp.extraData['fatherTharavadu'],
        tp.extraData['fathers_tarawad'],
        tp.extraData['father_clan'],
        tp.extraData['bandhu_tharavadu'],
        if (widget.initialFamilyData?['father_tharavadu'] != null) widget.initialFamilyData!['father_tharavadu'],
      ]);

      if (fName.isNotEmpty || fTharavadu.isNotEmpty) {
        _localFatherOverride = {
          'name': fName.isNotEmpty ? fName : 'അച്ഛൻ',
          'fullName': fName.isNotEmpty ? fName : 'അച്ഛൻ',
          'full_name': fName.isNotEmpty ? fName : 'അച്ഛൻ',
          'father_name': fName.isNotEmpty ? fName : 'അച്ഛൻ',
          'fatherName': fName.isNotEmpty ? fName : 'അച്ഛൻ',
          'tharavadu': fTharavadu,
          'father_tharavadu': fTharavadu,
          'role': 'അച്ഛൻ',
          'gender': 'male',
        };
      }

      final mName = FamilyTreeController.findFirstValidString([
        tp.extraData['mother_name'],
        tp.extraData['motherName'],
        tp.extraData['mother_full_name'],
        tp.extraData['motherFullName'],
        if (tp.extraData['mother'] is Map) tp.extraData['mother']['name'],
        if (tp.extraData['mother'] is String &&
            tp.extraData['mother'] != 'അമ്മ' &&
            tp.extraData['mother'] != 'N/A')
          tp.extraData['mother'],
        if (widget.initialFamilyData?['mother_name'] != null) widget.initialFamilyData!['mother_name'],
        if (widget.initialFamilyData?['mother'] is Map) widget.initialFamilyData!['mother']['name'],
      ]);
      final mTharavadu = FamilyTreeController.findFirstValidString([
        tp.motherTharavadu,
        tp.tharavadu,
        tp.extraData['mother_tharavadu'],
        tp.extraData['motherTharavadu'],
        tp.extraData['mothers_tarawad'],
        tp.extraData['mother_clan'],
        if (widget.initialFamilyData?['mother_tharavadu'] != null) widget.initialFamilyData!['mother_tharavadu'],
      ]);

      if (mName.isNotEmpty || mTharavadu.isNotEmpty) {
        _localMotherOverride = {
          'name': mName.isNotEmpty ? mName : 'അമ്മ',
          'fullName': mName.isNotEmpty ? mName : 'അമ്മ',
          'full_name': mName.isNotEmpty ? mName : 'അമ്മ',
          'mother_name': mName.isNotEmpty ? mName : 'അമ്മ',
          'motherName': mName.isNotEmpty ? mName : 'അമ്മ',
          'tharavadu': mTharavadu,
          'mother_tharavadu': mTharavadu,
          'role': 'അമ്മ',
          'gender': 'female',
          'mother_type': 'biological',
        };
      }
    }
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    super.dispose();
  }

  String get _effectiveUserId =>
      (widget.targetPerson?.id.trim().isNotEmpty == true)
          ? widget.targetPerson!.id.trim()
          : ((widget.currentUserId != null && widget.currentUserId!.trim().isNotEmpty)
              ? widget.currentUserId!.trim()
              : (FirebaseAuth.instance.currentUser?.uid ??
                  _cachedLocalUid ??
                  ''));

  Future<void> _loadLocalUid() async {
    try {
      final p = await SharedPreferences.getInstance();
      final id = p.getString('ft_member_uid') ??
          p.getString('auth_user_id') ??
          p.getString('pending_user_id') ??
          p.getString('user_id');
      final ph = p.getString('phone') ??
          p.getString('user_phone') ??
          p.getString('ft_phone') ??
          p.getString('registered_phone');
      final uid = _effectiveUserId.isNotEmpty ? _effectiveUserId : (id?.trim() ?? '');
      final emailUid = CanonicalIdentity.resolveEmailUid(
        email: FirebaseAuth.instance.currentUser?.email,
      );
      var isPaid = false;
      if (emailUid.isNotEmpty) {
        final product = await FirebaseFirestore.instance
            .collection('product_entitlements')
            .doc('${emailUid}_family_tree')
            .get(const GetOptions(source: Source.server));
        final productData = product.data();
        isPaid = product.exists &&
            productData != null &&
            productData['feature_id'] == 'family_tree' &&
            productData['payment_verified'] == true &&
            productData['verified_by'] == 'SERVER_PAYMENT_VERIFIER' &&
            productData['status']?.toString().toLowerCase().trim() == 'active';
      }
      if (!isPaid && emailUid.isNotEmpty) {
        final entitlement = await FirebaseFirestore.instance
            .collection('subscription_entitlements')
            .doc(emailUid)
            .get(const GetOptions(source: Source.server));
        final data = entitlement.data();
        final expiryValue = data?['expires_at'];
        final expiry = expiryValue is Timestamp
            ? expiryValue.toDate()
            : DateTime.tryParse(expiryValue?.toString() ?? '');
        isPaid = entitlement.exists &&
            data != null &&
            CanonicalIdentity.normalizeEmail(data['email_uid']?.toString()) == emailUid &&
            data['payment_verified'] == true &&
            data['verified_by'] == 'SERVER_PAYMENT_VERIFIER' &&
            data['status']?.toString().toLowerCase().trim() == 'active' &&
            (data['is_lifetime_paid'] == true ||
                (expiry != null && expiry.isAfter(DateTime.now())));
      }
      final savedData = p.getString('ft_member_data'),
          sp = p.getString('ft_view_perspective');
      if (mounted) {
        setState(() {
          if (id != null && id.trim().isNotEmpty) _cachedLocalUid = id.trim();
          if (ph != null && ph.trim().isNotEmpty) _cachedLocalPhone = ph.trim();
          if (isPaid) _isLifetimeUnlocked = true;
          if (sp != null && ['auto', 'husband', 'wife'].contains(sp)) {
            _viewPerspective = sp;
          }
          if (savedData != null) {
            try {
              _latestCombinedUserData =
                  Map<String, dynamic>.from(jsonDecode(savedData));
            } catch (_) {}
          }
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _openSubscriptionCheckout() async {
    final a = FirebaseAuth.instance.currentUser;
    final me = UserProfile(
      id: _effectiveUserId.isNotEmpty ? _effectiveUserId : 'user',
      email: a?.email ?? 'user@kurichiyar.com',
      name: a?.displayName ?? 'ഞാൻ',
      age: 25,
      gender: Gender.male,
      maritalStatus: MaritalStatus.first,
      photoUrl: a?.photoURL ?? '',
      educationCareer: const UserEducationCareer(),
      familyDetails: const UserFamilyDetails(),
      lineageDetails: const UserLineageDetails(),
      accountStatusDetails: const UserAccountStatus(),
    );
    final unlocked = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SubscriptionPage(currentUser: me, isFamilyTreeMode: true),
      ),
    );
    if (mounted && unlocked == true) {
      await _loadLocalUid();
      if (!mounted) return;
      if (!_isLifetimeUnlocked) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('🎉 കുടുംബവൃക്ഷം ലൈഫ് ടൈം ആക്സസ് അൺലോക്ക് ചെയ്യപ്പെട്ടു!'),
          backgroundColor: Color(0xFF1B5E20),
        ),
      );
    }
  }

  void _openQrScanner(BuildContext ctx) => showModalBottomSheet(
        context: ctx,
        isScrollControlled: true,
        backgroundColor: Colors.white,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (bCtx) => QrScannerModalSheet(
          onDataScanned: (raw) {
            Navigator.pop(bCtx);
            _processScanned(raw);
          },
        ),
      );

  void _processScanned(String raw) {
    try {
      final isWife = _viewPerspective == 'wife' || widget.isMotherAccount;
      final self = FamilyTreeController.resolveSelfData(
        const {},
        _latestCombinedUserData,
        isWifePerspective: isWife,
        localOverride: isWife ? _localWifeOverride : _localSelfOverride,
      );
      final p = PersonModel.fromQrString(raw);

      final myTharavadu = (self['tharavadu']?.toString().trim().isNotEmpty == true)
          ? self['tharavadu'].toString().trim()
          : (_latestCombinedUserData['mother_tharavadu_name']?.toString() ??
              _latestCombinedUserData['mother_tharavadu']?.toString() ??
              _latestCombinedUserData['tharavadu']?.toString() ??
              '');
      final myFatherTharavadu = _latestCombinedUserData['father_tharavadu_name']?.toString() ??
          _latestCombinedUserData['father_tharavadu']?.toString() ??
          _latestCombinedUserData['panthi_tharavadu']?.toString() ??
          _latestCombinedUserData['bandhu_tharavadu']?.toString() ??
          '';
      final myMoiety = (self['moiety']?.toString().trim().isNotEmpty == true)
          ? self['moiety'].toString().trim()
          : (_latestCombinedUserData['moiety']?.toString() ??
              _latestCombinedUserData['clanGroup'] ??
              '');

      int? myAge;
      if (self['age'] != null) {
        myAge = self['age'] is int ? self['age'] as int : int.tryParse(self['age'].toString());
      } else if (_latestCombinedUserData['age'] != null) {
        myAge = int.tryParse(_latestCombinedUserData['age'].toString());
      }

      final cur = PersonModel(
        id: _effectiveUserId,
        name: (self['name']?.toString().trim().isNotEmpty == true)
            ? self['name'].toString().trim()
            : (FirebaseAuth.instance.currentUser?.displayName ?? 'ഞാൻ'),
        gender: self['gender']?.toString() ?? (isWife ? 'female' : 'male'),
        age: myAge,
        tharavadu: myTharavadu,
        motherTharavadu: myTharavadu,
        fatherTharavadu: myFatherTharavadu.isNotEmpty ? myFatherTharavadu : null,
        moiety: myMoiety.isNotEmpty ? myMoiety : null,
        isLifetimePaid: _isLifetimeUnlocked,
      );
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              ScanResultScreen(scannedPerson: p, currentUser: cur, rawQrData: raw),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('സ്കാൻ ഡാറ്റ പ്രോസസ്സ് ചെയ്യുന്നതിൽ പിശക്: $e'),
          backgroundColor: const Color(0xFF0F1E36),
        ),
      );
    }
  }

  void _navigateToBranch(BuildContext ctx, Map<String, dynamic> pData,
      {int depth = 1, String? relationshipTitle}) {
    final pId = pData['id']?.toString() ??
        pData['uid']?.toString() ??
        'person_${pData['name'] ?? DateTime.now().millisecondsSinceEpoch}';
    final node = BranchNavigationNode(
      personId: pId,
      personName: pData['name']?.toString() ?? 'ബന്ധു',
      relationshipTitle:
          relationshipTitle ?? pData['role']?.toString() ?? 'ബന്ധു',
      depthLevel: depth,
      tharavadu: pData['tharavadu']?.toString(),
      gender: pData['gender']?.toString(),
      memberData: pData,
    );
    if (!node.canNavigateWithoutQR &&
        !_qrUnlockedPersonIds.contains(node.personId)) {
      showPrivacyLockModal(ctx, node, _effectiveUserId, _cachedLocalPhone,
          onQrScanRequested: () => showModalBottomSheet(
                context: ctx,
                isScrollControlled: true,
                backgroundColor: Colors.white,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                ),
                builder: (sCtx) => QrScannerModalSheet(
                  onDataScanned: (raw) {
                    Navigator.pop(sCtx);
                    setState(() => _qrUnlockedPersonIds.add(node.personId));
                    _navigateToBranch(
                      ctx,
                      node.memberData ?? {
                        'id': node.personId,
                        'name': node.personName,
                        'tharavadu': node.tharavadu,
                        'gender': node.gender,
                        'role': node.relationshipTitle
                      },
                      depth: node.depthLevel,
                      relationshipTitle: node.relationshipTitle,
                    );
                  },
                ),
              ));
      return;
    }
    setState(() {
      _branchNavigationStack.add(node);
      _isViewingRelativeUnit = true;
      _viewedSiblingData = pData;
    });
  }

  void _popBranch() => setState(() {
        if (_branchNavigationStack.isNotEmpty) {
          _branchNavigationStack.removeLast();
        }
        _isViewingRelativeUnit = _branchNavigationStack.isNotEmpty;
        _viewedSiblingData = _branchNavigationStack.isNotEmpty
            ? _branchNavigationStack.last.memberData
            : null;
      });

  void _jumpToBranchLevel(int lvl) => setState(() {
        if (lvl <= 0) {
          _branchNavigationStack.clear();
          _isViewingRelativeUnit = false;
          _viewedSiblingData = null;
        } else if (lvl < _branchNavigationStack.length) {
          _branchNavigationStack.removeRange(lvl, _branchNavigationStack.length);
          _isViewingRelativeUnit = true;
          _viewedSiblingData = _branchNavigationStack.last.memberData;
        }
      });

  void _onMemberSaved(Map<String, dynamic> d, String rKey, bool isC, bool isW) =>
      setState(() {
        final k = rKey.toLowerCase();
        if (k.contains('father')) {
          isW ? _localWifeFatherOverride = d : _localFatherOverride = d;
        } else if (k.contains('step')) {
          _localStepMotherOverride = d;
        } else if (k.contains('mother')) {
          isW ? _localWifeMotherOverride = d : _localMotherOverride = d;
        } else if (k == 'spouse' || (k != 'self' && isW)) {
          _localWifeOverride = d;
        } else {
          _localSelfOverride = d;
        }
      });

  @override
  Widget build(BuildContext context) {
    if (!FeatureToggleService.instance.isFamilyTreeEnabled) {
      return DisabledFamilyTreePlaceholder(showAppBar: widget.showAppBar);
    }
    final uid = _effectiveUserId,
        isWife = _viewPerspective == 'wife' || widget.isMotherAccount;
    final currentAuthUid = FirebaseAuth.instance.currentUser?.uid;
    PersonModel? effectiveVisitor = widget.viewingUser;
    if (effectiveVisitor == null && currentAuthUid != null && currentAuthUid != uid) {
      effectiveVisitor = PersonModel(
        id: currentAuthUid,
        name: FirebaseAuth.instance.currentUser?.displayName ?? 'ഞാൻ',
        gender: 'male',
        tharavadu: '',
      );
    }
    final bool isExternalViewer = effectiveVisitor != null && effectiveVisitor.id != uid;
    final self = FamilyTreeController.resolveSelfData(
      const {},
      _latestCombinedUserData,
      isWifePerspective: isWife,
      localOverride: isWife ? _localWifeOverride : _localSelfOverride,
    );
    return PopScope(
      canPop: !_isViewingRelativeUnit && _branchNavigationStack.isEmpty,
      onPopInvokedWithResult: (didPop, _) => didPop
          ? null
          : ((_isViewingRelativeUnit || _branchNavigationStack.isNotEmpty)
              ? _popBranch()
              : null),
      child: Scaffold(
        backgroundColor: const Color(0xFFFDFBF7),
        appBar: (widget.showAppBar ||
                _isViewingRelativeUnit ||
                _branchNavigationStack.isNotEmpty)
            ? FamilyTreeAppBar(
          isNavigatingBranch:
              _isViewingRelativeUnit || _branchNavigationStack.isNotEmpty,
          activeNode:
              _branchNavigationStack.isNotEmpty ? _branchNavigationStack.last : null,
          viewedSiblingData: _viewedSiblingData,
          onPopBranch: _popBranch,
          uid: uid,
          isLifetimeUnlocked: _isLifetimeUnlocked,
          onSubscriptionCheckout: _openSubscriptionCheckout,
          onShowMyQr: () => showMyQrCodeModal(
            context,
            uid,
            isWifePerspective: isWife,
            selfData: self,
            userData: _latestCombinedUserData,
          ),
          onOpenQrScanner: () => _openQrScanner(context),
          cachedLocalPhone: _cachedLocalPhone,
          latestCombinedUserData: _latestCombinedUserData,
          promptedRequestIds: _promptedRequestIds,
          selfData: self,
          onCheckAndPromptPendingRequest: (req, cData) async {
            if (!_promptedRequestIds.contains(req.id)) {
              _promptedRequestIds.add(req.id);

              // 🧬 കർശന കുറിച്ച്യ പാരമ്പര്യ പരിശോധന: മാതാപിതാക്കളും തറവാടും ഒത്തുപോകുന്നുണ്ടോ?
              final isStrictSibling = await FamilyLinkService().verifySiblingLineage(req, cData);
              if (!isStrictSibling) {
                debugPrint('[FamilyTree] Suppressing popup: Request ${req.id} does not match strict lineage.');
                // അനാവശ്യ വ്യാജ/ഡെമോ റിക്വസ്റ്റുകൾ ഡാറ്റാബേസിൽ 'unrelated_rejected' ആക്കി മാറ്റുന്നു
                await FamilyLinkService().markRequestAsUnrelated(req.id);
                return;
              }

              if (mounted) {
                WidgetsBinding.instance.addPostFrameCallback((_) => mounted
                    ? showLinkRequestDialog(
                        context,
                        req,
                        uid,
                        cData,
                        onAccepted: (sib) => setState(() =>
                            _localSiblingsOverride = [
                              ...(_localSiblingsOverride ?? []),
                              sib
                            ]),
                      )
                    : null);
              }
            }
          },
          onShowLinkRequestsDrawer: (reqs) => showLinkRequestsDrawer(
            context,
            reqs,
            uid,
            _latestCombinedUserData,
            onInviteSibling: () =>
                showSendLinkRequestDialog(context, uid, _latestCombinedUserData),
            onAccepted: (sib) {
              if (mounted) {
                setState(() => _localSiblingsOverride = [
                  ...(_localSiblingsOverride ?? []),
                  sib
                ]);
              }
            },
          ),
          isExternalViewer: isExternalViewer,
          onEditProfile: isExternalViewer
              ? () {}
              : () => showEditMemberBottomSheet(
                  context,
                  uid.isNotEmpty ? uid : 'preview_user',
                  self,
                  roleKey: 'self',
                  roleLabel: 'ഞാൻ',
                  isWifePerspective: isWife,
                  selfData: self,
                  onSaved: _onMemberSaved,
                ),
        )
        : null,
        body: FamilyTreeRealtimeBody(
          uid: uid,
          isLoading: _isLoading,
          currentUserRole: widget.currentUserRole,
          isMotherAccount: widget.isMotherAccount,
          viewPerspective: _viewPerspective,
          viewingUser: effectiveVisitor,
          cachedLocalPhone: _cachedLocalPhone,
          initializedUids: _initializedUids,
          isLifetimeUnlocked: _isLifetimeUnlocked,
          isViewingRelativeUnit: _isViewingRelativeUnit,
          branchNavigationStack: _branchNavigationStack,
          viewedSiblingData: _viewedSiblingData,
          localSelfOverride: _localSelfOverride,
          localWifeOverride: _localWifeOverride,
          localFatherOverride: _localFatherOverride,
          localMotherOverride: _localMotherOverride,
          localWifeFatherOverride: _localWifeFatherOverride,
          localWifeMotherOverride: _localWifeMotherOverride,
          localStepMotherOverride: _localStepMotherOverride,
          localSiblingsOverride: _localSiblingsOverride,
          localChildrenOverride: _localChildrenOverride,
          onPerspectiveChanged: (p) {
            if (mounted) setState(() => _viewPerspective = p);
          },
          onUserDataUpdated: (cData, ph, isPaid) {
            _latestCombinedUserData = cData;
            if (ph != null && _cachedLocalPhone == null) _cachedLocalPhone = ph;
            if (isPaid && !_isLifetimeUnlocked) {
              unawaited(_loadLocalUid());
            }
          },
          onOpenEditSheet: (sCtx, sUid, sData,
                  {required roleKey,
                  required roleLabel,
                  required isWifePerspective,
                  required isCustodian,
                  required connectedSiblings}) =>
              showEditMemberBottomSheet(
            sCtx,
            sUid,
            sData,
            roleKey: roleKey,
            roleLabel: roleLabel,
            isWifePerspective: isWifePerspective,
            isCustodian: isCustodian,
            connectedSiblings: connectedSiblings,
            selfData: self,
            onSaved: _onMemberSaved,
          ),
          onNavigateToBranch: (bCtx, pData,
                  {depth = 1, relationshipTitle}) =>
              _navigateToBranch(bCtx, pData,
                  depth: depth, relationshipTitle: relationshipTitle),
          onPopBranchNavigation: _popBranch,
          onJumpToBranchLevel: _jumpToBranchLevel,
          onAddSibling: (aCtx, s, isMale) => showAddSiblingDialog(
            aCtx,
            uid,
            s,
            isMale,
            _cachedLocalPhone,
            onSiblingAdded: (sib) {
              if (mounted) {
                setState(() => _localSiblingsOverride = [
                  ...(_localSiblingsOverride ?? []),
                  sib
                ]);
              }
            },
          ),
          onAddChild: (cCtx) => showAddChildDialog(
            cCtx,
            uid,
            motherName: isWife ? self['name'] : _latestCombinedUserData['mother_name'],
            motherTharavadu: isWife ? self['tharavadu'] : _latestCombinedUserData['mother_tharavadu_name'],
            onChildAdded: (child) {
              if (mounted) {
                setState(() => _localChildrenOverride = [
                  ...(_localChildrenOverride ?? []),
                  child
                ]);
              }
            },
          ),
        ),
      ),
    );
  }
}
