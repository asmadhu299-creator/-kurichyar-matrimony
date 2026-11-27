import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../clan_feed/tharavadu_list.dart';
import '../../core/widgets/clan_display_widget.dart';

class ProfileCompletionScreen extends StatefulWidget {
  final Map<String, dynamic> initialData;

  const ProfileCompletionScreen({super.key, required this.initialData});

  @override
  State<ProfileCompletionScreen> createState() =>
      _ProfileCompletionScreenState();
}

class _ProfileCompletionScreenState extends State<ProfileCompletionScreen> {
  final _formKey = GlobalKey<FormState>();
  bool _isLoading = false;

  // Track which fields are missing
  late bool _needsHeight;
  late bool _needsEducation;
  late bool _needsOccupation;
  late bool _needsFatherClan;
  late bool _needsMotherClan;
  late bool _needsLegal;

  // Controllers & State
  final _heightController = TextEditingController();
  final _educationController = TextEditingController();
  final _occupationController = TextEditingController();
  String? _selectedFatherClan;
  String? _selectedMotherClan;

  bool _legalConsent1 = false;
  bool _legalConsent2 = false;
  bool _legalConsent3 = false;
  bool _legalConsent4 = false;

  List<Map<String, dynamic>> _clans = [];

  @override
  void initState() {
    super.initState();
    // 1. Immediately initialize clans from static dataset so offline / slow connections don't render empty dropdowns
    final all = allClans.where((c) => c.isActive && c.id != 9999).toList()
      ..sort((a, b) => a.displayName.compareTo(b.displayName));
    _clans = all
        .map((c) => {
              'id': c.id,
              'name': c.displayLabel,
              'display_name': c.displayLabel,
              'group_name': c.groupName,
            })
        .toList();

    // 2. Pre-populate controllers with any existing partial data
    final data = widget.initialData;
    final rawHeight = data['height_cm'] ?? data['height'] ?? data['heightCm'];
    if (rawHeight != null && rawHeight.toString().isNotEmpty) {
      _heightController.text = rawHeight.toString().replaceAll(RegExp(r'[^0-9]'), '');
    }
    final rawEdu = data['highest_education'] ??
        data['education_level'] ??
        data['education'] ??
        data['educationLevel'] ??
        data['education_sub_class'] ??
        data['qualification'];
    if (rawEdu != null && rawEdu.toString().isNotEmpty) {
      _educationController.text = rawEdu.toString();
    }
    final rawOcc = data['occupation'] ??
        data['job'] ??
        data['career'] ??
        data['career_sector'] ??
        data['profession'] ??
        data['careerSector'];
    if (rawOcc != null && rawOcc.toString().isNotEmpty) {
      _occupationController.text = rawOcc.toString();
    }
    final rawFClan = data['father_clan_id'] ?? data['fatherClanId'];
    if (rawFClan != null) {
      _selectedFatherClan = rawFClan.toString();
    }
    final rawMClan = data['mother_clan_id'] ?? data['motherClanId'] ?? data['own_illam_id'];
    if (rawMClan != null) {
      _selectedMotherClan = rawMClan.toString();
    }

    TharavaduService.instance.addListener(_onClansUpdated);
    TharavaduService.instance.syncClans(); // Fetch latest from DB
    _checkMissingFields();
  }

  void _onClansUpdated() {
    if (mounted) {
      setState(() {
        final all = allClans.where((c) => c.isActive && c.id != 9999).toList()
          ..sort((a, b) => a.displayName.compareTo(b.displayName));
        _clans = all
            .map((c) => {
                  'id': c.id,
                  'name': c.displayLabel,
                  'display_name': c.displayLabel,
                  'group_name': c.groupName,
                })
            .toList();
      });
    }
  }

