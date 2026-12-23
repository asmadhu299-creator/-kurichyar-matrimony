import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/localization/app_lang.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/widgets/matrimony_loading_screen.dart';
import '../../../core/services/network_sync_engine.dart';
import '../../../core/services/feature_toggle_service.dart';
import '../branch_navigation_node.dart';
import '../controllers/family_tree_controller.dart';
import '../services/family_link_service.dart';
import '../services/family_parent_name_resolver.dart';
import 'family_tree_node_card.dart';
import 'family_tree_dialogs.dart';
import 'family_tree_network_banner.dart';
import '../../../models/person_model.dart';

/// 🌿 പ്രധാന കുടുംബവൃക്ഷ കണ്ടന്റ് വിജറ്റ് (Family Tree Content View)
class FamilyTreeContent extends StatefulWidget {
  final String uid;
  final Map<String, dynamic> selfData;
  final Map<String, dynamic> fatherData;
  final Map<String, dynamic> motherData;
  final Map<String, dynamic>? stepMotherData;
  final Map<String, dynamic> spouseData;
  final List<Map<String, dynamic>> childrenList;
  final List<Map<String, dynamic>> siblingsList;
  final bool isLive;
  final bool isWifePerspective;
  final bool isViewingRelativeUnit;
  final List<BranchNavigationNode> branchNavigationStack;
  final Map<String, dynamic>? viewedSiblingData;
  final String viewPerspective;
  final PersonModel? viewingUser;
  final void Function(String perspective) onPerspectiveChanged;
  final void Function(
    BuildContext context,
    String userId,
    Map<String, dynamic> memberData, {
    required String roleKey,
    required String roleLabel,
    required bool isWifePerspective,
    required bool isCustodian,
    required List<Map<String, dynamic>> connectedSiblings,
  }) onOpenEditSheet;
  final void Function(
    BuildContext context,
    Map<String, dynamic> personData, {
    int depth,
    String? relationshipTitle,
  }) onNavigateToBranch;
  final VoidCallback onPopBranchNavigation;
  final void Function(int level) onJumpToBranchLevel;
  final void Function(BuildContext context) onAddSibling;
  final void Function(BuildContext context) onAddChild;

  const FamilyTreeContent({
    super.key,
    required this.uid,
    required this.selfData,
    required this.fatherData,
    required this.motherData,
    this.stepMotherData,
    required this.spouseData,
    required this.childrenList,
    required this.siblingsList,
    this.isLive = true,
    this.isWifePerspective = false,
    required this.isViewingRelativeUnit,
    required this.branchNavigationStack,
    this.viewedSiblingData,
    required this.viewPerspective,
    this.viewingUser,
    required this.onPerspectiveChanged,
    required this.onOpenEditSheet,
    required this.onNavigateToBranch,
    required this.onPopBranchNavigation,
    required this.onJumpToBranchLevel,
    required this.onAddSibling,
    required this.onAddChild,
  });

  @override
  State<FamilyTreeContent> createState() => _FamilyTreeContentState();
}

class _FamilyTreeContentState extends State<FamilyTreeContent> {
  String _kinshipDemoFilter = 'auto';

  static Widget buildTreeLine() {
    return Container(
      width: 2,
      height: 20,
      color: const Color(0xFFD4AF37),
      margin: const EdgeInsets.symmetric(vertical: 5),
    );
  }

