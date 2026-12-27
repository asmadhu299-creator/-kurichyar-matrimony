import 'package:flutter/material.dart';
import '../../core/data/tharavadu_data.dart';
import '../../core/services/first_use_helper_service.dart';
import '../../core/widgets/one_time_malayalam_helper_card.dart';
import '../../core/widgets/tharavadu_speaker_button.dart';

/// Interactive, swipeable and searchable deck of all 57 Kurichiyar Tharavadu Cards
/// designed for in-chat family matching and lineage exploration.
class TharavaduCardsDeckWidget extends StatefulWidget {
  final Function(String tharavaduName) onSelectTharavadu;
  final List<Map<String, dynamic>>? customTharavadus;

  const TharavaduCardsDeckWidget({
    super.key,
    required this.onSelectTharavadu,
    this.customTharavadus,
  });

  @override
  State<TharavaduCardsDeckWidget> createState() =>
      _TharavaduCardsDeckWidgetState();
}

class _TharavaduCardsDeckWidgetState extends State<TharavaduCardsDeckWidget> {
  String _selectedFilter = 'all'; // 'all', 'panthi', 'bandhu'
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, dynamic>> get _filteredTharavadus {
    final list = widget.customTharavadus ?? TharavaduData.baselineList;
    return list.where((t) {
      final clan = (t['clanGroup'] ?? '').toString();
      final isPanthi = clan.contains('പന്തി') || clan.toLowerCase().contains('panthi');
      final isBandhu = clan.contains('ബന്ധു') || clan.toLowerCase().contains('bandhu');

      if (_selectedFilter == 'panthi' && !isPanthi) return false;
      if (_selectedFilter == 'bandhu' && !isBandhu) return false;

      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final ml = (t['name_ml'] ?? '').toString().toLowerCase();
        final en = (t['name'] ?? '').toString().toLowerCase();
        final sub = (t['sub_name'] ?? '').toString().toLowerCase();
        final id = t['id']?.toString() ?? '';
        return ml.contains(q) || en.contains(q) || sub.contains(q) || id == q;
      }

      return true;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final tharavadus = _filteredTharavadus;

    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 4),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFCBD5E1)),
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
        mainAxisSize: MainAxisSize.min,
        children: [
          const OneTimeMalayalamHelperCard(
            featureKey: FirstUseHelperService.tharavaduDeckIntro,
            title: '57 തറവാട് കാർഡുകൾ (തിരഞ്ഞെടുക്കുക)',
            description:
                'നിങ്ങളുടെ അമ്മ തറവാട് തിരഞ്ഞെടുക്കുകയോ തിരയുകയോ ചെയ്യുക. ഗോത്രാചാരപ്രകാരം വിവാഹം അനുവദനീയമായ അനുയോജ്യമായ പ്രൊഫൈലുകൾ (ആൺ / പെൺ എണ്ണം ഉൾപ്പെടെ) സിസ്റ്റം ഉടൻ കണ്ടെത്തും.',
            icon: Icons.account_balance,
            accentColor: Color(0xFF000080),
            margin: EdgeInsets.only(bottom: 8),
          ),
          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF000080).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.account_balance,
                  size: 16,
                  color: Color(0xFF000080),
                ),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'കുറിച്ച്യർ 57 തറവാട് കാർഡുകൾ (തിരഞ്ഞെടുക്കുക):',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          // Filter Segment Tabs
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildFilterChip('all', 'എല്ലാം (57)', Colors.blueGrey),
                const SizedBox(width: 6),
                _buildFilterChip('panthi', 'പന്തി (27)', Colors.amber.shade900),
                const SizedBox(width: 6),
                _buildFilterChip('bandhu', 'ബന്ധു (30)', Colors.teal.shade800),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // Compact Search Field
          Container(
            height: 36,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'തറവാട്ടുപേര് അല്ലെങ്കിൽ നമ്പർ തിരയുക...',
                hintStyle: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                prefixIcon: const Icon(Icons.search, size: 16, color: Colors.grey),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 14),
                        onPressed: () {
                          setState(() {
                            _searchController.clear();
                            _searchQuery = '';
                          });
                        },
                      )
                    : null,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 8),
              ),
              style: const TextStyle(fontSize: 12),
              onChanged: (val) {
                setState(() {
                  _searchQuery = val.trim();
                });
              },
            ),
          ),
          const SizedBox(height: 10),

          // Horizontal Cards Deck
          SizedBox(
            height: 130,
            child: tharavadus.isEmpty
                ? Center(
                    child: Text(
                      'ഈ പേരിലുള്ള തറവാട് കണ്ടെത്തിയില്ല.',
                      style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                    ),
                  )
                : ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: tharavadus.length,
                    itemBuilder: (context, idx) {
                      final t = tharavadus[idx];
                      final id = t['id'] as int? ?? (idx + 1);
                      final nameMl = (t['name_ml'] ?? '').toString();
                      final nameEn = (t['name'] ?? '').toString();
                      final clan = (t['clanGroup'] ?? 'പന്തി').toString();
                      final isPanthi = clan.contains('പന്തി');

                      final cardBg = isPanthi
                          ? const Color(0xFFFFFBEB)
                          : const Color(0xFFF0FDFA);
                      final borderColor = isPanthi
                          ? Colors.amber.shade300
                          : Colors.teal.shade200;
                      final badgeColor = isPanthi
                          ? Colors.amber.shade800
                          : Colors.teal.shade800;

                      return Container(
                        width: 168,
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: borderColor),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(color: borderColor),
                                  ),
                                  child: Text(
                                    '#$id',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: badgeColor.withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    clan,
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                      color: badgeColor,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        nameMl,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF0F172A),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        nameEn,
                                        style: const TextStyle(
                                          fontSize: 10,
                                          color: Color(0xFF334155),
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                TharavaduSpeakerButton(
                                  speakKey: 'deck_$id',
                                  textMl: nameMl.isNotEmpty ? nameMl : nameEn,
                                  iconSize: 18,
                                ),
                              ],
                            ),
                            SizedBox(
                              width: double.infinity,
                              height: 28,
                              child: ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF000080),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: EdgeInsets.zero,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                onPressed: () => widget.onSelectTharavadu(nameMl),
                                child: const Text(
                                  'തിരഞ്ഞെടുക്കുക',
                                  style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String value, String label, Color color) {
    final isSelected = _selectedFilter == value;
    return InkWell(
      onTap: () {
        setState(() {
          _selectedFilter = value;
        });
      },
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: isSelected ? color : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade300,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: isSelected ? Colors.white : Colors.grey.shade800,
          ),
        ),
      ),
    );
  }
}

