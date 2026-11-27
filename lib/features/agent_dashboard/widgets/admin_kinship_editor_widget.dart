import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';
import 'package:kurichiyar_matrimony/core/kurichiyar_clan_engine.dart';
import '../../clan_feed/tharavadu_list.dart';
import 'package:kurichiyar_matrimony/core/services/firebase_firestore_service.dart';

/// Exclusive Admin Kinship & Lineage Correction Widget
/// Available ONLY within the Admin Panel / Agent Dashboard modules.
class AdminKinshipEditorWidget extends StatefulWidget {
  final UserProfile profile;
  final VoidCallback onUpdated;

  const AdminKinshipEditorWidget({
    super.key,
    required this.profile,
    required this.onUpdated,
  });

  @override
  State<AdminKinshipEditorWidget> createState() =>
      _AdminKinshipEditorWidgetState();
}

class _AdminKinshipEditorWidgetState extends State<AdminKinshipEditorWidget> {
  int? _motherClanId;
  int? _fatherClanId;
  late TextEditingController _ageController;
  bool _allowScreenshot = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final fName = widget.profile.fatherTharavadu?.trim();
    final fMatch = (fName != null && fName.isNotEmpty) ? TharavaduService.getClanByName(fName) : null;
    _fatherClanId = fMatch?.id ?? (widget.profile.fatherClanId > 0 ? widget.profile.fatherClanId : null);

    final mName = widget.profile.motherTharavadu?.trim();
    final mMatch = (mName != null && mName.isNotEmpty) ? TharavaduService.getClanByName(mName) : null;
    _motherClanId = mMatch?.id ?? (widget.profile.motherClanId > 0 ? widget.profile.motherClanId : null);

    _ageController = TextEditingController(
      text: widget.profile.age > 0 ? widget.profile.age.toString() : '',
    );