  static Widget buildLiveSyncBadge({bool isLive = true}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
      decoration: BoxDecoration(
        color: isLive ? const Color(0xFFE8F5E9) : const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: isLive ? Colors.green.shade300 : const Color(0xFFD4AF37)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              color: isLive ? Colors.green : const Color(0xFFD4AF37),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            isLive
                ? AppStrings.byLang(activeAppLang(), 'ftLiveSynced')
                : AppStrings.byLang(activeAppLang(), 'ftPreviewMode'),
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              color: isLive ? const Color(0xFF1B5E20) : const Color(0xFF8C6D32),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPerspectiveSwitcher() {
    final String selfDisplayName = (widget.selfData['name']?.toString().isNotEmpty == true && widget.selfData['name'] != 'ഞാൻ')
        ? widget.selfData['name']
        : 'ഞാൻ';
    final String spouseDisplayName = (widget.spouseData['name']?.toString().isNotEmpty == true && widget.spouseData['name'] != 'പങ്കാളി')
        ? widget.spouseData['name']
        : 'പങ്കാളി';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.6), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.swap_horiz_rounded, size: 18, color: Color(0xFF8C6D32)),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  AppStrings.of(context, 'ftPerspective', args: {
                    'label': widget.isWifePerspective
                        ? AppStrings.of(context, 'ftWifeMe', args: {'name': spouseDisplayName})
                        : AppStrings.of(context, 'ftHusbandMe', args: {'name': selfDisplayName}),
                  }),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F1E36),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8.0,
            runSpacing: 8.0,
            children: [
              ChoiceChip(
                label: Text(AppStrings.of(context, 'ftAuto'), style: const TextStyle(fontSize: 11)),
                selected: widget.viewPerspective == 'auto',
                selectedColor: const Color(0xFFF7D070),
                onSelected: (val) async {
                  if (val) {
                    widget.onPerspectiveChanged('auto');
                    try {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString('ft_view_perspective', 'auto');
                    } catch (_) {}
                  }
                },
              ),
              ChoiceChip(
                label: Text(
                  AppStrings.of(context, 'ftMeHusband', args: {'name': selfDisplayName}),
                  style: const TextStyle(fontSize: 11),
                ),
                selected: widget.viewPerspective == 'husband',
                selectedColor: const Color(0xFFF7D070),
                onSelected: (val) async {
                  if (val) {
                    widget.onPerspectiveChanged('husband');
                    try {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString('ft_view_perspective', 'husband');
                    } catch (_) {}
                  }
                },
              ),
              ChoiceChip(
                label: Text(
                  AppStrings.of(context, 'ftMeWife', args: {'name': spouseDisplayName}),
                  style: const TextStyle(fontSize: 11),
                ),
                selected: widget.viewPerspective == 'wife',
                selectedColor: const Color(0xFFF7D070),
                onSelected: (val) async {
                  if (val) {
                    widget.onPerspectiveChanged('wife');
                    try {
                      final prefs = await SharedPreferences.getInstance();
                      await prefs.setString('ft_view_perspective', 'wife');
                    } catch (_) {}
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMatrilinealLineageExplainer() {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F8E9),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFA5D6A7), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: const BoxDecoration(
                  color: Color(0xFF2E7D32),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.account_tree_outlined, color: Colors.white, size: 14),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppStrings.of(context, 'ftMatrilinealTitle'),
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1B5E20),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => showMatrilinealInfoDialog(context),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2E7D32),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.info_outline, color: Colors.white, size: 11),
                      SizedBox(width: 3),
                      Text(
                        'വിശദീകരണം',
                        style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'കുട്ടികളുടെ തറവാട് സ്ഥിരമായി സ്വന്തം അമ്മയുടെ (പെറ്റമ്മയുടെ) കുലത്തിൽ മാത്രമാണ് ഉറപ്പിക്കപ്പെടുന്നത്. പിതാവ് പുനർവിവാഹം ചെയ്താലും (ഇളയമ്മ വന്നാലും) മുൻഭാര്യയിലെ മക്കളുടെ തറവാട് ഒരിക്കലും മാറില്ല. രണ്ടാം ഭാര്യയിലെ മക്കൾക്ക് ആ അമ്മയുടെ തറവാടാണ് ലഭിക്കുക.',
            style: TextStyle(
              fontSize: 10.5,
              color: Color(0xFF1B5E20),
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTwoWaySiblingSection(BuildContext context) {
    final bool isUserMale = widget.selfData['gender'] == 'male';
    final bool isExternalViewer = widget.viewingUser != null && widget.viewingUser!.id != widget.uid;
    final primarySiblingLabel = isUserMale ? 'പെങ്ങൾ (സഹോദരി)' : 'ആങ്ങള (സഹോദരൻ)';

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FBF8),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.green.shade200, width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.people_outline, color: Color(0xFF1B5E20), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'സഹോദരങ്ങൾ / $primarySiblingLabel',
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF1B5E20)),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!isExternalViewer) ...[
                const SizedBox(width: 8),
                TextButton.icon(
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    backgroundColor: const Color(0xFFE8F5E9),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  icon: const Icon(Icons.add_link, size: 15, color: Color(0xFF1B5E20)),
                  label: const Text(
                    'ബന്ധിപ്പിക്കുക',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20)),
                  ),
                  onPressed: () => widget.onAddSibling(context),
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),

          if (widget.siblingsList.isEmpty) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.green.shade100),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 20,
                    backgroundColor: Colors.green.shade50,
                    child: Icon(
                      isUserMale ? Icons.woman : Icons.man,
                      color: Colors.green.shade700,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$primarySiblingLabel ചേർത്തിട്ടില്ല',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          AppStrings.of(context, 'ftConnectHint'),
                          style: TextStyle(fontSize: 10.5, color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                  ),
                  if (!isExternalViewer)
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0F1E36),
                        foregroundColor: const Color(0xFFF7D070),
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      onPressed: () => widget.onAddSibling(context),
                      child: const Text('ചേർക്കുക', style: TextStyle(fontSize: 11)),
                    ),
                ],
              ),
            ),
          ] else ...[
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: widget.siblingsList.map((sibling) {
                final sibName = sibling['name']?.toString() ?? 'സഹോദരി/സഹോദരൻ';
                final rawG = (sibling['gender'] ?? '').toString().toLowerCase();
                final rawR = (sibling['role'] ?? sibling['relation'] ?? '').toString().toLowerCase();
                final bool isSibFemale = rawG == 'female' ||
                    rawR.contains('പെങ്ങൾ') ||
                    rawR.contains('ചേച്ചി') ||
                    rawR.contains('അനിയത്തി') ||
                    rawR.contains('sister');
                final sibGender = isSibFemale ? 'female' : 'male';
                final sibTharavadu = sibling['tharavadu']?.toString() ?? widget.selfData['tharavadu'];
                final sibPhoto = sibling['image_url']?.toString();

                return InkWell(
                  onTap: () {
                    widget.onNavigateToBranch(
                      context,
                      sibling,
                      depth: 1,
                      relationshipTitle: isSibFemale ? 'പെങ്ങൾ' : 'ആങ്ങള',
                    );
                  },
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 160,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.04),
                          blurRadius: 6,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: const Color(0xFFF3EAD8),
                          backgroundImage: (sibPhoto != null && sibPhoto.startsWith('http'))
                              ? NetworkImage(sibPhoto)
                              : null,
                          child: (sibPhoto == null)
                              ? Icon(isSibFemale ? Icons.woman : Icons.man, color: const Color(0xFF8C6D32))
                              : null,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          sibName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                        ),
                        Builder(
                          builder: (context) {
                            final bool isExternalViewer = widget.viewingUser != null && widget.viewingUser!.id != widget.uid;
                            final String sibKinship;
                            if (isExternalViewer) {
                              sibKinship = FamilyTreeController.resolveVisitorCallingTerm(
                                visitor: widget.viewingUser!,
                                targetRole: 'sibling',
                                targetGender: sibGender,
                                targetTharavadu: sibTharavadu?.toString() ?? widget.selfData['tharavadu']?.toString() ?? '',
                                targetFatherTharavadu: widget.fatherData['tharavadu']?.toString(),
                                targetAge: sibling['age'] is int ? sibling['age'] : null,
                                visitorAge: widget.viewingUser!.effectiveAge,
                                targetName: sibName,
                              );
                            } else {
                              final storedTitle = sibling['kinship_title']?.toString();
                              final isInvalidTitle = storedTitle == null ||
                                  storedTitle.isEmpty ||
                                  (isSibFemale && (storedTitle == 'ചേട്ടൻ' || storedTitle == 'അനിയൻ' || storedTitle == 'ആങ്ങള')) ||
                                  (!isSibFemale && (storedTitle == 'ചേച്ചി' || storedTitle == 'അനിയത്തി' || storedTitle == 'പെങ്ങൾ'));

                              if (!isInvalidTitle) {
                                sibKinship = storedTitle;
                              } else {
                                sibKinship = FamilyLinkService.resolveExactSiblingLabel(
                                  isSiblingFemale: isSibFemale,
                                  siblingAgeOrDob: sibling['dob'] ?? sibling['age'],
                                  viewerAgeOrDob: widget.selfData['dob'] ?? widget.selfData['age'],
                                  relativeRank: sibling['relative_rank'] ?? sibling['relativeRank'],
                                );
                              }
                            }
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  margin: const EdgeInsets.only(top: 2, bottom: 2),
                                  decoration: BoxDecoration(
                                    color: isExternalViewer ? const Color(0xFFE8F5E9) : const Color(0xFF0F1E36),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: isExternalViewer ? const Color(0xFF2E7D32) : const Color(0xFFF7D070),
                                      width: 0.8,
                                    ),
                                  ),
                                  child: Text(
                                    isExternalViewer ? 'വിളിപ്പേര്: $sibKinship' : sibKinship,
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      fontWeight: FontWeight.bold,
                                      color: isExternalViewer ? const Color(0xFF1B5E20) : const Color(0xFFF7D070),
                                    ),
                                  ),
                                ),
                                // 🟢 Lineage Verification Status Indicator
                                Builder(
                                  builder: (context) {
                                    final lineageStatus = sibling['lineage_status']?.toString();
                                    final isVerified = lineageStatus == 'verified' || sibling['is_lineage_verified'] == true;
                                    return Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                                      margin: const EdgeInsets.only(bottom: 2),
                                      decoration: BoxDecoration(
                                        color: isVerified ? Colors.green.shade50 : Colors.amber.shade50,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: isVerified ? Colors.green.shade300 : Colors.amber.shade400,
                                          width: 0.6,
                                        ),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            isVerified ? Icons.verified : Icons.hourglass_top_rounded,
                                            size: 9,
                                            color: isVerified ? Colors.green.shade700 : Colors.amber.shade800,
                                          ),
                                          const SizedBox(width: 2),
                                          Text(
                                            isVerified ? 'ശരിവച്ച പാരമ്പര്യം' : 'പരിശോധനയിൽ',
                                            style: TextStyle(
                                              fontSize: 8,
                                              fontWeight: FontWeight.w600,
                                              color: isVerified ? Colors.green.shade800 : Colors.amber.shade900,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                              ],
                            );
                          },
                        ),
                        Text(
                          sibTharavadu.isNotEmpty ? sibTharavadu : 'തറവാട് ചേർത്തിട്ടില്ല',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 9, color: Colors.grey.shade700),
                        ),
                        const SizedBox(height: 6),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0F1E36),
                              foregroundColor: const Color(0xFFF7D070),
                              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                              minimumSize: const Size(double.infinity, 28),
                              elevation: 0,
                            ),
                            icon: const Icon(Icons.account_tree_outlined, size: 11, color: Color(0xFFF7D070)),
                            label: Text(
                              AppStrings.of(context, 'ftExploreBranch'),
                              style: const TextStyle(color: Color(0xFFF7D070), fontSize: 8, fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onPressed: () {
                              final isFemale = (sibling['gender'] ?? 'female').toString().toLowerCase() == 'female' ||
                                  (sibling['role'] ?? '').toString().contains('പെങ്ങൾ') ||
                                  (sibling['relation'] ?? '').toString().contains('പെങ്ങൾ');
                              widget.onNavigateToBranch(
                                context,
                                sibling,
                                depth: 1,
                                relationshipTitle: isFemale ? 'പെങ്ങൾ' : 'ആങ്ങള',
                              );
                            },
                          ),
                        ),
                        if (!isExternalViewer) ...[
                          const SizedBox(height: 4),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: const Color(0xFF0F1E36),
                                side: const BorderSide(color: Color(0xFF8C6D32), width: 0.8),
                                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                minimumSize: const Size(double.infinity, 26),
                              ),
                              icon: const Icon(Icons.edit, size: 10, color: Color(0xFF8C6D32)),
                              label: const Text(
                                'വിവരങ്ങൾ തിരുത്തുക',
                                style: TextStyle(fontSize: 8.5, fontWeight: FontWeight.bold),
                              ),
                              onPressed: () {
                                widget.onOpenEditSheet(
                                  context,
                                  widget.uid,
                                  sibling,
                                  roleKey: 'sibling',
                                  roleLabel: sibGender == 'female' ? 'സഹോദരി' : 'സഹോദരൻ',
                                  isWifePerspective: widget.isWifePerspective,
                                  isCustodian: false,
                                  connectedSiblings: widget.siblingsList,
                                );
                              },
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChildrenSection(BuildContext context) {
    final bool isExternalViewer = widget.viewingUser != null && widget.viewingUser!.id != widget.uid;
    final strNoChildrenBranchEnd = AppStrings.of(context, 'ftNoChildrenBranchEnd');
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              AppStrings.of(context, 'ftChildren'),
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.brown),
            ),
            if (!isExternalViewer)
              IconButton(
                icon: const Icon(Icons.add_circle, color: Color(0xFF8C6D32), size: 18),
                tooltip: 'മക്കളെ ചേർക്കുക',
                onPressed: () => widget.onAddChild(context),
              ),
          ],
        ),
        const SizedBox(height: 6),
        if (widget.childrenList.isEmpty) ...[
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F3E9),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: Colors.brown.shade200, width: 0.8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.remove_circle_outline, size: 14, color: Colors.brown),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    strNoChildrenBranchEnd,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.brown),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ] else ...[
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: widget.childrenList.map((child) {
              return FamilyTreeNodeCard(
                userId: widget.uid,
                roleKey: 'child',
                roleLabel: child['gender'] == 'female' ? 'മകൾ' : 'മകൻ',
                memberData: child,
                selfData: widget.selfData,
                isSelf: false,
                isWifePerspective: widget.isWifePerspective,
                isExternalViewer: isExternalViewer,
              );
            }).toList(),
          ),
        ],
      ],
    );
  }

  Widget _buildKinshipTerminologyCard() {
    final bool isUserFemale = widget.selfData['gender'] == 'female';
    final wifeData = isUserFemale ? widget.selfData : widget.spouseData;
    final wifeDob = FamilyTreeController.tryParseDate(wifeData['dob']);
    final sisterDob = widget.siblingsList.isNotEmpty ? FamilyTreeController.tryParseDate(widget.siblingsList.first['dob']) : null;
    final int wifeAge = (wifeData['age'] is int ? wifeData['age'] as int : null) ?? 26;
    final int sisterAge = widget.siblingsList.isNotEmpty && widget.siblingsList.first['age'] is int
        ? (widget.siblingsList.first['age'] as int)
        : 30;

    final String resolvedTitle = FamilyTreeController.getHusbandSisterKinshipTitle(
      wifeDob: wifeDob,
      sisterDob: sisterDob,
      wifeAge: wifeAge > 0 ? wifeAge : null,
      sisterAge: sisterAge > 0 ? sisterAge : null,
      isElder: _kinshipDemoFilter == 'elder',
    );
    final bool isOlder = _kinshipDemoFilter == 'younger' ? false : (resolvedTitle == 'അമ്മായി');

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF9),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.family_restroom, color: Color(0xFF8C6D32), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  AppStrings.of(context, 'ftKinshipRuleTitle'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F1E36)),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const Divider(height: 16),
          Text(
            AppStrings.of(context, 'ftInLawDemoLabel'),
            style: TextStyle(fontSize: 12, color: Colors.grey.shade800, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                ChoiceChip(
                  label: Text(AppStrings.of(context, 'ftAutoCompare'), style: const TextStyle(fontSize: 11)),
                  selected: _kinshipDemoFilter == 'auto',
                  selectedColor: const Color(0xFFF7D070),
                  onSelected: (val) {
                    if (val) setState(() => _kinshipDemoFilter = 'auto');
                  },
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('മൂത്തയാൾ (അമ്മായി)', style: TextStyle(fontSize: 11)),
                  selected: _kinshipDemoFilter == 'elder',
                  selectedColor: const Color(0xFFF7D070),
                  onSelected: (val) {
                    if (val) setState(() => _kinshipDemoFilter = 'elder');
                  },
                ),
                const SizedBox(width: 6),
                ChoiceChip(
                  label: const Text('ഇളയയാൾ (നാത്തൂൻ)', style: TextStyle(fontSize: 11)),
                  selected: _kinshipDemoFilter == 'younger',
                  selectedColor: const Color(0xFFF7D070),
                  onSelected: (val) {
                    if (val) setState(() => _kinshipDemoFilter = 'younger');
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isOlder ? const Color(0xFF0F1E36) : const Color(0xFFD4AF37),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  resolvedTitle,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isOlder ? const Color(0xFFF7D070) : const Color(0xFF0F1E36),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isOlder
                      ? 'ഭർത്താവിന്റെ ചേച്ചി (പ്രായത്തിൽ മൂത്തയാൾ) ആയതിനാൽ "അമ്മായി" എന്ന് സംബോധന ചെയ്യുന്നു.'
                      : 'ഭർത്താവിന്റെ അനിയത്തി (പ്രായത്തിൽ ഇളയയാൾ) ആയതിനാൽ "നാത്തൂൻ" എന്ന് സംബോധന ചെയ്യുന്നു.',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F3E9),
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Text(
              'നിയമം: ഭാര്യയുടെ പ്രായത്തേക്കാൾ കൂടുതൽ പ്രായമുള്ള ഭർത്താവിന്റെ സഹോദരി "അമ്മായി" സ്ഥാനത്തും, ഇളയ സഹോദരി "നാത്തൂൻ" സ്ഥാനത്തുമാണ് വരുന്നത്.',
              style: TextStyle(fontSize: 10, color: Colors.brown),
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(Icons.account_tree_outlined, color: Color(0xFF8C6D32), size: 16),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  AppStrings.of(context, 'ftAncestralHierarchy'),
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF0F1E36)),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F3E9),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE8DFD1)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F1E36),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text('പുരുഷൻ', style: TextStyle(color: Color(0xFFF7D070), fontSize: 9.5, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'അച്ചാച്ചൻ (മുത്തശ്ശൻ) → തടിയച്ചൻ (മൂത്ത സഹോദരൻ) → പൂപ്പൻ (കാരണവർ / മുതുമുത്തശ്ശൻ)',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF263238)),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1B5E20),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text('സ്ത്രീ', style: TextStyle(color: Colors.white, fontSize: 9.5, fontWeight: FontWeight.bold)),
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'അച്ചമ്മ (മുത്തശ്ശി) → തടിയമ്മ (മൂത്ത സഹോദരി) → ചാച്ചി (കാരണവത്തി / മുതുമുത്തശ്ശി)',
                        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF263238)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRelativeUnitView(BuildContext context) {
    final currentNode = widget.branchNavigationStack.isNotEmpty ? widget.branchNavigationStack.last : null;
    final int currentDepth = currentNode?.depthLevel ?? 1;
    final bool isDistantInLaw = currentDepth >= 2;
    final siblingData = widget.viewedSiblingData ?? {};

    final bool isUserMale = widget.selfData['gender'] == 'male';
    final reciprocalReturnTitle = isUserMale ? 'ആങ്ങള (സഹോദരൻ)' : 'പെങ്ങൾ (സഹോദരി)';
    final sibName = currentNode?.personName ?? siblingData['name'] ?? 'സഹോദരി';

    final bool isSiblingFemale = (siblingData['gender'] ?? 'female').toString().toLowerCase() == 'female' ||
        (siblingData['role'] ?? '').toString().contains('പെങ്ങൾ') ||
        (siblingData['relation'] ?? '').toString().contains('പെങ്ങൾ');

    final String branchTitle = isDistantInLaw
        ? '${currentNode?.relationshipTitle ?? 'അളിയൻ'}-യുടെ കുടുംബ ശാഖ'
        : (isSiblingFemale ? 'പെങ്ങളുടെ കുടുംബ ശാഖ' : 'ആങ്ങളയുടെ കുടുംബ ശാഖ');
    final String branchSubtitle = isDistantInLaw
        ? 'Viewing In-law Branch (Level $currentDepth)'
        : (isSiblingFemale ? 'Viewing Sister\'s Branch' : 'Viewing Brother\'s Branch');

    final String spouseCallingTitle = isSiblingFemale
        ? 'അളിയൻ'
        : (isUserMale ? 'ജ്യേഷ്ഠത്തി / അനുജത്തി' : 'നാത്തൂൻ');
    final String spouseKinshipBadge = isSiblingFemale
        ? 'നിങ്ങളുമായുള്ള ബന്ധം: അളിയൻ'
        : (isUserMale ? 'ആങ്ങളയുടെ ഭാര്യ' : 'നിങ്ങളുമായുള്ള ബന്ധം: നാത്തൂൻ');

    final sibSpouse = (siblingData['spouse'] as Map<String, dynamic>?) ?? {
      'name': isSiblingFemale ? 'അളിയൻ' : 'ഭാര്യ',
      'tharavadu': '',
      'gender': isSiblingFemale ? 'male' : 'female',
      'role': isSiblingFemale ? 'ഭർത്താവ്' : 'ഭാര്യ',
      'is_placeholder': true,
    };

    final rawChildren = (siblingData['children'] as List?) ?? [];
    final bool isMarkedChildless = siblingData['is_childless'] == true ||
        siblingData['has_no_children'] == true ||
        siblingData['has_children'] == false;

    final List sibChildren = isMarkedChildless ? [] : rawChildren;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F1E36), Color(0xFF1B3A60)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.15),
                  blurRadius: 8,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              InkWell(
                                onTap: () => widget.onJumpToBranchLevel(0),
                                borderRadius: BorderRadius.circular(6),
                                child: const Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(Icons.home_outlined, color: Color(0xFFF7D070), size: 15),
                                    SizedBox(width: 4),
                                    Text(
                                      'എന്റെ വൃക്ഷം',
                                      style: TextStyle(
                                        color: Color(0xFFF7D070),
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        decoration: TextDecoration.underline,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (widget.branchNavigationStack.isEmpty) ...[
                                const SizedBox(width: 6),
                                const Icon(Icons.arrow_forward_ios, color: Colors.white54, size: 10),
                                const SizedBox(width: 6),
                                Text(
                                  '$branchTitle ($sibName)',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ] else ...[
                                for (int i = 0; i < widget.branchNavigationStack.length; i++) ...[
                                  const SizedBox(width: 6),
                                  const Icon(Icons.arrow_forward_ios, color: Colors.white54, size: 10),
                                  const SizedBox(width: 6),
                                  if (i == widget.branchNavigationStack.length - 1)
                                    Text(
                                      '${widget.branchNavigationStack[i].relationshipTitle} (${widget.branchNavigationStack[i].personName})',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    )
                                  else
                                    InkWell(
                                      onTap: () => widget.onJumpToBranchLevel(i + 1),
                                      borderRadius: BorderRadius.circular(6),
                                      child: Text(
                                        '${widget.branchNavigationStack[i].relationshipTitle} (${widget.branchNavigationStack[i].personName})',
                                        style: const TextStyle(
                                          color: Color(0xFFF7D070),
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                          decoration: TextDecoration.underline,
                                        ),
                                      ),
                                    ),
                                ],
                              ],
                            ],
                          ),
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
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.arrow_back, size: 13, color: Color(0xFF0F1E36)),
                        label: const Text(
                          '← എന്റെ വൃക്ഷത്തിലേക്ക് മടങ്ങുക',
                          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0F1E36)),
                        ),
                        onPressed: () => widget.onJumpToBranchLevel(0),
                      ),
                    ],
                  ),
                ),
                const Divider(color: Colors.white24, height: 1),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFD4AF37).withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
                        ),
                        child: const Icon(Icons.account_tree_rounded, color: Color(0xFFF7D070), size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    '$branchTitle ($branchSubtitle)',
                                    style: const TextStyle(
                                      color: Color(0xFFF7D070),
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13.5,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (currentDepth >= 2) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.shade700,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.lock_open_rounded, size: 10, color: Colors.white),
                                        SizedBox(width: 3),
                                        Text(
                                          'QR Unlocked',
                                          style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              isDistantInLaw
                                  ? AppStrings.of(context, 'ftBranchLevelInfo', args: {'name': sibName, 'depth': '$currentDepth'})
                                  : '$sibName-യുടെ കുടുംബ ശാഖയിലൂടെയുള്ള സഞ്ചാരം • നിങ്ങളുടെ കാഴ്ചപ്പാടിലുള്ള ബന്ധുത്വങ്ങൾ',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10.5,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFD4AF37),
                        foregroundColor: const Color(0xFF0F1E36),
                        elevation: 2,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                      icon: const Icon(Icons.arrow_back_rounded, size: 18, color: Color(0xFF0F1E36)),
                      label: Text(
                        widget.branchNavigationStack.length > 1
                            ? AppStrings.of(context, 'ftBackPrevBranch')
                            : AppStrings.of(context, 'ftBackMyTree'),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12.5,
                          color: Color(0xFF0F1E36),
                        ),
                      ),
                      onPressed: widget.onPopBranchNavigation,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(bottom: 16),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF9E6),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFD4AF37), width: 1.0),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.family_restroom, color: Color(0xFF8C6D32), size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        AppStrings.of(context, 'ftFromYourPerspective'),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F1E36)),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  isSiblingFemale
                      ? AppStrings.of(context, 'ftPerspectiveNotes1')
                      : AppStrings.of(context, 'ftPerspectiveNotes2'),
                  style: const TextStyle(fontSize: 11, color: Color(0xFF3E2723), height: 1.4, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          Text(
            AppStrings.of(context, 'ftParents'),
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.brown),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 10,
            children: [
              FamilyTreeNodeCard(
                userId: widget.uid,
                roleKey: 'father',
                roleLabel: 'അച്ഛൻ',
                memberData: widget.fatherData,
                selfData: widget.selfData,
                isSelf: false,
                isWifePerspective: widget.isWifePerspective,
                connectedSiblings: [siblingData],
                customCallingTitle: widget.viewingUser != null
                    ? FamilyTreeController.resolveVisitorCallingTerm(
                        visitor: widget.viewingUser!,
                        targetRole: 'father',
                        targetGender: 'male',
                        targetTharavadu: widget.fatherData['tharavadu']?.toString() ?? widget.selfData['father_tharavadu']?.toString() ?? '',
                        targetAge: widget.fatherData['age'] is int ? widget.fatherData['age'] : null,
                        visitorAge: widget.viewingUser!.effectiveAge,
                      )
                    : null,
                isExternalViewer: widget.viewingUser != null && widget.viewingUser!.id != widget.uid,
              ),
              FamilyTreeNodeCard(
                userId: widget.uid,
                roleKey: 'mother',
                roleLabel: 'അമ്മ',
                memberData: widget.motherData,
                selfData: widget.selfData,
                isSelf: false,
                isWifePerspective: widget.isWifePerspective,
                connectedSiblings: [siblingData],
                customCallingTitle: widget.viewingUser != null
                    ? FamilyTreeController.resolveVisitorCallingTerm(
                        visitor: widget.viewingUser!,
                        targetRole: 'mother',
                        targetGender: 'female',
                        targetTharavadu: widget.motherData['tharavadu']?.toString() ?? widget.selfData['mother_tharavadu']?.toString() ?? widget.selfData['tharavadu']?.toString() ?? '',
                        targetAge: widget.motherData['age'] is int ? widget.motherData['age'] : null,
                        visitorAge: widget.viewingUser!.effectiveAge,
                      )
                    : null,
                isExternalViewer: widget.viewingUser != null && widget.viewingUser!.id != widget.uid,
              ),
            ],
          ),
          buildTreeLine(),
          Text(
            isSiblingFemale ? '$sibName & ഭർത്താവ് ($spouseCallingTitle)' : '$sibName & ഭാര്യ ($spouseCallingTitle)',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.brown),
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 14,
            runSpacing: 10,
            children: [
              FamilyTreeNodeCard(
                userId: widget.uid,
                roleKey: 'sibling_self',
                roleLabel: isSiblingFemale ? 'പെങ്ങൾ (സഹോദരി)' : 'ആങ്ങള (സഹോദരൻ)',
                memberData: siblingData,
                selfData: widget.selfData,
                isSelf: false,
                isWifePerspective: widget.isWifePerspective,
                onEdit: () {
                  widget.onOpenEditSheet(
                    context,
                    widget.uid,
                    siblingData,
                    roleKey: 'sibling_self',
                    roleLabel: isSiblingFemale ? 'പെങ്ങൾ' : 'ആങ്ങള',
                    isWifePerspective: widget.isWifePerspective,
                    isCustodian: false,
                    connectedSiblings: widget.siblingsList,
                  );
                },
              ),
              FamilyTreeNodeCard(
                userId: widget.uid,
                roleKey: 'sibling_spouse',
                roleLabel: spouseCallingTitle,
                memberData: sibSpouse,
                selfData: widget.selfData,
                isSelf: false,
                isWifePerspective: widget.isWifePerspective,
                customKinshipBadge: spouseKinshipBadge,
                customCallingTitle: spouseCallingTitle,
                onExploreBranch: () {
                  widget.onNavigateToBranch(
                    context,
                    sibSpouse,
                    depth: (currentNode?.depthLevel ?? 1) + 1,
                    relationshipTitle: spouseCallingTitle,
                  );
                },
              ),
            ],
          ),
          buildTreeLine(),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF9E6),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: const Color(0xFF0F1E36),
                  child: Text(
                    isUserMale ? 'ആ' : 'പെ',
                    style: const TextStyle(color: Color(0xFFF7D070), fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.of(context, 'ftReturnTo', args: {'title': reciprocalReturnTitle, 'name': '${widget.selfData['name']}'}),
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F1E36)),
                      ),
                      Text(
                        AppStrings.of(context, 'ftTharavaduLabel', args: {'name': '${widget.selfData['tharavadu']}'}),
                        style: TextStyle(fontSize: 11, color: Colors.brown.shade800),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0F1E36),
                    foregroundColor: const Color(0xFFF7D070),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: const Icon(Icons.arrow_back, size: 14),
                  label: Text(widget.branchNavigationStack.length > 1 ? 'മുൻപിലേക്ക്' : 'മടങ്ങുക', style: const TextStyle(fontSize: 11)),
                  onPressed: widget.onPopBranchNavigation,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          if (sibChildren.isNotEmpty) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.child_care_rounded, color: Colors.brown.shade700, size: 18),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    isSiblingFemale
                        ? 'സഹോദരിയുടെ മക്കൾ (മരുമകൻ & മരുമകൾ)'
                        : AppStrings.of(context, 'ftSiblingChildren'),
                    style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.brown),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 12,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: sibChildren.map((c) {
                final cMap = Map<String, dynamic>.from(c as Map);
                final bool isMaleChild = (cMap['gender'] ?? 'male').toString().toLowerCase() == 'male';

                final String childCallingTitle = isSiblingFemale
                    ? (isMaleChild ? 'മരുമകൻ' : 'മരുമകൾ')
                    : (isUserMale ? (isMaleChild ? 'മകൻ' : 'മകൾ') : (isMaleChild ? 'മരുമകൻ' : 'മരുമകൾ'));

                final String childBadge = isSiblingFemale
                    ? (isMaleChild ? 'നിങ്ങളുമായുള്ള ബന്ധം: മരുമകൻ' : 'നിങ്ങളുമായുള്ള ബന്ധം: മരുമകൾ')
                    : (isMaleChild ? 'ആങ്ങളയുടെ മകൻ' : 'ആങ്ങളയുടെ മകൾ');

                final childTharavadu = cMap['tharavadu'] ??
                    (isSiblingFemale ? (siblingData['tharavadu'] ?? widget.motherData['tharavadu']) : sibSpouse['tharavadu']);

                final enrichedChild = {
                  ...cMap,
                  'tharavadu': childTharavadu,
                  'lineage_note': isSiblingFemale ? 'പെങ്ങളുടെ തറവാട് (മാതൃവംശ അവകാശി)' : null,
                };

                return FamilyTreeNodeCard(
                  userId: widget.uid,
                  roleKey: 'child',
                  roleLabel: childCallingTitle,
                  memberData: enrichedChild,
                  selfData: widget.selfData,
                  isSelf: false,
                  isWifePerspective: widget.isWifePerspective,
                  customKinshipBadge: childBadge,
                  customCallingTitle: childCallingTitle,
                );
              }).toList(),
            ),
          ] else ...[
            Container(
              margin: const EdgeInsets.symmetric(vertical: 8),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF7F3E9),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.brown.shade200, width: 0.8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.remove_circle_outline, size: 15, color: Colors.brown.shade600),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      AppStrings.of(context, 'ftCoupleNoChildrenEnd', args: {'name': sibName}),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: Colors.brown.shade800,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          if (isSiblingFemale) ...[
            Builder(builder: (ctx) {
              final String inlawSisterTharavadu = (sibSpouse['tharavadu'] ?? 'കരിമ്പുച്ചി കൊടങ്ങേല').toString().trim();
              final String userMaternalTharavadu = (widget.selfData['tharavadu'] ?? widget.motherData['tharavadu'] ?? 'പൂച്ചേരി ചായിമ്മൽ').toString().trim();
              final bool isSameMaternalTharavadu = inlawSisterTharavadu.isNotEmpty &&
                  userMaternalTharavadu.isNotEmpty &&
                  inlawSisterTharavadu.toLowerCase() == userMaternalTharavadu.toLowerCase();
              final bool isEligibleForMatrimony = !isSameMaternalTharavadu;

              return Container(
                width: double.infinity,
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFD4AF37).withValues(alpha: 0.5)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Icon(Icons.shield_outlined, size: 16, color: Colors.red.shade800),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                AppStrings.of(context, 'ftDistantInLaws'),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F1E36)),
                              ),
                              Text(
                                AppStrings.of(context, 'ftDistantInLawsSub'),
                                style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xFF0F1E36),
                        child: Text('സു', style: TextStyle(color: Color(0xFFF7D070), fontWeight: FontWeight.bold)),
                      ),
                      title: Row(
                        children: [
                          const Flexible(
                            child: Text(
                              'സുമതി (അളിയന്റെ പെങ്ങൾ)',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (isEligibleForMatrimony)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8F5E9),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.green.shade400, width: 0.8),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.favorite_rounded, size: 10, color: Color(0xFF2E7D32)),
                                  SizedBox(width: 3),
                                  Text(
                                    'വിവാഹബന്ധത്തിന് അനുയോജ്യർ',
                                    style: TextStyle(fontSize: 9, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20)),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 2),
                          Text(
                            AppStrings.of(context, 'ftLevelTag', args: {'name': inlawSisterTharavadu}),
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isEligibleForMatrimony
                                ? 'മാതൃ തറവാട് വ്യത്യസ്തമായതിനാൽ കുറിച്ച്യർ പാരമ്പര്യപ്രകാരം വിവാഹബന്ധത്തിന് അനുയോജ്യർ'
                                : 'ഒരേ മാതൃ തറവാട് (സഗോത്ര വിവാഹം നിഷിദ്ധം)',
                            style: TextStyle(
                              fontSize: 9.5,
                              color: isEligibleForMatrimony ? const Color(0xFF2E7D32) : Colors.red.shade700,
                              fontStyle: FontStyle.italic,
                            ),
                          ),
                        ],
                      ),
                      trailing: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFF8E1),
                          foregroundColor: const Color(0xFF8C6D32),
                          elevation: 0,
                          side: const BorderSide(color: Color(0xFFD4AF37)),
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        icon: const Icon(Icons.lock_outline, size: 14),
                        label: const Text('കുടുംബം കാണുക', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        onPressed: () {
                          widget.onNavigateToBranch(
                            context,
                            {
                              'id': 'inlaw_sister_${sibSpouse['name'] ?? '01'}',
                              'name': 'സുമതി',
                              'relation': 'അളിയന്റെ പെങ്ങൾ',
                              'role': 'അളിയന്റെ പെങ്ങൾ',
                              'tharavadu': inlawSisterTharavadu,
                              'gender': 'female',
                              'phone': '9847123999',
                            },
                            depth: 2,
                            relationshipTitle: 'അളിയന്റെ പെങ്ങൾ',
                          );
                        },
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if ((widget.isViewingRelativeUnit || widget.branchNavigationStack.isNotEmpty) && widget.viewedSiblingData != null) {
      return _buildRelativeUnitView(context);
    }

    final bool hasStepMother = widget.stepMotherData != null &&
        (widget.stepMotherData!['name']?.toString().trim().isNotEmpty ?? false);

    // 🔒 ഭർത്താവ് / പങ്കാളി ഉണ്ടോ എന്ന് കൃത്യമായി പരിശോധിക്കുന്നു (Conditional Husband / Spouse Check)
    final bool isWifeView = widget.isWifePerspective || widget.selfData['gender'] == 'female';
    final String? husbandName = isWifeView
        ? ((widget.spouseData['name'] != null &&
                widget.spouseData['name'].toString().trim().isNotEmpty &&
                widget.spouseData['name'] != 'പങ്കാളി' &&
                widget.spouseData['name'] != 'ഇല്ല' &&
                widget.spouseData['name'] != 'ഞാൻ' &&
                widget.spouseData['is_placeholder'] != true)
            ? widget.spouseData['name'].toString().trim()
            : (widget.selfData['husband_name']?.toString().trim().isNotEmpty == true
                ? widget.selfData['husband_name'].toString().trim()
                : (widget.selfData['husband']?.toString().trim().isNotEmpty == true
                    ? widget.selfData['husband'].toString().trim()
                    : (widget.selfData['husbandName']?.toString().trim().isNotEmpty == true
                        ? widget.selfData['husbandName'].toString().trim()
                        : (widget.selfData['spouse_name']?.toString().trim().isNotEmpty == true
                            ? widget.selfData['spouse_name'].toString().trim()
                            : (widget.selfData['spouseName']?.toString().trim().isNotEmpty == true
                                ? widget.selfData['spouseName'].toString().trim()
                                : null))))))
        : null;

    final String? wifeOrSpouseName = !isWifeView
        ? ((widget.spouseData['name'] != null &&
                widget.spouseData['name'].toString().trim().isNotEmpty &&
                widget.spouseData['name'] != 'പങ്കാളി' &&
                widget.spouseData['name'] != 'ഇല്ല' &&
                widget.spouseData['name'] != 'ഞാൻ' &&
                widget.spouseData['is_placeholder'] != true)
            ? widget.spouseData['name'].toString().trim()
            : (widget.selfData['wife_name']?.toString().trim().isNotEmpty == true
                ? widget.selfData['wife_name'].toString().trim()
                : (widget.selfData['wifeName']?.toString().trim().isNotEmpty == true
                    ? widget.selfData['wifeName'].toString().trim()
                    : (widget.selfData['spouse_name']?.toString().trim().isNotEmpty == true
                        ? widget.selfData['spouse_name'].toString().trim()
                        : (widget.selfData['spouseName']?.toString().trim().isNotEmpty == true
                            ? widget.selfData['spouseName'].toString().trim()
                            : null)))))
        : null;

    final bool hasValidSpouse = isWifeView
        ? (husbandName != null && husbandName.trim().isNotEmpty)
        : (wifeOrSpouseName != null && wifeOrSpouseName.trim().isNotEmpty);

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
      child: Column(
        children: [
          buildLiveSyncBadge(isLive: widget.isLive),
          const SizedBox(height: 8),
          _buildPerspectiveSwitcher(),
          const SizedBox(height: 8),
          _buildMatrilinealLineageExplainer(),
          const SizedBox(height: 10),
          Builder(builder: (context) {
            final bool isExternalViewer = widget.viewingUser != null && widget.viewingUser!.id != widget.uid;
            final String? fatherCallingTerm = widget.viewingUser != null
                ? FamilyTreeController.resolveVisitorCallingTerm(
                    visitor: widget.viewingUser!,
                    targetRole: 'father',
                    targetGender: 'male',
                    targetTharavadu: widget.fatherData['tharavadu']?.toString() ?? widget.selfData['father_tharavadu']?.toString() ?? '',
                    targetAge: widget.fatherData['age'] is int
                        ? widget.fatherData['age']
                        : int.tryParse(widget.fatherData['age']?.toString() ?? ''),
                    visitorAge: widget.viewingUser!.effectiveAge,
                  )
                : null;
            final String? motherCallingTerm = widget.viewingUser != null
                ? FamilyTreeController.resolveVisitorCallingTerm(
                    visitor: widget.viewingUser!,
                    targetRole: 'mother',
                    targetGender: 'female',
                    targetTharavadu: widget.motherData['tharavadu']?.toString() ?? widget.selfData['mother_tharavadu']?.toString() ?? widget.selfData['tharavadu']?.toString() ?? '',
                    targetAge: widget.motherData['age'] is int
                        ? widget.motherData['age']
                        : int.tryParse(widget.motherData['age']?.toString() ?? ''),
                    visitorAge: widget.viewingUser!.effectiveAge,
                  )
                : null;
            final String? stepMotherCallingTerm = widget.viewingUser != null && widget.stepMotherData != null
                ? FamilyTreeController.resolveVisitorCallingTerm(
                    visitor: widget.viewingUser!,
                    targetRole: 'step_mother',
                    targetGender: 'female',
                    targetTharavadu: widget.stepMotherData!['tharavadu']?.toString() ?? '',
                    targetAge: widget.stepMotherData!['age'] is int
                        ? widget.stepMotherData!['age']
                        : int.tryParse(widget.stepMotherData!['age']?.toString() ?? ''),
                    visitorAge: widget.viewingUser!.effectiveAge,
                  )
                : null;
            final String? selfCallingTerm = widget.viewingUser != null
                ? FamilyTreeController.resolveVisitorCallingTerm(
                    visitor: widget.viewingUser!,
                    targetRole: 'self',
                    targetGender: widget.selfData['gender']?.toString() ?? 'male',
                    targetTharavadu: widget.selfData['tharavadu']?.toString() ?? '',
                    targetFatherTharavadu: widget.fatherData['tharavadu']?.toString(),
                    targetAge: widget.selfData['age'] is int
                        ? widget.selfData['age']
                        : int.tryParse(widget.selfData['age']?.toString() ?? ''),
                    visitorAge: widget.viewingUser!.effectiveAge,
                    targetName: widget.selfData['name']?.toString(),
                  )
                : null;

            return Column(
              children: [
                Text(
                  widget.isWifePerspective
                      ? AppStrings.of(context, 'ftWifeParents')
                      : (hasStepMother
                          ? AppStrings.of(context, 'ftParentsStepMother')
                          : AppStrings.of(context, 'ftParents')),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.brown),
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FamilyTreeNodeCard(
                        userId: widget.uid,
                        roleKey: 'father',
                        roleLabel: 'അച്ഛൻ',
                        memberData: widget.fatherData,
                        selfData: widget.selfData,
                        isSelf: false,
                        isWifePerspective: widget.isWifePerspective,
                        connectedSiblings: widget.siblingsList,
                        customCallingTitle: fatherCallingTerm,
                        isExternalViewer: isExternalViewer,
                        onEdit: isExternalViewer
                            ? null
                            : () {
                                widget.onOpenEditSheet(
                                  context,
                                  widget.uid,
                                  widget.fatherData,
                                  roleKey: widget.isWifePerspective ? 'wife_father' : 'father',
                                  roleLabel: 'അച്ഛൻ',
                                  isWifePerspective: widget.isWifePerspective,
                                  isCustodian: widget.fatherData['is_deceased'] == true || widget.fatherData['isDeceased'] == true,
                                  connectedSiblings: widget.siblingsList,
                                );
                              },
                      ),
                      const SizedBox(width: 12),
                      FamilyTreeNodeCard(
                        userId: widget.uid,
                        roleKey: 'mother',
                        roleLabel: 'അമ്മ (സ്വന്തം അമ്മ)',
                        memberData: widget.motherData,
                        selfData: widget.selfData,
                        isSelf: false,
                        isWifePerspective: widget.isWifePerspective,
                        connectedSiblings: widget.siblingsList,
                        customCallingTitle: motherCallingTerm,
                        isExternalViewer: isExternalViewer,
                        onEdit: isExternalViewer
                            ? null
                            : () {
                                widget.onOpenEditSheet(
                                  context,
                                  widget.uid,
                                  widget.motherData,
                                  roleKey: widget.isWifePerspective ? 'wife_mother' : 'mother',
                                  roleLabel: 'അമ്മ',
                                  isWifePerspective: widget.isWifePerspective,
                                  isCustodian: widget.motherData['is_deceased'] == true || widget.motherData['isDeceased'] == true,
                                  connectedSiblings: widget.siblingsList,
                                );
                              },
                      ),
                      if (hasStepMother) ...[
                        const SizedBox(width: 12),
                        FamilyTreeNodeCard(
                          userId: widget.uid,
                          roleKey: 'step_mother',
                          roleLabel: 'ഇളയമ്മ / രണ്ടാം ഭാര്യ',
                          memberData: widget.stepMotherData!,
                          selfData: widget.selfData,
                          isSelf: false,
                          isWifePerspective: widget.isWifePerspective,
                          connectedSiblings: widget.siblingsList,
                          customCallingTitle: stepMotherCallingTerm,
                          isExternalViewer: isExternalViewer,
                          onEdit: isExternalViewer
                              ? null
                              : () {
                                  widget.onOpenEditSheet(
                                    context,
                                    widget.uid,
                                    widget.stepMotherData!,
                                    roleKey: 'step_mother',
                                    roleLabel: 'ഇളയമ്മ',
                                    isWifePerspective: widget.isWifePerspective,
                                    isCustodian: widget.stepMotherData!['is_deceased'] == true || widget.stepMotherData!['isDeceased'] == true,
                                    connectedSiblings: widget.siblingsList,
                                  );
                                },
                        ),
                      ],
                    ],
                  ),
                ),
                buildTreeLine(),
                Text(
                  isExternalViewer
                      ? (hasValidSpouse
                          ? AppStrings.of(context, 'ftOwnerSpouse')
                          : AppStrings.of(context, 'ftOwner'))
                      : (hasValidSpouse
                          ? (widget.isWifePerspective
                              ? 'ദമ്പതികൾ (ഞാൻ: ഭാര്യ & പങ്കാളി: ഭർത്താവ്)'
                              : 'ദമ്പതികൾ (ഞാൻ: ഭർത്താവ് & പങ്കാളി: ഭാര്യ)')
                          : AppStrings.of(context, 'ftSelf')),
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.brown),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 14,
                  runSpacing: 10,
                  children: [
                    FamilyTreeNodeCard(
                      userId: widget.uid,
                      roleKey: 'self',
                      roleLabel: isExternalViewer ? 'പ്രൊഫൈൽ ഉടമ' : 'ഞാൻ',
                      memberData: widget.selfData,
                      selfData: widget.selfData,
                      isSelf: !isExternalViewer,
                      isWifePerspective: widget.isWifePerspective,
                      customCallingTitle: selfCallingTerm,
                      isExternalViewer: isExternalViewer,
                      onEdit: isExternalViewer
                          ? null
                          : () {
                              widget.onOpenEditSheet(
                                context,
                                widget.uid,
                                widget.selfData,
                                roleKey: 'self',
                                roleLabel: 'ഞാൻ',
                                isWifePerspective: widget.isWifePerspective,
                                isCustodian: false,
                                connectedSiblings: widget.siblingsList,
                              );
                            },
                    ),
              if (isWifeView) ...[
                if (husbandName != null && husbandName.trim().isNotEmpty) ...[
                  // ഭർത്താവിന്റെ വിവരങ്ങൾ കാണിക്കുന്ന Widget ഇവിടെ കൊടുക്കുക
                  FamilyTreeNodeCard(
                    userId: widget.uid,
                    roleKey: 'spouse',
                    roleLabel: 'ഭർത്താവ്',
                    memberData: {
                      ...widget.spouseData,
                      'name': husbandName,
                      'role': 'ഭർത്താവ്',
                    },
                    selfData: widget.selfData,
                    isSelf: false,
                    isWifePerspective: true,
                  ),
                ],
              ] else ...[
                if (wifeOrSpouseName != null && wifeOrSpouseName.trim().isNotEmpty) ...[
                  // ഭാര്യയുടെ വിവരങ്ങൾ കാണിക്കുന്ന Widget
                  FamilyTreeNodeCard(
                    userId: widget.uid,
                    roleKey: 'spouse',
                    roleLabel: 'ഭാര്യ',
                    memberData: {
                      ...widget.spouseData,
                      'name': wifeOrSpouseName,
                      'role': 'ഭാര്യ',
                    },
                    selfData: widget.selfData,
                    isSelf: false,
                    isWifePerspective: false,
                  ),
                ],
              ],
            ],
          ),
          ],
        );
      }),
          buildTreeLine(),
          _buildTwoWaySiblingSection(context),
          if (hasValidSpouse || widget.childrenList.isNotEmpty) ...[
            buildTreeLine(),
            _buildChildrenSection(context),
          ] else ...[
            // Hide completely if no spouse/children exists
            const SizedBox.shrink(),
          ],
          const SizedBox(height: 24),
          _buildKinshipTerminologyCard(),
          const SizedBox(height: 30),
        ],
      ),
    );
  }
}