  void _checkMissingFields() {
    final data = widget.initialData;

    // 1. Height check - matches height_cm, height, heightCm
    final rawHeight = data['height_cm'] ?? data['height'] ?? data['heightCm'];
    final parsedHeight = int.tryParse(rawHeight?.toString().replaceAll(RegExp(r'[^0-9]'), '') ?? '');
    _needsHeight = rawHeight == null || rawHeight.toString().trim().isEmpty || parsedHeight == null || parsedHeight < 50;

    // 2. Education check - matches highest_education, education_level, education, educationLevel, qualification
    final rawEdu = data['highest_education'] ??
        data['education_level'] ??
        data['education'] ??
        data['educationLevel'] ??
        data['education_sub_class'] ??
        data['qualification'];
    _needsEducation = rawEdu == null || rawEdu.toString().trim().isEmpty;

    // 3. Occupation check - matches occupation, job, career, career_sector, profession, careerSector
    final rawOcc = data['occupation'] ??
        data['job'] ??
        data['career'] ??
        data['career_sector'] ??
        data['profession'] ??
        data['careerSector'];
    _needsOccupation = rawOcc == null || rawOcc.toString().trim().isEmpty;

    // 4. Father Clan check - matches father_clan_id, fatherClanId, father_tharavadu, father_clan, father_tharavadu_name
    final rawFClanId = data['father_clan_id'] ?? data['fatherClanId'];
    final parsedFClanId = int.tryParse(rawFClanId?.toString() ?? '');
    final rawFTharavadu = (data['father_tharavadu'] ??
            data['fatherTharavadu'] ??
            data['father_clan'] ??
            data['fatherClan'] ??
            data['father_tharavadu_name'] ??
            data['father_tharavad'] ??
            data['fathers_tarawad'])
        ?.toString()
        .trim();
    final bool hasFatherClan = (parsedFClanId != null && parsedFClanId > 0 && parsedFClanId != 9999) ||
        (rawFTharavadu != null &&
            rawFTharavadu.isNotEmpty &&
            rawFTharavadu != 'null' &&
            rawFTharavadu != '—' &&
            rawFTharavadu != '-');
    _needsFatherClan = !hasFatherClan;

    // 5. Mother Clan check - matches mother_clan_id, motherClanId, mother_tharavadu, mother_clan, primary_tharavadu, tharavadu
    final rawMClanId = data['mother_clan_id'] ?? data['motherClanId'] ?? data['own_illam_id'];
    final parsedMClanId = int.tryParse(rawMClanId?.toString() ?? '');
    final rawMTharavadu = (data['mother_tharavadu'] ??
            data['motherTharavadu'] ??
            data['mother_clan'] ??
            data['motherClan'] ??
            data['mother_tharavadu_name'] ??
            data['primary_tharavadu'] ??
            data['primaryTharavadu'] ??
            data['tharavadu'] ??
            data['taravad'] ??
            data['mothers_tarawad'])
        ?.toString()
        .trim();
    final bool hasMotherClan = (parsedMClanId != null && parsedMClanId > 0 && parsedMClanId != 9999) ||
        (rawMTharavadu != null &&
            rawMTharavadu.isNotEmpty &&
            rawMTharavadu != 'null' &&
            rawMTharavadu != '—' &&
            rawMTharavadu != '-');
    _needsMotherClan = !hasMotherClan;

    // 6. Legal declaration check
    final bool hasLegal = data['legal_consent_accepted'] == true ||
        data['legal_check_1'] == true ||
        data['legal_check_2'] == true ||
        data['legal_check_3'] == true ||
        data['legal_check_4'] == true ||
        data['terms_accepted'] == true ||
        data['is_submitted'] == true ||
        data['is_registered'] == true ||
        data['isApproved'] == true ||
        data['is_approved'] == true ||
        data['registration_status'] != null;
    _needsLegal = !hasLegal;

    if (_needsFatherClan || _needsMotherClan) {
      _fetchClans();
    }
  }

