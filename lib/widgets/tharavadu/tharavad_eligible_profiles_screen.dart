import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../features/profile_detail/profile_detail_page.dart';

/// 🏛️ തറവാട് അധിഷ്ഠിത അനുയോജ്യമായ പ്രൊഫൈലുകൾ കാണിക്കുന്ന സ്ക്രീൻ (Tharavad Eligible Profiles Screen)
///
/// കുറിച്ച്യർ സമുദായത്തിലെ ആചാരപരമായ നിയമങ്ങൾ (മാതൃദായക്രമം / പന്തി - ബന്ധു പൊരുത്തം):
/// 1. സ്വന്തം തറവാട്ടിൽ നിന്നുള്ള വിവാഹം നിഷിദ്ധമാണ് (സഗോത്ര വിലക്ക് / Same Clan Prohibition).
/// 2. സ്വന്തം പന്തിയിൽ ഉള്ളവരുമായി വിവാഹം അനുവദനീയമല്ല (പന്തി x പന്തി / ബന്ധു x ബന്ധു സഹോദര തുല്യം).
///    പന്തിക്കാർ ബന്ധുവിൽ നിന്നും, ബന്ധുക്കൾ പന്തിയിൽ നിന്നും മാത്രം വിവാഹം കഴിക്കണം.
/// 3. വിപരീത ലിംഗത്തിൽപ്പെട്ടവരെ (Opposite Gender) മാത്രം മാട്രിമോണിയൽ മാച്ചുകളായി കാണിക്കുന്നു.
class TharavadEligibleProfilesScreen extends StatefulWidget {
  final String tharavadName;
  final String userPanthi; // ലോഗിൻ ചെയ്ത യൂസറുടെ പന്തി/മൊയ്‌റ്റി (ഉദാ: 'പന്തി' അല്ലെങ്കിൽ 'ബന്ധു')
  final String? userTharavad; // യൂസറുടെ സ്വന്തം തറവാട് (സഗോത്ര വിലക്ക് പരിശോധിക്കാൻ)
  final String? userGender; // 'male', 'female', 'പുരുഷൻ', 'സ്ത്രീ'
  final String? currentUserId; // സ്വന്തം പ്രൊഫൈൽ ലിസ്റ്റിൽ നിന്ന് ഒഴിവാക്കാൻ

  const TharavadEligibleProfilesScreen({
    super.key,
    required this.tharavadName,
    required this.userPanthi,
    this.userTharavad,
    this.userGender,
    this.currentUserId,
  });

  @override
  State<TharavadEligibleProfilesScreen> createState() =>
      _TharavadEligibleProfilesScreenState();
}