/// ⚡ തത്സമയ കുടുംബവൃക്ഷ ബോഡി സ്ട്രീം വിജറ്റ് (Realtime Family Tree Stream Body)
class FamilyTreeRealtimeBody extends StatefulWidget {
  final String uid;
  final bool isLoading;
  final String? currentUserRole;
  final bool isMotherAccount;
  final String viewPerspective;
  final PersonModel? viewingUser;
  final String? cachedLocalPhone;
  final Set<String> initializedUids;
  final bool isLifetimeUnlocked;
  final bool isViewingRelativeUnit;
  final List<BranchNavigationNode> branchNavigationStack;
  final Map<String, dynamic>? viewedSiblingData;
  final Map<String, dynamic>? localSelfOverride;
  final Map<String, dynamic>? localWifeOverride;
  final Map<String, dynamic>? localFatherOverride;
  final Map<String, dynamic>? localMotherOverride;
  final Map<String, dynamic>? localWifeFatherOverride;
  final Map<String, dynamic>? localWifeMotherOverride;
  final Map<String, dynamic>? localStepMotherOverride;
  final List<Map<String, dynamic>>? localSiblingsOverride;
  final List<Map<String, dynamic>>? localChildrenOverride;
  final void Function(String perspective) onPerspectiveChanged;
  final void Function(Map<String, dynamic> combinedUserData, String? phone, bool isPaid) onUserDataUpdated;
  final void Function(
    BuildContext context,
    String userId,
    Map<String, dynamic> memberData, {
    required String roleKey,
    required String roleLabel,
    required bool isWifePerspective,
    required bool isCustodian,
    required List<Map<String, dynamic>> connectedSiblings,
  }) onOpenEditSheet;
  final void Function(
    BuildContext context,
    Map<String, dynamic> personData, {
    int depth,
    String? relationshipTitle,
  }) onNavigateToBranch;
  final VoidCallback onPopBranchNavigation;
  final void Function(int level) onJumpToBranchLevel;
  final void Function(BuildContext context, Map<String, dynamic> selfData, bool isUserMale) onAddSibling;
  final void Function(BuildContext context) onAddChild;