    _allowScreenshot = widget.profile.allowScreenshot;
  }

  @override
  void dispose() {
    _ageController.dispose();
    super.dispose();
  }

  Future<void> _saveAndRecalculate() async {
    if (_motherClanId == null || _fatherClanId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select both Mother and Father Tharavadu'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      final motherClan = getClanById(_motherClanId!);
      final fatherClan = getClanById(_fatherClanId!);

      final motherMoiety = motherClan != null
          ? KurichiyarClanEngine.getMoiety(motherClan.name)
          : 'unknown';
      final fatherMoiety = fatherClan != null
          ? KurichiyarClanEngine.getMoiety(fatherClan.name)
          : 'unknown';

      // Check Kinship forbidden Panthi overlap
      final bool isKinshipIncompatible =
          (motherMoiety.toLowerCase() == fatherMoiety.toLowerCase());
      final String kinshipStatus = isKinshipIncompatible
          ? 'incompatible'
          : 'compatible';

      // Assign room
      String assignedRoom = 'room_1';
      final isRemarriage = widget.profile.maritalStatus != MaritalStatus.first;

      if (isRemarriage && isKinshipIncompatible) {
        assignedRoom = 'room_4';
      } else if (!isRemarriage && isKinshipIncompatible) {
        assignedRoom = 'room_3';
      } else if (isRemarriage && !isKinshipIncompatible) {
        assignedRoom = 'room_2';
      } else if (!isRemarriage && !isKinshipIncompatible) {
        assignedRoom = 'room_1';
      }

      final fClanName = fatherClan?.displayName ?? fatherClan?.nameMl ?? fatherClan?.name ?? '';
      final mClanName = motherClan?.displayName ?? motherClan?.nameMl ?? motherClan?.name ?? '';
      final fClanMl = fatherClan?.nameMl ?? '';
      final mClanMl = motherClan?.nameMl ?? '';
      final fClanEn = fatherClan?.name ?? '';
      final mClanEn = motherClan?.name ?? '';

      final int? parsedAge = int.tryParse(_ageController.text.trim());
      final int updatedAge = parsedAge ?? (widget.profile.age > 0 ? widget.profile.age : 24);

      // Update Firestore
      final Map<String, dynamic> updateData = {
        'father_clan_id': _fatherClanId,
        'father_tharavadu_id': _fatherClanId.toString(),
        'father_tharavadu': fClanName,
        'father_tharavad': fClanName,
        'father_clan': fClanName,
        'father_clan_name': fClanEn,
        'father_clan_ml': fClanMl,
        'fathers_tarawad': fClanName,
        'mother_clan_id': _motherClanId,
        'mother_tharavadu_id': _motherClanId.toString(),
        'mother_tharavadu': mClanName,
        'mother_tharavad': mClanName,
        'mother_clan': mClanName,
        'mother_clan_name': mClanEn,
        'mother_clan_ml': mClanMl,
        'mothers_tarawad': mClanName,
        'age': updatedAge,
        'exact_age': updatedAge,
        'exactAge': updatedAge,
        'bandhu_group': (motherClan?.isBandhu ?? true) ? 'BANDHU' : 'PANTHI',
        'assigned_room': assignedRoom,
        'kinship_status': kinshipStatus,
        'allowScreenshot': _allowScreenshot,
        'allow_screenshot': _allowScreenshot,
        'screenshot_blocked': !_allowScreenshot,
        'updated_at': FieldValue.serverTimestamp(),
      };

      await FirestoreService().saveUserProfile(widget.profile.id, updateData);

      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(widget.profile.id)
            .set(updateData, SetOptions(merge: true));
      } catch (_) {}

      try {
        await FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .doc(widget.profile.id)
            .set(updateData, SetOptions(merge: true));
      } catch (_) {}

      try {
        await FirebaseFirestore.instance
            .collection('profiles')
            .doc(widget.profile.id)
            .set(updateData, SetOptions(merge: true));
      } catch (_) {}

      // In-memory cache sync so Admin views refresh immediately
      final currentP = MockData().getProfileById(widget.profile.id);
      if (currentP != null) {
        final updated = currentP.copyWith(
          age: updatedAge,
          fatherClanId: _fatherClanId ?? currentP.fatherClanId,
          motherClanId: _motherClanId ?? currentP.motherClanId,
          fatherTharavadu: fClanName,
          motherTharavadu: mClanName,
          allowScreenshot: _allowScreenshot,
        );
        MockData().syncProfileData(updated);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Kinship, Tharavadu & Age updated successfully by Admin'),
            backgroundColor: Colors.green,
          ),
        );
        widget.onUpdated();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 12),
      color: Colors.orange.shade50,
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.orange.shade300),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.admin_panel_settings, color: Colors.orange),
                SizedBox(width: 8),
                Text(
                  'Admin: Kinship & Profile Correction',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.orange,
                  ),
                ),
              ],
            ),
            const Divider(),
            const SizedBox(height: 8),
            StreamBuilder<List<Clan>>(
              stream: TharavaduService.staticLiveClansStream,
              initialData: TharavaduService.allClans,
              builder: (context, snapshot) {
                final rawClans = (snapshot.data ?? TharavaduService.allClans)
                    .where((c) => c.isActive && c.id != 9999);
                final seenIds = <int>{};
                final clanList = rawClans.where((c) => seenIds.add(c.id)).toList();
                final safeMotherId = clanList.any((c) => c.id == _motherClanId) ? _motherClanId : null;
                final safeFatherId = clanList.any((c) => c.id == _fatherClanId) ? _fatherClanId : null;

                return Column(
                  children: [
                    DropdownButtonFormField<int>(
                      key: ValueKey('admin_mother_${safeMotherId ?? "none"}_${clanList.length}'),
                      isExpanded: true,
                      initialValue: safeMotherId,
                      decoration: const InputDecoration(
                        labelText: "Mother's Tharavadu (57 Authorized List)",
                        border: OutlineInputBorder(),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      items: clanList.map((c) {
                        return DropdownMenuItem<int>(
                          value: c.id,
                          child: Text(c.displayLabel, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setState(() => _motherClanId = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<int>(
                      key: ValueKey('admin_father_${safeFatherId ?? "none"}_${clanList.length}'),
                      isExpanded: true,
                      initialValue: safeFatherId,
                      decoration: const InputDecoration(
                        labelText: "Father's Tharavadu (57 Authorized List)",
                        border: OutlineInputBorder(),
                        filled: true,
                        fillColor: Colors.white,
                      ),
                      items: clanList.map((c) {
                        return DropdownMenuItem<int>(
                          value: c.id,
                          child: Text(c.displayLabel, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (val) {
                        setState(() => _fatherClanId = val);
                      },
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            // Dedicated TextFormField for age to ensure users/admins can input/update age easily
            TextFormField(
              controller: _ageController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: 'വയസ്സ് (Age)',
                hintText: 'നിങ്ങളുടെ വയസ്സ് നൽകുക',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                filled: true,
                fillColor: Colors.white,
              ),
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return 'ദയവായി വയസ്സ് നൽകുക';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            // 1. Conditional Rendering for Spouse & Children
            // Only show spouse and children sections if valid data exists
            if (widget.profile.spouseName != null && widget.profile.spouseName!.trim().isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          widget.profile.gender == Gender.male ? Icons.woman : Icons.man,
                          color: const Color(0xFF2E7D32),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            widget.profile.gender == Gender.male
                                ? 'ഭാര്യ (Spouse): ${widget.profile.spouseName!}'
                                : 'ഭർത്താവ് (Spouse): ${widget.profile.spouseName!}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ),
                      ],
                    ),
                    if (widget.profile.hasChildren && widget.profile.childrenCount > 0) ...[
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.child_care, color: Color(0xFF2E7D32), size: 18),
                          const SizedBox(width: 8),
                          Text(
                            'മക്കൾ (Children): ${widget.profile.childrenCount} പേർ',
                            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
            ] else ...[
              // Hide completely if no spouse exists (പങ്കാളി നിലവിലില്ലെങ്കിൽ ഒഴിവാക്കുക)
              const SizedBox.shrink(),
            ],
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: const Icon(
                Icons.screenshot_outlined,
                color: Colors.deepOrange,
              ),
              title: const Text(
                'Allow Screenshot',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
              ),
              subtitle: const Text(
                'Allow authenticated members to take screenshots of this profile (Guests are ALWAYS blocked)',
                style: TextStyle(fontSize: 12),
              ),
              value: _allowScreenshot,
              onChanged: (val) {
                setState(() => _allowScreenshot = val);
              },
              activeThumbColor: Colors.deepOrange,
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: _isSaving
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.save, color: Colors.white),
                label: Text(
                  _isSaving
                      ? 'Processing...'
                      : 'Save & Re-calculate Kinship & Rooms',
                  style: const TextStyle(color: Colors.white),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange.shade800,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
                onPressed: _isSaving ? null : _saveAndRecalculate,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