class _TharavadEligibleProfilesScreenState
    extends State<TharavadEligibleProfilesScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// പന്തി/ബന്ധു പൊരുത്തം കുറിച്ച്യർ ആചാരപ്രകാരം പരിശോധിക്കുന്നു
  bool _isMoietyEligible(String profilePanthi) {
    final p = profilePanthi.trim().toLowerCase();
    final u = widget.userPanthi.trim().toLowerCase();

    if (u.isEmpty) return true;

    final isUserPanthi = u.contains('പന്തി') || u.contains('panthi');
    final isUserBandhu = u.contains('ബന്ധു') || u.contains('bandhu');

    final isProfilePanthi = p.contains('പന്തി') || p.contains('panthi');
    final isProfileBandhu = p.contains('ബന്ധു') || p.contains('bandhu');

    // ഒരേ പന്തിക്കാർ തമ്മിലോ ഒരേ ബന്ധുക്കൾ തമ്മിലോ വിവാഹം പാടില്ല
    if (isUserPanthi && isProfilePanthi) return false;
    if (isUserBandhu && isProfileBandhu) return false;

    // കൃത്യമായ ഗ്രൂപ്പ് തിരിച്ചറിയാൻ കഴിഞ്ഞില്ലെങ്കിൽ സ്ട്രിംഗ് താരതമ്യം
    if (!isUserPanthi && !isUserBandhu) {
      return p != u;
    }

    return true;
  }

  /// ലിംഗ പൊരുത്തം പരിശോധിക്കുന്നു (വിവാഹത്തിന് വിപരീത ലിംഗം)
  bool _isGenderEligible(dynamic profileGender) {
    if (widget.userGender == null || widget.userGender!.trim().isEmpty) {
      return true;
    }
    if (profileGender == null) return true;

    final uGender = widget.userGender!.trim().toLowerCase();
    final pGender = profileGender.toString().trim().toLowerCase();

    final isUserMale =
        uGender == 'male' || uGender.contains('പുരുഷ') || uGender == 'm';
    final isProfileMale =
        pGender == 'male' || pGender.contains('പുരുഷ') || pGender == 'm';

    // ഒരേ ലിംഗത്തിലുള്ളവരെ ഒഴിവാക്കുന്നു
    return isUserMale != isProfileMale;
  }

  /// സ്വന്തം തറവാടാണോ എന്ന് പരിശോധിക്കുന്നു (സഗോത്ര വിലക്ക്)
  bool get _isSameTharavad {
    if (widget.userTharavad == null || widget.userTharavad!.trim().isEmpty) {
      return false;
    }
    final uTharavad = widget.userTharavad!.trim().toLowerCase();
    final targetTharavad = widget.tharavadName.trim().toLowerCase();
    return uTharavad == targetTharavad;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121212),
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${widget.tharavadName} തറവാട്',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const Text(
              'അനുയോജ്യമായ വിവാഹ ആലോചനകൾ',
              style: TextStyle(
                fontSize: 12,
                color: Colors.amberAccent,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
        elevation: 2,
      ),
      body: _isSameTharavad
          ? _buildSameTharavadWarning()
          : Column(
              children: [
                _buildHeaderBanner(),
                _buildSearchBar(),
                Expanded(child: _buildProfilesStream()),
              ],
            ),
    );
  }

  /// 🚫 സ്വന്തം തറവാട്ടിലെ ആളുകളുമായി വിവാഹം പാടില്ലാത്തതിനാൽ ആചാരപരമായ മുന്നറിയിപ്പ് നൽകുന്നു
  Widget _buildSameTharavadWarning() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: const Color(0xFF1E1E1E),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.block,
                color: Colors.redAccent,
                size: 56,
              ),
              const SizedBox(height: 16),
              Text(
                '${widget.tharavadName} നിങ്ങളുടെ സ്വന്തം തറവാടാണ്!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'കുറിച്യർ ആചാരപ്രകാരം (മാതൃദായക്രമം) സ്വന്തം തറവാട്ടിൽ നിന്നുള്ള വിവാഹം നിഷിദ്ധമാണ് (സഗോത്ര വിലക്ക്). ഈ തറവാട്ടിലെ എല്ലാവരും നിങ്ങളുടെ സഹോദരീസഹോദരന്മാരായി പരിഗണിക്കപ്പെടുന്നു.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF000080),
                  foregroundColor: Colors.white,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.arrow_back),
                label: const Text('മറ്റ് തറവാടുകൾ കാണുക'),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// പന്തി/മൊയ്‌റ്റി പൊരുത്തത്തെക്കുറിച്ചുള്ള ഇൻഫോ ബാനർ
  Widget _buildHeaderBanner() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1A237E).withValues(alpha: 0.35),
        border: const Border(
          bottom: BorderSide(color: Color(0xFF283593), width: 0.5),
        ),
      ),
      child: Row(
        children: [
          const Icon(Icons.verified, color: Colors.amber, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'നിങ്ങളുടെ പന്തി: "${widget.userPanthi}" | അനുയോജ്യമായ പൊരുത്തങ്ങൾ മാത്രം ലിസ്റ്റ് ചെയ്യുന്നു.',
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// പേര് അല്ലെങ്കിൽ വിദ്യാഭ്യാസം ഉപയോഗിച്ച് തിരയാൻ സെർച്ച് ബാർ
  Widget _buildSearchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: TextField(
        controller: _searchController,
        style: const TextStyle(color: Colors.white),
        onChanged: (val) {
          setState(() {
            _searchQuery = val.trim().toLowerCase();
          });
        },
        decoration: InputDecoration(
          hintText: 'പേര്, ജോലി, അല്ലെങ്കിൽ വിദ്യാഭ്യാസം തിരയുക...',
          hintStyle: const TextStyle(color: Colors.white38, fontSize: 13),
          prefixIcon: const Icon(Icons.search, color: Colors.amber, size: 20),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear, color: Colors.white54, size: 18),
                  onPressed: () {
                    _searchController.clear();
                    setState(() {
                      _searchQuery = '';
                    });
                  },
                )
              : null,
          filled: true,
          fillColor: const Color(0xFF1E1E1E),
          contentPadding: const EdgeInsets.symmetric(vertical: 0, horizontal: 16),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF333333)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Color(0xFF2A2A2A)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: Colors.amber, width: 1.2),
          ),
        ),
      ),
    );
  }

  /// ഫയർബേസിൽ നിന്ന് നിശ്ചിത എണ്ണം (Limit 20) പ്രൊഫൈലുകൾ ഒറ്റത്തവണ ഫെച്ച് ചെയ്യുന്നു (.get() with cache)
  Widget _buildProfilesStream() {
    return FutureBuilder<QuerySnapshot>(
      // Spark Plan Optimization: .limit(20) and Source.serverAndCache to minimize reads
      future: FirebaseFirestore.instance
          .collection('profiles')
          .where('tharavad', isEqualTo: widget.tharavadName)
          .limit(20)
          .get(const GetOptions(source: Source.serverAndCache)),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Colors.amber),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(20.0),
              child: Text(
                'പ്രൊഫൈലുകൾ ലോഡ് ചെയ്യുന്നതിൽ പിഴവ്: ${snapshot.error}',
                style: const TextStyle(color: Colors.white70),
                textAlign: TextAlign.center,
              ),
            ),
          );
        }

        final docs = snapshot.data?.docs ?? [];

        // 2. പന്തി, ലിംഗഭേദം, സെൽഫ്-ഐഡി എന്നിവ അടിസ്ഥാനമാക്കി മാച്ചിങ് പ്രൊഫൈലുകൾ ഫിൽട്ടർ ചെയ്യുന്നു
        final eligibleProfiles = docs.where((doc) {
          // സ്വന്തം പ്രൊഫൈൽ ഒഴിവാക്കുന്നു
          if (widget.currentUserId != null &&
              widget.currentUserId!.isNotEmpty &&
              doc.id == widget.currentUserId) {
            return false;
          }

          final data = doc.data() as Map<String, dynamic>;

          // പന്തി ഫിൽട്ടറിംഗ്
          final profilePanthi = (data['panthi'] ?? data['moiety'] ?? '').toString();
          if (!_isMoietyEligible(profilePanthi)) {
            return false;
          }

          // ലിംഗഭേദം ഫിൽട്ടറിംഗ്
          final profileGender = data['gender'] ?? data['sex'];
          if (!_isGenderEligible(profileGender)) {
            return false;
          }

          // സെർച്ച് ക്വറി ഫിൽട്ടറിംഗ്
          if (_searchQuery.isNotEmpty) {
            final name = (data['name'] ?? data['full_name'] ?? '').toString().toLowerCase();
            final job = (data['job'] ?? data['occupation'] ?? '').toString().toLowerCase();
            final education = (data['education'] ?? '').toString().toLowerCase();
            if (!name.contains(_searchQuery) &&
                !job.contains(_searchQuery) &&
                !education.contains(_searchQuery)) {
              return false;
            }
          }

          return true;
        }).toList();

        // മാച്ചുകൾ ഒന്നും ലഭ്യമല്ലെങ്കിൽ
        if (eligibleProfiles.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(28.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.person_search,
                    size: 64,
                    color: Colors.grey.shade600,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    _searchQuery.isNotEmpty
                        ? 'തിരഞ്ഞ വിവരങ്ങൾക്ക് അനുയോജ്യമായ പ്രൊഫൈലുകൾ കണ്ടെത്തിയില്ല.'
                        : '${widget.tharavadName} തറവാട്ടിൽ നിങ്ങൾക്ക് അനുയോജ്യമായ പ്രൊഫൈലുകൾ നിലവിൽ ലഭ്യമല്ല.',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 15,
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          );
        }

        // 3. ഫിൽട്ടർ ചെയ്ത അനുയോജ്യമായ പ്രൊഫൈലുകൾ ലിസ്റ്റ് ആയി കാണിക്കുന്നു
        return ListView.builder(
          itemCount: eligibleProfiles.length,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          itemBuilder: (context, index) {
            final doc = eligibleProfiles[index];
            final data = doc.data() as Map<String, dynamic>;
            final profileId = doc.id;

            return _buildProfileCard(context, profileId, data);
          },
        );
      },
    );
  }

  /// പ്രൊഫൈൽ കാർഡ് വിഡ്ജറ്റ്
  Widget _buildProfileCard(
    BuildContext context,
    String profileId,
    Map<String, dynamic> data,
  ) {
    final String name = data['name'] ?? data['full_name'] ?? 'പേരില്ലാത്ത പ്രൊഫൈൽ';
    final String age = data['age']?.toString() ?? 'N/A';
    final String panthi = (data['panthi'] ?? data['moiety'] ?? 'N/A').toString();
    final String tharavad = (data['tharavad'] ?? data['tharavadu'] ?? widget.tharavadName).toString();
    final String? education = data['education']?.toString();
    final String? job = (data['job'] ?? data['occupation'])?.toString();
    final String? district = (data['district'] ?? data['place'])?.toString();

    // ഫോട്ടോ URL സേഫ് ആയി നിർണ്ണയിക്കുന്നു
    final String? imageUrl = data['image_url'] ??
        data['photo_url'] ??
        data['imageUrl'] ??
        data['photoUrl'] ??
        data['profile_image_url'];

    return Card(
      color: const Color(0xFF1E1E1E),
      margin: const EdgeInsets.symmetric(vertical: 8),
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFF2C2C2C)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          // പ്രൊഫൈൽ വിശദാംശങ്ങൾ കാണാൻ നാവിഗേറ്റ് ചെയ്യുന്നു
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => ProfileDetailPage(profileId: profileId),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // പ്രൊഫൈൽ ഫോട്ടോ / അവതാർ
                  ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      width: 68,
                      height: 68,
                      color: Colors.grey.shade900,
                      child: imageUrl != null && imageUrl.isNotEmpty
                          ? Image.network(
                              imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) =>
                                  const Icon(
                                Icons.person,
                                color: Colors.white54,
                                size: 36,
                              ),
                              loadingBuilder: (context, child, loadingProgress) {
                                if (loadingProgress == null) return child;
                                return const Center(
                                  child: SizedBox(
                                    width: 22,
                                    height: 22,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.amber,
                                    ),
                                  ),
                                );
                              },
                            )
                          : const Icon(
                              Icons.person,
                              color: Colors.white54,
                              size: 36,
                            ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  // പേരും മറ്റ് അടിസ്ഥാന വിവരങ്ങളും
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.amber,
                                  fontSize: 17,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            // പൊരുത്ത ബാഡ്ജ്
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF00E676).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFF00E676).withValues(alpha: 0.5),
                                ),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.check_circle,
                                      size: 11, color: Color(0xFF00E676)),
                                  SizedBox(width: 3),
                                  Text(
                                    'അനുയോജ്യം',
                                    style: TextStyle(
                                      color: Color(0xFF00E676),
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          '${AppStrings.of(context, 'ageLabel')}: ${AppStrings.of(context, 'ageYears', args: {'age': '$age'})} | ${AppStrings.of(context, 'moietyPandi')}: $panthi',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'തറവാട്: $tharavad',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              // വിദ്യാഭ്യാസം, ജോലി, സ്ഥലം വിവരങ്ങൾ
              if (education != null || job != null || district != null) ...[
                const SizedBox(height: 10),
                const Divider(color: Color(0xFF2C2C2C), height: 1),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    if (education != null && education.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.school_outlined,
                              size: 13, color: Colors.white54),
                          const SizedBox(width: 4),
                          Text(
                            education,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    if (job != null && job.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.work_outline,
                              size: 13, color: Colors.white54),
                          const SizedBox(width: 4),
                          Text(
                            job,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    if (district != null && district.isNotEmpty)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.location_on_outlined,
                              size: 13, color: Colors.white54),
                          const SizedBox(width: 4),
                          Text(
                            district,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],

              const SizedBox(height: 10),
              // പ്രൊഫൈൽ കാണാനുള്ള ബട്ടൺ
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.amberAccent,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  ),
                  icon: const Icon(Icons.arrow_forward_ios, size: 12),
                  label: const Text(
                    'വിശദാംശങ്ങൾ കാണുക',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            ProfileDetailPage(profileId: profileId),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
