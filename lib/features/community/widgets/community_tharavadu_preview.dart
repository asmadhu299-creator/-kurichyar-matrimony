import 'package:flutter/material.dart';
import '../../../core/data/tharavadu_data.dart';
import '../../../core/localization/app_strings.dart';
import 'community_tharavadu_grid.dart';

/// Section 2: Collapsible accordion (collapsed by default) showing all 57 clans.
class CommunityTharavaduPreview extends StatefulWidget {
  const CommunityTharavaduPreview({super.key});

  @override
  State<CommunityTharavaduPreview> createState() =>
      _CommunityTharavaduPreviewState();
}

class _CommunityTharavaduPreviewState extends State<CommunityTharavaduPreview> {
  bool _expanded = false;
  String _filter = 'all';

  List<Map<String, dynamic>> get _items =>
      TharavaduData.baselineList.where((item) {
        final type = (item['type'] ?? '').toString().toUpperCase();
        if (_filter == 'panthi') return type == 'PANDI';
        if (_filter == 'bandhu') return type == 'BANDHU';
        return true;
      }).toList();

  @override
  Widget build(BuildContext context) {
    final isMl = Localizations.localeOf(context).languageCode == 'ml';
    final header =
        '${AppStrings.of(context, 'commSec2Title')} • ${AppStrings.of(context, 'commSec2Count')}';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFCBD5E1)),
        boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.04), blurRadius: 6, offset: const Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  const Icon(Icons.account_balance_outlined, size: 20, color: Color(0xFF000080)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(header, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF0F172A))),
                  ),
                  AnimatedRotation(
                    turns: _expanded ? 0.5 : 0.0,
                    duration: const Duration(milliseconds: 220),
                    child: const Icon(Icons.expand_more_rounded, color: Color(0xFF000080)),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeInOut,
            alignment: Alignment.topCenter,
            child: !_expanded
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Divider(height: 12, color: Color(0xFFE2E8F0)),
                        Text(AppStrings.of(context, 'commSec2Hint'), style: const TextStyle(fontSize: 12.5, color: Color(0xFF334155))),
                        const SizedBox(height: 10),
                        Wrap(spacing: 8, runSpacing: 6, children: [
                          for (final f in [('all', 'commFilterAll'), ('panthi', 'commFilterPanthi'), ('bandhu', 'commFilterBandhu')])
                            ChoiceChip(
                              label: Text(AppStrings.of(context, f.$2), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                              selected: _filter == f.$1,
                              selectedColor: const Color(0xFFDBEAFE),
                              onSelected: (_) => setState(() => _filter = f.$1),
                            ),
                        ]),
                        const SizedBox(height: 12),
                        CommunityTharavaduGrid(items: _items, isMl: isMl),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
