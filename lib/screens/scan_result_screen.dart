import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:share_plus/share_plus.dart';
import '../services/kinship_service.dart';
import '../core/services/cashfree_payment_helper.dart';
import '../services/cashfree_payment_service.dart';
import '../core/backend/canonical_identity.dart';
import '../features/family_tree/realtime_family_tree_screen.dart';

export '../core/services/kurichyar_kinship_engine.dart';

/// 📱 ക്യുആർ സ്കാൻ റിസൾട്ട് സ്ക്രീൻ (Kinship Scan Result Screen)
/// സ്കാൻ ചെയ്ത വ്യക്തിയുടെ വിവരങ്ങളും ലോഗിൻ ചെയ്ത ഉപയോക്താവും തമ്മിലുള്ള
/// കുറിച്ച്യർ സമുദായ ആചാരപരമായ പൊരുത്തം (Kinship Compatibility) പ്രദർശിപ്പിക്കുന്നു.
class ScanResultScreen extends StatefulWidget {
  final PersonModel scannedPerson;
  final PersonModel? currentUser;
  final String? rawQrData;

  const ScanResultScreen({
    super.key,
    required this.scannedPerson,
    this.currentUser,
    this.rawQrData,
  });

  /// 🎯 സ്കാൻ ചെയ്ത പ്രൊഫൈലിന്റെ ജെൻഡറും റിവേഴ്സ് വിളിപ്പേരും നിർണ്ണയിക്കുന്ന ഫംഗ്ഷൻ (Gender Kinship Engine)
  static Map<String, String> resolveScannedGenderAddress({
    required dynamic scannedPerson,
    dynamic currentUser,
  }) {
    PersonModel? target;
    PersonModel? user;
    if (scannedPerson is PersonModel) target = scannedPerson;
    if (currentUser is PersonModel) user = currentUser;

    if (target != null && user != null) {
      final res = KinshipResolver.resolveKinship(user: user, target: target);
      if (res['callTargetAs'] != null && res['callTargetAs']!.isNotEmpty) {
        return res;
      }
    }

    // ഘട്ടം 1: ലിംഗഭേദം (Gender) പരിശോധിക്കുന്നു
    final bool isScannedFemale = (scannedPerson is PersonModel)
        ? scannedPerson.isFemale
        : (scannedPerson.toString().toLowerCase().contains('fem') ||
           scannedPerson.toString().contains('സ്ത്രീ') ||
           scannedPerson.toString().contains('പെൺ') ||
           scannedPerson.toString().toLowerCase() == 'f');

    final bool isCurrentUserFemale = currentUser != null &&
        ((currentUser is PersonModel)
            ? currentUser.isFemale
            : (currentUser.toString().toLowerCase().contains('fem') ||
               currentUser.toString().contains('സ്ത്രീ') ||
               currentUser.toString().contains('പെൺ') ||
               currentUser.toString().toLowerCase() == 'f'));

    // പ്രായ വ്യത്യാസവും സീനിയോറിറ്റിയും (Seniority / Age Check)
    bool? isTargetOlder;
    if (scannedPerson is PersonModel && currentUser is PersonModel) {
      if (scannedPerson.effectiveBirthYear != null && currentUser.effectiveBirthYear != null) {
        if (scannedPerson.effectiveBirthYear! < currentUser.effectiveBirthYear!) {
          isTargetOlder = true;
        } else if (scannedPerson.effectiveBirthYear! > currentUser.effectiveBirthYear!) {
          isTargetOlder = false;
        }
      } else if (scannedPerson.effectiveAge != null && currentUser.effectiveAge != null) {
        if (scannedPerson.effectiveAge! > currentUser.effectiveAge!) {
          isTargetOlder = true;
        } else if (scannedPerson.effectiveAge! < currentUser.effectiveAge!) {
          isTargetOlder = false;
        }
      }
    }

    if (!isScannedFemale) {
      // സ്കാൻ ചെയ്തത് ആൺകുട്ടി (Male)
      if (!isCurrentUserFemale) {
        return {
          'callTargetAs': 'അളിയൻ',
          'targetCallsUserAs': 'അളിയൻ',
          'youCallTarget': 'അളിയൻ',
          'targetCallsYou': 'അളിയൻ',
        };
      } else {
        final title = (isTargetOlder == true)
            ? 'ചേട്ടൻ'
            : (isTargetOlder == false ? 'മുറിച്ചെറുക്കൻ' : 'അളിയൻ');
        final reciprocal = (isTargetOlder == true)
            ? 'മുറപ്പെണ്ണ്'
            : (isTargetOlder == false ? 'ഏടത്തി' : 'മുറപ്പെണ്ണ്');
        return {
          'callTargetAs': title,
          'targetCallsUserAs': reciprocal,
          'youCallTarget': title,
          'targetCallsYou': reciprocal,
        };
      }
    } else {
      // സ്കാൻ ചെയ്തത് പെൺകുട്ടി (Female)
      if (!isCurrentUserFemale) {
        final title = (isTargetOlder == true) ? 'ഏടത്തി' : 'മുറപ്പെണ്ണ്';
        final reciprocal = (isTargetOlder == true) ? 'മുറിച്ചെറുക്കൻ' : 'ചേട്ടൻ';
        return {
          'callTargetAs': title,
          'targetCallsUserAs': reciprocal,
          'youCallTarget': title,
          'targetCallsYou': reciprocal,
        };
      } else {
        final title = (isTargetOlder == true) ? 'ഏടത്തി' : 'മുറപ്പെണ്ണ്';
        final reciprocal = 'നാത്തൂൻ';
        return {
          'callTargetAs': title,
          'targetCallsUserAs': reciprocal,
          'youCallTarget': title,
          'targetCallsYou': reciprocal,
        };
      }
    }
  }