  const FamilyTreeRealtimeBody({
    super.key,
    required this.uid,
    required this.isLoading,
    this.currentUserRole,
    this.isMotherAccount = false,
    required this.viewPerspective,
    this.viewingUser,
    this.cachedLocalPhone,
    required this.initializedUids,
    required this.isLifetimeUnlocked,
    required this.isViewingRelativeUnit,
    required this.branchNavigationStack,
    this.viewedSiblingData,
    this.localSelfOverride,
    this.localWifeOverride,
    this.localFatherOverride,
    this.localMotherOverride,
    this.localWifeFatherOverride,
    this.localWifeMotherOverride,
    this.localStepMotherOverride,
    this.localSiblingsOverride,
    this.localChildrenOverride,
    required this.onPerspectiveChanged,
    required this.onUserDataUpdated,
    required this.onOpenEditSheet,
    required this.onNavigateToBranch,
    required this.onPopBranchNavigation,
    required this.onJumpToBranchLevel,
    required this.onAddSibling,
    required this.onAddChild,
  });

  @override
  State<FamilyTreeRealtimeBody> createState() => _FamilyTreeRealtimeBodyState();
}

class _FamilyTreeRealtimeBodyState extends State<FamilyTreeRealtimeBody> {
  Stream<DocumentSnapshot>? _treeStream;
  Stream<DocumentSnapshot>? _userStream;
  Stream<DocumentSnapshot>? _ftStream;
  String? _lastReportedFingerprint;

