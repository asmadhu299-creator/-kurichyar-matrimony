import 'package:flutter/material.dart';
import '../../../core/data/tharavadu_data.dart';
import 'samudayam_tharavadu_card.dart';

/// Section 2: Tharavadu & Lineage Directory preview (57 Tharavadu List: 30 Bandhu + 27 Panthi).
class SamudayamTharavaduDirectorySection extends StatefulWidget {
  const SamudayamTharavaduDirectorySection({super.key});

  @override
  State<SamudayamTharavaduDirectorySection> createState() => _SamudayamTharavaduDirectorySectionState();
}

class _SamudayamTharavaduDirectorySectionState extends State<SamudayamTharavaduDirectorySection> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _filter = 'ALL';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final allClans = TharavaduData.baselineList;
    final filtered = allClans.where((c) {
      final type = (c['type'] ?? '').toString().toUpperCase();
      final isPanthi = type == 'PANDI' || (c['clanGroup'] ?? '').toString().contains('പന്തി');
      if (_filter == 'PANTHI' && !isPanthi) return false;
      if (_filter == 'BANDHU' && isPanthi) return false;

      if (_query.isNotEmpty) {
        final q = _query.toLowerCase();
        final nameMl = (c['name_ml'] ?? '').toString().toLowerCase();
        final nameEn = (c['name'] ?? '').toString().toLowerCase();
        final sub = (c['sub_name'] ?? '').toString().toLowerCase();
        return nameMl.contains(q) || nameEn.contains(q) || sub.contains(q);
      }
      return true;
    }).toList();

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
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
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF16A34A).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.account_tree_rounded, color: Color(0xFF16A34A), size: 22),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '2. തറവാട് & ഗോത്ര പരിചയം (57 തറവാടുകൾ)',
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Color(0xFF0F172A)),
                    ),
                    Text(
                      '30 ബന്ധു + 27 പന്തി തറവാട് വിവരങ്ങൾ',
                      style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchCtrl,
            style: const TextStyle(fontSize: 13, color: Color(0xFF0F172A)),
            decoration: InputDecoration(
              hintText: 'തറവാടോ ശാഖയോ തിരയുക...',
              prefixIcon: const Icon(Icons.search, size: 18, color: Color(0xFF64748B)),
              isDense: true,
              filled: true,
              fillColor: const Color(0xFFF8FAFC),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: Color(0xFFCBD5E1))),
            ),
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _chip('എല്ലാം (57)', 'ALL'),
              const SizedBox(width: 6),
              _chip('പന്തി (27)', 'PANTHI'),
              const SizedBox(width: 6),
              _chip('ബന്ധു (30)', 'BANDHU'),
            ],
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.92,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemCount: filtered.length,
            itemBuilder: (ctx, idx) => SamudayamTharavaduCard(
              clanData: filtered[idx],
              onStateChanged: () => setState(() {}),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chip(String label, String code) {
    final selected = _filter == code;
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: 11, color: selected ? Colors.white : const Color(0xFF334155))),
      selected: selected,
      selectedColor: const Color(0xFF000080),
      backgroundColor: const Color(0xFFF1F5F9),
      onSelected: (_) => setState(() => _filter = code),
    );
  }
}