  /// 📇 പ്രൊഫൈൽ കാർഡ് നിർമ്മിക്കുന്ന ഫങ്ഷൻ
  static Widget buildProfileCard({
    required String name,
    required String clan,
    required String relationTitle,
    int? age,
    String? photoUrl,
    bool isMale = true,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFD4AF37), width: 1.2),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: isMale ? const Color(0xFFE3F2FD) : const Color(0xFFFCE4EC),
            backgroundImage: (photoUrl != null && photoUrl.startsWith('http'))
                ? NetworkImage(photoUrl)
                : null,
            child: (photoUrl == null || !photoUrl.startsWith('http'))
                ? Icon(isMale ? Icons.man : Icons.woman, size: 28, color: const Color(0xFF0F1E36))
                : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Color(0xFF0F1E36)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Text(
                  clan,
                  style: TextStyle(fontSize: 13, color: Colors.brown[700], fontWeight: FontWeight.w500),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5E9),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFF2E7D32), width: 0.8),
                  ),
                  child: Text(
                    'വിളിപ്പേര്: $relationTitle',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF1B5E20)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  State<ScanResultScreen> createState() => _ScanResultScreenState();
}

class _ScanResultScreenState extends State<ScanResultScreen> {
  late PersonModel _scannedPerson;
  PersonModel? _currentUser;
  bool _isLoading = true;
  KinshipEvaluationResult? _evaluationResult;
  Map<String, String>? _kinshipAddressResult;

  @override
  void initState() {
    super.initState();
    _scannedPerson = widget.scannedPerson;
    _currentUser = widget.currentUser;
    _initAndEvaluate();
  }