  @override
  void initState() {
    super.initState();
    _initStreams(widget.uid);
  }

  @override
  void didUpdateWidget(FamilyTreeRealtimeBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.uid != widget.uid) {
      _initStreams(widget.uid);
    }
  }

  void _initStreams(String uid) {
    if (Firebase.apps.isEmpty ||
        uid.isEmpty ||
        !FeatureToggleService.instance.isFamilyTreeEnabled) {
      _treeStream = null;
      _userStream = null;
      _ftStream = null;
      return;
    }
    _treeStream = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('family_tree')
        .doc('tree_data')
        .snapshots()
        .handleError((err) {
          debugPrint('[family_tree_content] tree_data stream error: $err');
        });
    _userStream = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .snapshots()
        .handleError((err) {
          debugPrint('[family_tree_content] users stream error: $err');
        });
    _ftStream = FirebaseFirestore.instance
        .collection('ft_members')
        .doc(uid)
        .snapshots()
        .handleError((err) {
          debugPrint('[family_tree_content] ft_members stream error: $err');
        });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.uid.isEmpty) {
      if (widget.isLoading) {
        return const MatrimonyLoadingScreen(statusText: 'കുടുംബവിവരങ്ങൾ ലഭ്യമാക്കുന്നു...', hasScaffold: true);
      }
      return _buildContent(context, widget.uid, const {}, const {}, const {}, const {}, isLive: false);
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: _treeStream,
      builder: (context, tSnap) {
        if (tSnap.connectionState == ConnectionState.waiting && widget.isLoading) {
          return const MatrimonyLoadingScreen(statusText: 'കുടുംബവിവരങ്ങൾ ലഭ്യമാക്കുന്നു...', hasScaffold: false);
        }
        final tData = (tSnap.hasData && tSnap.data?.data() != null) ? (tSnap.data!.data() as Map<String, dynamic>) : <String, dynamic>{};
        return StreamBuilder<DocumentSnapshot>(
          stream: _userStream,
          builder: (context, uSnap) => StreamBuilder<DocumentSnapshot>(
            stream: _ftStream,
            builder: (context, ftSnap) {
              final uDoc = (uSnap.hasData && uSnap.data?.data() != null) ? (uSnap.data!.data() as Map<String, dynamic>) : <String, dynamic>{};
              final ftDoc = (ftSnap.hasData && ftSnap.data?.data() != null) ? (ftSnap.data!.data() as Map<String, dynamic>) : <String, dynamic>{};
              final combined = {...ftDoc, ...uDoc};

              // Map full name, father name, mother name aliases cleanly
              final combinedName = FamilyTreeController.findFirstValidString([
                uDoc['fullName'],
                uDoc['full_name'],
                uDoc['name'],
                uDoc['displayName'],
                uDoc['display_name'],
                ftDoc['fullName'],
                ftDoc['full_name'],
                ftDoc['name'],
                ftDoc['displayName'],
                ftDoc['display_name'],
              ]);
              if (combinedName.isNotEmpty &&
                  combinedName != 'ഞാൻ' &&
                  combinedName != 'Self' &&
                  combinedName != 'N/A' &&
                  combinedName != 'പേരില്ല') {
                combined['fullName'] = combinedName;
                combined['full_name'] = combinedName;
                combined['name'] = combinedName;
              }

              final combinedFatherName = FamilyParentNameResolver.resolveFatherName(user: combined);
              if (combinedFatherName.isNotEmpty &&
                  combinedFatherName != 'അച്ഛൻ' &&
                  combinedFatherName != 'N/A' &&
                  combinedFatherName != 'പേരില്ല') {
                combined['father_name'] = combinedFatherName;
                combined['fatherName'] = combinedFatherName;
                combined['father_full_name'] = combinedFatherName;
              }

              final combinedMotherName = FamilyParentNameResolver.resolveMotherName(user: combined);
              if (combinedMotherName.isNotEmpty &&
                  combinedMotherName != 'അമ്മ' &&
                  combinedMotherName != 'N/A' &&
                  combinedMotherName != 'പേരില്ല') {
                combined['mother_name'] = combinedMotherName;
                combined['motherName'] = combinedMotherName;
                combined['mother_full_name'] = combinedMotherName;
              }
              final String? newPhone = combined['phone']?.toString();
              final bool isPaidDoc = uDoc['is_lifetime_paid'] == true || ftDoc['is_lifetime_paid'] == true;
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  final fingerprint = '${combined.length}_${combined['id']}_${combined['full_name']}_${combined['phone']}_$newPhone-$isPaidDoc';
                  if (_lastReportedFingerprint != fingerprint) {
                    _lastReportedFingerprint = fingerprint;
                    widget.onUserDataUpdated(combined, newPhone, isPaidDoc);
                  }
                }
              });
              if (!tSnap.hasData || tSnap.data?.data() == null) {
                unawaited(FamilyTreeController.ensureTreeDataInitialized(widget.uid, combined, widget.initializedUids).catchError((e) {
                  debugPrint('[family_tree_content] ensureTreeDataInitialized error: $e');
                }));
              }
              final isW = FamilyTreeController.determineIsWifePerspective(tData, combined, viewPerspective: widget.viewPerspective, currentUserRole: widget.currentUserRole, isMotherAccount: widget.isMotherAccount, effectiveUserId: widget.uid);
              final mUid = isW
                  ? FamilyTreeController.findFirstValidString([
                      combined['wife_mother_id'],
                      combined['wife_mother_uid'],
                      combined['wifeMotherId'],
                      combined['wifeMotherUid'],
                      tData['wife_mother_uid'],
                      tData['wife_mother_id'],
                      combined['mother_id'],
                      combined['motherId'],
                    ])
                  : FamilyTreeController.findFirstValidString([
                      combined['mother_id'],
                      combined['motherId'],
                      combined['mother_uid'],
                      combined['motherUid'],
                      combined['linked_mother_uid'],
                      combined['linked_mother_id'],
                      combined['maternal_id'],
                      tData['mother_id'],
                      tData['motherId'],
                      tData['mother_uid'],
                      if (tData['mother'] is Map) (tData['mother']['id'] ?? tData['mother']['uid']),
                      if (combined['mother'] is Map) (combined['mother']['id'] ?? combined['mother']['uid']),
                    ]);
              final fUid = isW
                  ? FamilyTreeController.findFirstValidString([
                      combined['wife_father_id'],
                      combined['wife_father_uid'],
                      combined['wifeFatherId'],
                      combined['wifeFatherUid'],
                      tData['wife_father_uid'],
                      tData['wife_father_id'],
                      combined['father_id'],
                      combined['fatherId'],
                    ])
                  : FamilyTreeController.findFirstValidString([
                      combined['father_id'],
                      combined['fatherId'],
                      combined['father_uid'],
                      combined['fatherUid'],
                      combined['linked_father_uid'],
                      combined['linked_father_id'],
                      combined['paternal_id'],
                      tData['father_id'],
                      tData['fatherId'],
                      tData['father_uid'],
                      if (tData['father'] is Map) (tData['father']['id'] ?? tData['father']['uid']),
                      if (combined['father'] is Map) (combined['father']['id'] ?? combined['father']['uid']),
                    ]);
              final sUid = FamilyTreeController.findFirstValidString([
                combined['spouse_uid'],
                combined['spouseUid'],
                combined['spouse_id'],
                combined['spouseId'],
                combined['linked_spouse_uid'],
                isW ? (combined['husband_uid'] ?? combined['husbandUid']) : (combined['wife_uid'] ?? combined['wifeUid']),
                tData['spouse_uid'],
                tData['spouse_id'],
                if (tData['spouse'] is Map) (tData['spouse']['id'] ?? tData['spouse']['uid']),
                if (combined['spouse'] is Map) (combined['spouse']['id'] ?? combined['spouse']['uid']),
              ]);

              return StreamBuilder<Map<String, dynamic>>(
                stream: FamilyTreeController.memberProfileStream(mUid),
                builder: (context, mSnap) => StreamBuilder<Map<String, dynamic>>(
                  stream: FamilyTreeController.memberProfileStream(fUid),
                  builder: (context, fSnap) => StreamBuilder<Map<String, dynamic>>(
                    stream: FamilyTreeController.memberProfileStream(sUid),
                    builder: (context, sSnap) {
                      final lM = mSnap.data ?? <String, dynamic>{};
                      final lF = fSnap.data ?? <String, dynamic>{};
                      final lS = sSnap.data ?? <String, dynamic>{};
                      return _buildContent(context, widget.uid, tData, combined, lM, lF, lS: lS, isLive: true, isWife: isW);
                    },
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }

  Widget _buildContent(BuildContext ctx, String uid, Map<String, dynamic> tree, Map<String, dynamic> user, Map<String, dynamic> lM, Map<String, dynamic> lF, {Map<String, dynamic>? lS, required bool isLive, bool? isWife}) {
    final isW = isWife ?? FamilyTreeController.determineIsWifePerspective(tree, user, viewPerspective: widget.viewPerspective, currentUserRole: widget.currentUserRole, isMotherAccount: widget.isMotherAccount, effectiveUserId: uid);
    final self = FamilyTreeController.resolveSelfData(tree, user, isWifePerspective: isW, localOverride: isW ? widget.localWifeOverride : widget.localSelfOverride);
    final isOffline = !NetworkSyncEngine.instance.isOnline;
    return Column(
      children: [
        FamilyTreeNetworkBanner(
          isOffline: isOffline,
          onRefresh: () => setState(() => _initStreams(uid)),
        ),
        Expanded(
          child: FamilyTreeContent(
            uid: uid,
            selfData: self,
            fatherData: FamilyTreeController.resolveFatherData(tree, user, linkedFather: lF, isWifePerspective: isW, localOverride: isW ? widget.localWifeFatherOverride : widget.localFatherOverride),
            motherData: FamilyTreeController.resolveMotherData(tree, user, linkedMother: lM, isWifePerspective: isW, localOverride: isW ? widget.localWifeMotherOverride : widget.localMotherOverride),
            stepMotherData: FamilyTreeController.resolveStepMotherData(tree, user, isWifePerspective: isW, localOverride: widget.localStepMotherOverride),
            spouseData: FamilyTreeController.resolveSpouseData(tree, user, linkedSpouse: lS, isWifePerspective: isW, localSelfOverride: widget.localSelfOverride, localWifeOverride: widget.localWifeOverride),
            childrenList: FamilyTreeController.resolveChildrenList(tree, user, linkedSpouse: lS, isWifePerspective: isW, localOverride: widget.localChildrenOverride),
            siblingsList: FamilyTreeController.resolveSiblingsList(tree, user, linkedFather: lF, linkedMother: lM, isWifePerspective: isW, localOverride: widget.localSiblingsOverride),
            isLive: isLive,
            isWifePerspective: isW,
            isViewingRelativeUnit: widget.isViewingRelativeUnit,
            branchNavigationStack: widget.branchNavigationStack,
            viewedSiblingData: widget.viewedSiblingData,
            viewPerspective: widget.viewPerspective,
            viewingUser: widget.viewingUser,
            onPerspectiveChanged: widget.onPerspectiveChanged,
            onOpenEditSheet: widget.onOpenEditSheet,
            onNavigateToBranch: widget.onNavigateToBranch,
            onPopBranchNavigation: widget.onPopBranchNavigation,
            onJumpToBranchLevel: widget.onJumpToBranchLevel,
            onAddSibling: (aCtx) => widget.onAddSibling(aCtx, self, self['gender'] == 'male'),
            onAddChild: widget.onAddChild,
          ),
        ),
      ],
    );
  }
}