  Future<void> _fetchClans() async {
    // Initial fetch from TharavaduService
    _onClansUpdated();
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    if (_needsLegal &&
        (!_legalConsent1 ||
            !_legalConsent2 ||
            !_legalConsent3 ||
            !_legalConsent4)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please accept all legal declarations to proceed.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final updates = <String, dynamic>{
        'status': 'pending', // Re-evaluate by admin if previously incomplete
        'approval_status': 'pending',
        'account_status': 'pending',
        'is_profile_completed': true,
        'profile_completed': true,
        'has_completed_profile': true,
        'legal_consent_accepted': true,
        'updated_at': FieldValue.serverTimestamp(),
      };

      if (_needsHeight || _heightController.text.trim().isNotEmpty) {
        final parsedH = int.tryParse(_heightController.text.trim().replaceAll(RegExp(r'[^0-9]'), ''));
        updates['height_cm'] = parsedH;
        updates['heightCm'] = parsedH;
        updates['height'] = parsedH?.toString() ?? _heightController.text.trim();
      }

      if (_needsEducation || _educationController.text.trim().isNotEmpty) {
        final eduText = _educationController.text.trim();
        updates['highest_education'] = eduText;
        updates['education_level'] = eduText;
        updates['education'] = eduText;
        updates['educationLevel'] = eduText;
      }

      if (_needsOccupation || _occupationController.text.trim().isNotEmpty) {
        final occText = _occupationController.text.trim();
        updates['occupation'] = occText;
        updates['job'] = occText;
        updates['career'] = occText;
        updates['career_sector'] = occText;
      }

      if (_needsFatherClan || _selectedFatherClan != null) {
        final fId = int.tryParse(_selectedFatherClan ?? '');
        final fClanObj = fId != null ? getClanById(fId) : null;
        final fName = fClanObj?.displayName ?? fClanObj?.nameMl ?? fClanObj?.name ?? _selectedFatherClan;
        updates['father_clan_id'] = fId;
        updates['fatherClanId'] = fId;
        if (fName != null && fName.toString().isNotEmpty) {
          updates['father_tharavadu'] = fName;
          updates['fatherTharavadu'] = fName;
          updates['father_clan'] = fName;
          updates['father_tharavadu_name'] = fName;
        }
      }

      if (_needsMotherClan || _selectedMotherClan != null) {
        final mId = int.tryParse(_selectedMotherClan ?? '');
        final mClanObj = mId != null ? getClanById(mId) : null;
        final mName = mClanObj?.displayName ?? mClanObj?.nameMl ?? mClanObj?.name ?? _selectedMotherClan;
        updates['mother_clan_id'] = mId;
        updates['motherClanId'] = mId;
        if (mName != null && mName.toString().isNotEmpty) {
          updates['mother_tharavadu'] = mName;
          updates['motherTharavadu'] = mName;
          updates['mother_clan'] = mName;
          updates['mother_tharavadu_name'] = mName;
          updates['primary_tharavadu'] = mName;
          updates['tharavadu'] = mName;
        }
      }

      final profileId = widget.initialData['id']?.toString() ??
          FirebaseAuth.instance.currentUser?.uid ??
          '';

      if (profileId.isNotEmpty) {
        try {
          final batch = FirebaseFirestore.instance.batch();
          batch.set(
            FirebaseFirestore.instance.collection('users').doc(profileId),
            updates,
            SetOptions(merge: true),
          );
          batch.set(
            FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(profileId),
            updates,
            SetOptions(merge: true),
          );
          batch.set(
            FirebaseFirestore.instance.collection('profiles').doc(profileId),
            updates,
            SetOptions(merge: true),
          );
          await batch.commit();
        } catch (fsErr) {
          debugPrint('Firestore profile update notice: $fsErr');
        }
      }

      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setBool('is_profile_completed', true);
        await prefs.setBool('has_completed_profile', true);
        await prefs.setString('approval_status', 'pending');
      } catch (_) {}

      final bool isAlreadyApproved = widget.initialData['isApproved'] == true ||
          widget.initialData['is_approved'] == true ||
          widget.initialData['approval_status'] == 'approved' ||
          widget.initialData['status'] == 'approved';

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('പ്രൊഫൈൽ വിവരങ്ങൾ വിജയകരമായി അപ്‌ഡേറ്റ് ചെയ്തു.'),
            backgroundColor: Color(0xFF2E7D32),
            duration: Duration(seconds: 3),
          ),
        );
        Navigator.of(context).pushNamedAndRemoveUntil(
          isAlreadyApproved ? '/home' : '/verification_pending',
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating profile: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  void dispose() {
    TharavaduService.instance.removeListener(_onClansUpdated);
    _heightController.dispose();
    _educationController.dispose();
    _occupationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // If no missing fields were detected (fallback), allow bypass
    if (!_needsHeight &&
        !_needsEducation &&
        !_needsOccupation &&
        !_needsFatherClan &&
        !_needsMotherClan &&
        !_needsLegal) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          final bool isAlreadyApproved = widget.initialData['isApproved'] == true ||
              widget.initialData['is_approved'] == true ||
              widget.initialData['approval_status'] == 'approved' ||
              widget.initialData['status'] == 'approved';
          Navigator.of(context).pushNamedAndRemoveUntil(
            isAlreadyApproved ? '/home' : '/verification_pending',
            (route) => false,
          );
        }
      });
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF9F7F3),
      appBar: AppBar(
        title: const Text('Complete Your Profile'),
        automaticallyImplyLeading: false, // Guard screen, no back button
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(24),
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.warning_amber_rounded, color: Colors.red),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Your profile is marked as incomplete. Please fill out the missing fields below to proceed.',
                        style: TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              if (_needsHeight) ...[
                TextFormField(
                  controller: _heightController,
                  keyboardType: TextInputType.number,
                  decoration: _inputDecoration('Height (in cm)'),
                  validator: (val) =>
                      (val == null || val.isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 16),
              ],

              if (_needsEducation) ...[
                TextFormField(
                  controller: _educationController,
                  decoration: _inputDecoration('Highest Education'),
                  validator: (val) =>
                      (val == null || val.isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 16),
              ],

              if (_needsOccupation) ...[
                TextFormField(
                  controller: _occupationController,
                  decoration: _inputDecoration('Occupation'),
                  validator: (val) =>
                      (val == null || val.isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 16),
              ],

              if (_needsFatherClan && _clans.isNotEmpty) ...[
                Builder(
                  builder: (context) {
                    final seenIds = <String>{};
                    final uniqueClans = _clans.where((c) {
                      final id = c['id']?.toString() ?? '';
                      return id.isNotEmpty && seenIds.add(id);
                    }).toList();
                    final safeFatherClan = uniqueClans.any((c) => c['id']?.toString() == _selectedFatherClan)
                        ? _selectedFatherClan
                        : null;

                    return DropdownButtonFormField<String>(
                      key: ValueKey('comp_father_${safeFatherClan ?? "none"}_${uniqueClans.length}_${_clans.hashCode}'),
                      initialValue: safeFatherClan,
                      decoration: _inputDecoration('Father\'s Tharavadu'),
                      items: uniqueClans
                          .map(
                            (c) => DropdownMenuItem(
                              value: c['id'].toString(),
                              child: Text(
                                ClanDisplayWidget.resolveClanName(
                                  clanId: int.tryParse(c['id']?.toString() ?? ''),
                                  rawName: (c['name'] ?? c['display_name'] ?? '').toString(),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) => setState(() => _selectedFatherClan = val),
                      validator: (val) => val == null ? 'Required' : null,
                    );
                  },
                ),
                const SizedBox(height: 16),
              ],

              if (_needsMotherClan && _clans.isNotEmpty) ...[
                Builder(
                  builder: (context) {
                    final seenIds = <String>{};
                    final uniqueClans = _clans.where((c) {
                      final id = c['id']?.toString() ?? '';
                      return id.isNotEmpty && seenIds.add(id);
                    }).toList();
                    final safeMotherClan = uniqueClans.any((c) => c['id']?.toString() == _selectedMotherClan)
                        ? _selectedMotherClan
                        : null;

                    return DropdownButtonFormField<String>(
                      key: ValueKey('comp_mother_${safeMotherClan ?? "none"}_${uniqueClans.length}_${_clans.hashCode}'),
                      initialValue: safeMotherClan,
                      decoration: _inputDecoration('Mother\'s Tharavadu'),
                      items: uniqueClans
                          .map(
                            (c) => DropdownMenuItem(
                              value: c['id'].toString(),
                              child: Text(
                                ClanDisplayWidget.resolveClanName(
                                  clanId: int.tryParse(c['id']?.toString() ?? ''),
                                  rawName: (c['name'] ?? c['display_name'] ?? '').toString(),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (val) => setState(() => _selectedMotherClan = val),
                      validator: (val) => val == null ? 'Required' : null,
                    );
                  },
                ),
                const SizedBox(height: 16),
              ],

              if (_needsLegal) ...[
                const Text(
                  'Legal Declarations',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                _buildLegalCheckbox(
                  'I certify that all details provided (Age, Education, Occupation, Marital Status) are 100% accurate and true.\n(ഈ പ്രൊഫൈലിൽ ഞാൻ നൽകിയിരിക്കുന്ന എല്ലാ വിവരങ്ങളും 100% സത്യസന്ധവും കൃത്യവുമാണെന്ന് ഞാൻ സാക്ഷ്യപ്പെടുത്തുന്നു.)',
                  _legalConsent1,
                  (val) => setState(() => _legalConsent1 = val ?? false),
                ),
                _buildLegalCheckbox(
                  'I agree that verifying the background of profiles found through this app is my sole responsibility.\n(ഈ ആപ്പ് വഴി കണ്ടെത്തുന്ന ആലോചനകളുടെ പശ്ചാത്തലം നേരിട്ട് അന്വേഷിച്ച് ബോധ്യപ്പെടേണ്ടത് എന്റെ മാത്രം ഉത്തരവാദിത്തമാണെന്ന് ഞാൻ സമ്മതിക്കുന്നു.)',
                  _legalConsent2,
                  (val) => setState(() => _legalConsent2 = val ?? false),
                ),
                _buildLegalCheckbox(
                  'I promise not to misuse or misappropriate any data or phone numbers of other members.\n(മറ്റ് അംഗങ്ങളുടെ വിവരങ്ങളോ ഫോൺ നമ്പറോ ഞാൻ ദുരുപയോഗം ചെയ്യുകയോ ദുരുദ്ദേശത്തോടെ ഉപയോഗിക്കുകയോ ഇല്ല എന്ന് ഉറപ്പുനൽകുന്നു.)',
                  _legalConsent3,
                  (val) => setState(() => _legalConsent3 = val ?? false),
                ),
                _buildLegalCheckbox(
                  'I explicitly accept and bind myself to the full Terms & Conditions and Privacy Policy of Kurichiyar Matrimony.\n(കുറിച്ചിയർ മാട്രിമോണിയുടെ ഔദ്യോഗിക നിയമ വ്യവസ്ഥകളും സ്വകാര്യതാ നയങ്ങളും ഞാൻ പൂർണ്ണമായി വായിച്ചു മനസ്സിലാക്കി അംഗീകരിക്കുന്നു.)',
                  _legalConsent4,
                  (val) => setState(() => _legalConsent4 = val ?? false),
                ),
                const SizedBox(height: 16),
              ],

              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _isLoading ? null : _submitForm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF000080),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        'Update & Proceed',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label) {
    return InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
    );
  }

  Widget _buildLegalCheckbox(
    String title,
    bool value,
    void Function(bool?) onChanged,
  ) {
    return CheckboxListTile(
      title: Text(title, style: const TextStyle(fontSize: 13)),
      value: value,
      onChanged: onChanged,
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      activeColor: const Color(0xFF000080),
    );
  }
}