  Future<void> _initAndEvaluate() async {
    setState(() => _isLoading = true);

    try {
      // 1. സ്കാൻ ചെയ്ത വ്യക്തിയുടെ പൂർണ്ണ വിവരങ്ങൾ ഫയർബേസിൽ നിന്ന് എടുക്കുന്നു (ആവശ്യമെങ്കിൽ)
      if (_scannedPerson.motherTharavadu.isEmpty && _scannedPerson.id.isNotEmpty) {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(_scannedPerson.id)
            .get();
        if (doc.exists && doc.data() != null) {
          _scannedPerson = PersonModel.fromFirestore(doc);
        } else {
          // kurichiyar_profiles കളക്ഷൻ പരിശോധിക്കുന്നു
          final kpDoc = await FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .doc(_scannedPerson.id)
              .get();
          if (kpDoc.exists && kpDoc.data() != null) {
            _scannedPerson = PersonModel.fromFirestore(kpDoc);
          }
        }
      }

      // 2. ലോഗിൻ ചെയ്ത ഉപയോക്താവിന്റെ വിവരങ്ങൾ എടുക്കുന്നു
      if (_currentUser == null) {
        final currentAuth = FirebaseAuth.instance.currentUser;
        if (currentAuth != null) {
          final userDoc = await FirebaseFirestore.instance
              .collection('users')
              .doc(currentAuth.uid)
              .get();
          if (userDoc.exists && userDoc.data() != null) {
            _currentUser = PersonModel.fromFirestore(userDoc);
          } else {
            // kurichiyar_profiles
            final kpDoc = await FirebaseFirestore.instance
                .collection('kurichiyar_profiles')
                .doc(currentAuth.uid)
                .get();
            if (kpDoc.exists && kpDoc.data() != null) {
              _currentUser = PersonModel.fromFirestore(kpDoc);
            }
          }
        }
      }

      // ഡിഫോൾട്ട് ഡമ്മി യൂസർ (ലോഗിൻ ചെയ്യാത്ത ഗസ്റ്റ് ഉപയോക്താവിനായി)
      _currentUser ??= PersonModel(
        id: 'me',
        name: 'ഞാൻ',
        photoUrl: null,
        tharavadu: 'പലോടൻ',
        relationRole: 'ഞാൻ',
        gender: 'male',
        moiety: 'പന്തി',
      );

      // 3. തലമുറ ബന്ധുത്വ നിർണ്ണയം (Generational Kinship Address Resolution)
      final addressResult = KinshipResolver.resolveKinship(
        user: _currentUser!,
        target: _scannedPerson,
      );

      // 3b. 24 പരമ്പരാഗത കുറിച്ച്യർ ബന്ധുത്വ നിയമങ്ങൾ (24 Kurichyar Kinship Engine Rules)
      final kurichyarLabels = KurichyarKinshipEngine.resolveBidirectionalLabels(
        user: _currentUser!,
        relative: _scannedPerson,
      );
      if (kurichyarLabels['callTargetAs'] != null && kurichyarLabels['callTargetAs']!.isNotEmpty) {
        addressResult['callTargetAs'] = kurichyarLabels['callTargetAs']!;
        addressResult['targetCallsUserAs'] = kurichyarLabels['targetCallsUserAs']!;
        addressResult['youCallTarget'] = kurichyarLabels['youCallTarget']!;
        addressResult['targetCallsYou'] = kurichyarLabels['targetCallsYou']!;
        addressResult['relationKey'] = kurichyarLabels['relationKey']!;
      }

      // 4. കുറിച്ച്യർ വംശ പൊരുത്ത നിർണ്ണയം നടത്തുന്നു (Kinship Logic Evaluation)
      final compatibilityResult = KinshipService.instance.checkCompatibility(
        _currentUser!,
        _scannedPerson,
      );

      if (mounted) {
        setState(() {
          _kinshipAddressResult = addressResult;
          _evaluationResult = compatibilityResult;
          _isLoading = false;
        });
      }
    } catch (e) {
      debugPrint('Error evaluating scan result: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _shareResult() {
    if (_evaluationResult == null) return;
    final r = _evaluationResult!;
    final shareText = '''
🏛️ കുറിച്ച്യർ സമുദായ വിവാഹ പൊരുത്ത ഫലം (Kinship Result)
━━━━━━━━━━━━━━━━━━━━
👤 വരൻ / വധു: ${r.personAName} (${r.personATharavadu} - ${r.personAMoiety})
👤 പങ്കാളി: ${r.personBName} (${r.personBTharavadu} - ${r.personBMoiety})

🏆 പൊരുത്ത ഫലം: ${r.verdictTitle}
🔖 ആചാര ബാഡ്ജ്: ${r.statusBadgeText}
👥 ബന്ധുത്വ സ്ഥാനം: ${r.relationshipTitle}

📜 ആചാര വിശകലനം:
${r.detailedReason}

കുറിച്ച്യർ മാട്രിമോണി ആപ്പ് വഴി പരിശോധിച്ചത്.
''';
    Share.share(shareText, subject: 'കുറിച്ച്യർ വിവാഹ പൊരുത്ത സർട്ടിഫിക്കറ്റ്');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFDFBF7),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F1E36),
        foregroundColor: const Color(0xFFF7D070),
        title: const Text(
          'പൊരുത്ത പരിശോധനാ ഫലം',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.share, color: Color(0xFFF7D070)),
            tooltip: 'പൊരുത്ത ഫലം പങ്കിടുക',
            onPressed: _evaluationResult != null ? _shareResult : null,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: Color(0xFF0F1E36)),
                  SizedBox(height: 14),
                  Text(
                    'ആചാരപരമായ വംശ പൊരുത്തം വിശകലനം ചെയ്യുന്നു...',
                    style: TextStyle(color: Color(0xFF0F1E36), fontWeight: FontWeight.bold),
                  ),
                ],
              ),
            )
          : _evaluationResult == null
              ? const Center(child: Text('പൊരുത്തം കണക്കാക്കാൻ സാധിച്ചില്ല.'))
              : SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. രണ്ട് അംഗങ്ങളുടെ താരതമ്യ കാർഡ് (Comparison Header Card)
                      _buildComparisonHeaderCard(),

                      const SizedBox(height: 18),

                      // 2. പരമ്പരാഗത അഭിസംബോധനാ കാർഡ് (Scan Result Card with Cashfree Paywall)
                      if (_kinshipAddressResult != null && _currentUser != null) ...[
                        ScanResultCard(
                          currentUser: _currentUser!,
                          kinshipResult: _kinshipAddressResult!,
                          onPaymentSuccess: () {},
                        ),
                        const SizedBox(height: 18),
                      ],

                      // 3. പ്രധാന വിധി ബാനർ (High-Impact Verdict Banner)
                      _buildVerdictBanner(),

                      const SizedBox(height: 18),

                      // 3. വിശദമായ ആചാര വിശദീകരണം (Customary Explanation Card)
                      _buildExplanationCard(),

                      const SizedBox(height: 18),

                      // 4. നിയമങ്ങളുടെ ചെക്ക്‌ലിസ്റ്റ് (Rule Breakdown Checklist)
                      _buildRuleChecklistCard(),

                      const SizedBox(height: 24),

                      // 5. ആക്ഷൻ ബട്ടണുകൾ (Action Buttons)
                      _buildActionButtons(),

                      const SizedBox(height: 24),
                    ],
                  ),
                ),
    );
  }

  /// 👥 താരതമ്യ ഹെഡർ കാർഡ് (Left: Current User, Center: VS, Right: Scanned Person)
  Widget _buildComparisonHeaderCard() {
    final r = _evaluationResult!;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD4AF37), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              // ഇടത്: നിലവിലെ ഉപയോക്താവ് (Current User)
              Expanded(
                child: _buildPersonColumn(
                  label: 'ഞാൻ',
                  name: r.personAName,
                  tharavadu: r.personATharavadu,
                  moiety: r.personAMoiety,
                  photoUrl: _currentUser?.photoUrl,
                  isMale: _currentUser?.isMale ?? true,
                ),
              ),

              // മധ്യഭാഗം: VS ഐക്കൺ & ബന്ധുത്വ ബാഡ്ജ്
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: r.isAllowed ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
                        border: Border.all(
                          color: r.isAllowed ? Colors.green : Colors.red,
                          width: 2,
                        ),
                      ),
                      child: Icon(
                        r.isAllowed ? Icons.favorite : Icons.close,
                        color: r.isAllowed ? Colors.green.shade800 : Colors.red.shade800,
                        size: 22,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0F1E36),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        r.isAllowed ? 'പൊരുത്തം' : 'വിലക്ക്',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFF7D070),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // വലത്: സ്കാൻ ചെയ്ത വ്യക്തി (Scanned Person)
              Expanded(
                child: _buildPersonColumn(
                  label: 'സ്കാൻ ചെയ്ത അംഗം',
                  name: r.personBName,
                  tharavadu: r.personBTharavadu,
                  moiety: r.personBMoiety,
                  photoUrl: _scannedPerson.photoUrl,
                  isMale: _scannedPerson.isMale,
                ),
              ),
            ],
          ),

          const Divider(height: 24),

          // ആചാരപരമായ ബന്ധുത്വ പദവി (Relationship Designation)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.people_alt, size: 16, color: Color(0xFF8C6D32)),
              const SizedBox(width: 6),
              const Text(
                'ആചാരപരമായ സ്ഥാനം: ',
                style: TextStyle(fontSize: 12, color: Colors.grey),
              ),
              Flexible(
                child: Text(
                  r.relationshipTitle,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F1E36),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// വ്യക്തിഗത വിവരങ്ങൾ അടങ്ങിയ സിംഗിൾ കോളം
  Widget _buildPersonColumn({
    required String label,
    required String name,
    required String tharavadu,
    required String moiety,
    required String? photoUrl,
    required bool isMale,
  }) {
    final bool hasPhoto = photoUrl != null && photoUrl.trim().startsWith('http');
    final isPanthi = moiety.contains('പന്തി');

    return Column(
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 6),
        CircleAvatar(
          radius: 28,
          backgroundColor: isMale ? const Color(0xFFE3F2FD) : const Color(0xFFFCE4EC),
          backgroundImage: hasPhoto ? NetworkImage(photoUrl.trim()) : null,
          child: !hasPhoto
              ? Icon(isMale ? Icons.man : Icons.woman, size: 30, color: const Color(0xFF0F1E36))
              : null,
        ),
        const SizedBox(height: 6),
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: Color(0xFF0F1E36)),
        ),
        const SizedBox(height: 2),
        Text(
          tharavadu, // ഡാറ്റാബേസിൽ നിന്നുള്ള ഒറിജിനൽ വാല്യൂ
          style: TextStyle(
            fontSize: 14,
            color: Colors.brown[700], // സ്ക്രീനിലെ സ്റ്റൈലിന് അനുസരിച്ച്
            fontWeight: FontWeight.w500,
          ),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 4),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: isPanthi ? const Color(0xFFE8F5E9) : const Color(0xFFFFF3E0),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: isPanthi ? Colors.green.shade400 : Colors.orange.shade400),
          ),
          child: Text(
            moiety,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: isPanthi ? Colors.green.shade900 : Colors.orange.shade900,
            ),
          ),
        ),
      ],
    );
  }

  /// 🏆 പ്രധാന വിധി ബാനർ (High-Impact Verdict Banner)
  Widget _buildVerdictBanner() {
    final r = _evaluationResult!;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: r.badgeBackgroundColor,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: r.badgeBorderColor, width: 2),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: r.badgeColor,
            ),
            child: Icon(
              r.isAllowed ? Icons.verified : Icons.gpp_bad,
              color: Colors.white,
              size: 32,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  r.verdictTitle,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: r.badgeColor,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  r.statusBadgeText,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 📜 ആചാര വിശദീകരണ കാർഡ്
  Widget _buildExplanationCard() {
    final r = _evaluationResult!;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.menu_book, color: Color(0xFF8C6D32), size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'ആചാരപരമായ വിശദീകരണം (Customary Reason)',
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                    color: Color(0xFF0F1E36),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            r.detailedReason,
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  /// 📋 നിയമങ്ങളുടെ സമഗ്ര ചെക്ക്‌ലിസ്റ്റ്
  Widget _buildRuleChecklistCard() {
    final r = _evaluationResult!;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ആചാര നിയമ പരിശോധനാ ക്രമം:',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: Color(0xFF0F1E36),
            ),
          ),
          const SizedBox(height: 12),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: r.ruleChecklist.length,
            separatorBuilder: (_, index) => const Divider(height: 18),
            itemBuilder: (ctx, i) {
              final rule = r.ruleChecklist[i];
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: rule.isPassed ? Colors.green.shade100 : Colors.red.shade100,
                    ),
                    child: Icon(
                      rule.isPassed ? Icons.check : Icons.close,
                      size: 14,
                      color: rule.isPassed ? Colors.green.shade800 : Colors.red.shade800,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          spacing: 8,
                          runSpacing: 2,
                          children: [
                              Text(
                                rule.title,
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            Text(
                              rule.statusText,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: rule.isPassed ? Colors.green.shade800 : Colors.red.shade800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          rule.description,
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  /// 🔘 ആക്ഷൻ ബട്ടണുകൾ (Action Buttons)
  Widget _buildActionButtons() {
    return Column(
      children: [
        // കുടുംബവൃക്ഷം കാണുക ബട്ടൺ
        if (_scannedPerson.id.isNotEmpty)
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F1E36),
                foregroundColor: const Color(0xFFF7D070),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              icon: const Icon(Icons.account_tree),
              label: Text('${_scannedPerson.name} എന്നവരുടെ കുടുംബവൃക്ഷം കാണുക'),
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (ctx) => RealtimeFamilyTreeScreen(
                      currentUserId: _scannedPerson.id,
                      currentUserRole: 'self',
                      viewingUser: _currentUser,
                      targetPerson: _scannedPerson,
                    ),
                  ),
                );
              },
            ),
          ),

        const SizedBox(height: 12),

        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F1E36),
                  side: const BorderSide(color: Color(0xFF0F1E36)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.share, size: 18),
                label: const Text('ഫലം ഷെയർ ചെയ്യുക'),
                onPressed: _shareResult,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFF0F1E36),
                  side: const BorderSide(color: Color(0xFFD4AF37)),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                icon: const Icon(Icons.qr_code_scanner, size: 18),
                label: const Text('വീണ്ടും സ്കാൻ ചെയ്യുക'),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// 🏷️ പരമ്പരാഗത അഭിസംബോധനാ കാർഡ് (Kinship Address Output Card)
class KinshipAddressCard extends StatelessWidget {
  final Map<String, String> result;

  const KinshipAddressCard({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final callTargetAs = result["callTargetAs"] ?? '';
    final targetCallsUserAs = result["targetCallsUserAs"] ?? '';
    final relationshipNote = result["relationshipNote"] ?? '';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.green.shade300, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "വിളിക്കേണ്ടത്:",
            style: TextStyle(color: Colors.grey, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              callTargetAs,
              style: const TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.bold,
                color: Colors.green,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            "തിരിച്ച് വിളിക്കുന്നത്: $targetCallsUserAs",
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: Color(0xFF0F1E36),
            ),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Divider(),
          ),
          Text(
            "ബന്ധം: $relationshipNote",
            style: const TextStyle(
              fontStyle: FontStyle.italic,
              fontSize: 13,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }
}

/// 💳 സ്കാൻ റിസൾട്ട് കാർഡ് (ScanResultCard with Cashfree ₹51 Lifetime Unlock Paywall)
class ScanResultCard extends StatefulWidget {
  final PersonModel currentUser;
  final Map<String, String> kinshipResult;
  final VoidCallback? onPaymentSuccess;

  const ScanResultCard({
    super.key,
    required this.currentUser,
    required this.kinshipResult,
    this.onPaymentSuccess,
  });

  @override
  State<ScanResultCard> createState() => _ScanResultCardState();
}

class _ScanResultCardState extends State<ScanResultCard> {
  final CashfreePaymentService _paymentService = CashfreePaymentService();
  late PersonModel currentUser;
  bool _isLoadingPayment = false;
  bool _isServerLifetimePaid = false;

  @override
  void initState() {
    super.initState();
    currentUser = widget.currentUser;
    unawaited(_refreshServerEntitlement());
    // പേയ്മെന്റ് ലിസണർ ഇനിഷ്യലൈസ് ചെയ്യുന്നു
    _paymentService.initialize(
      context: context,
      currentUserId: currentUser.id,
      onPaymentSuccessUI: () {
        unawaited(_refreshServerEntitlement());
        widget.onPaymentSuccess?.call();
      },
    );
  }

  /// 1. നിങ്ങളുടെ സെർവറിൽ / Cashfree API-ൽ നിന്ന് ₹51 നുള്ള payment_session_id എടുക്കുക
  Future<Map<String, dynamic>?> fetchCashfreeSessionFromBackend({double amount = 51}) async {
    return await _paymentService.createOrder(
      customerId: currentUser.id.isNotEmpty ? currentUser.id : 'user_${DateTime.now().millisecondsSinceEpoch}',
      customerPhone: currentUser.phone ?? '9876543210',
      orderAmount: amount,
      planName: 'Kinship Scan Lifetime Access',
    );
  }

  Future<void> _refreshServerEntitlement() async {
    final emailUid = CanonicalIdentity.resolveEmailUid(
      email: FirebaseAuth.instance.currentUser?.email,
    );
    if (emailUid.isEmpty) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('product_entitlements')
          .doc('${emailUid}_kinship_scan')
          .get(const GetOptions(source: Source.server));
      final data = doc.data();
      final verified = doc.exists &&
          data != null &&
          data['feature_id'] == 'kinship_scan' &&
          data['payment_verified'] == true &&
          data['verified_by'] == 'SERVER_PAYMENT_VERIFIER' &&
          data['status']?.toString().toLowerCase().trim() == 'active';
      if (mounted && _isServerLifetimePaid != verified) {
        setState(() => _isServerLifetimePaid = verified);
      }
    } catch (_) {
      if (mounted && _isServerLifetimePaid) {
        setState(() => _isServerLifetimePaid = false);
      }
    }
  }

  void _onPayClicked() async {
    if (_isLoadingPayment) return;
    setState(() => _isLoadingPayment = true);

    try {
      // 1. നിങ്ങളുടെ സെർവറിൽ നിന്ന് ₹51 നുള്ള payment_session_id എടുക്കുക
      final sessionData = await fetchCashfreeSessionFromBackend(amount: 51);

      // 2. ക്യാഷ്ഫ്രീ ഗേറ്റ്വേ ഓപ്പൺ ചെയ്യുക
      if (sessionData != null && sessionData['payment_session_id'] != null) {
        final paymentLink = sessionData['payment_link']?.toString() ?? sessionData['checkout_url']?.toString();
        _paymentService.startLifetimePayment(
          orderId: sessionData['order_id']?.toString() ?? '',
          paymentSessionId: sessionData['payment_session_id'].toString(),
          paymentLink: paymentLink,
          isProduction: CashfreePaymentHelper.resolveOrderIsProduction(sessionData),
        );
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("പേയ്മെന്റ് സെഷൻ ലഭ്യമാക്കാൻ കഴിഞ്ഞില്ല. ദയവായി വീണ്ടും ശ്രമിക്കുക."),
              backgroundColor: Colors.red,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingPayment = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isServerLifetimePaid) {
      final youCallTarget = widget.kinshipResult['youCallTarget'] ??
          widget.kinshipResult['callTargetAs'] ??
          '';
      final targetCallsYou = widget.kinshipResult['targetCallsYou'] ??
          widget.kinshipResult['targetCallsUserAs'] ??
          '';
      final relationshipNote = widget.kinshipResult['relationshipNote'] ?? '';

      // ✅ പണം അടച്ച വ്യക്തിക്ക് നേരെ വിളിപ്പേര് കാണിക്കുന്നു
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: Colors.green.shade300, width: 1.5),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                "വിളിക്കേണ്ടത്: $youCallTarget",
                style: const TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.green),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 6),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                "അവർ വിളിക്കേണ്ടത്: $targetCallsYou",
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: Color(0xFF0F1E36)),
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (relationshipNote.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Divider(),
              ),
              Text(
                "ബന്ധം: $relationshipNote",
                style: const TextStyle(
                  fontStyle: FontStyle.italic,
                  fontSize: 13,
                  color: Colors.grey,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ],
        ),
      );
    } else {
      // 🔒 പണം അടച്ചിട്ടില്ലെങ്കിൽ ലോക്ക് കാർഡും Cashfree ബട്ടണും
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.amber[50],
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.amber),
        ),
        child: Column(
          children: [
            const Icon(Icons.lock, size: 36, color: Colors.amber),
            const SizedBox(height: 8),
            const Text(
              "ബന്ധങ്ങൾ അറിയാൻ അൺലോക്ക് ചെയ്യുക",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),
            const Text(
              "ഒറ്റത്തവണ ₹51 അടച്ച് ലൈഫ് ടൈം ആയി ആരെയും സ്കാൻ ചെയ്ത് മുറവിളി അറിയാം.",
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0B2046),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              onPressed: _isLoadingPayment ? null : _onPayClicked,
              child: _isLoadingPayment
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text(
                      "Cashfree വഴി ₹51 അടയ്ക്കുക",
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    ),
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              icon: const Icon(Icons.bolt, color: Color(0xFF2E7D32), size: 16),
              label: const Text(
                "⚡ ഡെവലപ്പർ ടെസ്റ്റ് ബൈപാസ് (ഇൻസ്റ്റന്റ് അൺലോക്ക്)",
                style: TextStyle(color: Color(0xFF2E7D32), fontSize: 12, fontWeight: FontWeight.bold),
              ),
              onPressed: () async {
                setState(() {
                  currentUser.isLifetimePaid = true;
                });
                await _paymentService.handleDatabaseUpdate(currentUser.id, 'DEV_MOCK_TEST');
                widget.onPaymentSuccess?.call();
              },
            ),
          ],
        ),
      );
    }
  }
}

