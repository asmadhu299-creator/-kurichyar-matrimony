import 'package:flutter/material.dart';
import '../../tharavadu_status/ui/widgets/create_tharavadu_status_sheet.dart';

class GlobalFeedHeader extends StatefulWidget {
  final String selectedFilter;
  final ValueChanged<String>? onFilterChanged;

  const GlobalFeedHeader({
    super.key,
    this.selectedFilter = 'all',
    this.onFilterChanged,
  });

  @override
  State<GlobalFeedHeader> createState() => _GlobalFeedHeaderState();
}

class _GlobalFeedHeaderState extends State<GlobalFeedHeader> {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Feed Title Bar with + സ്റ്റാറ്റസ്
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: const Color(0xFF000080).withValues(alpha: 0.04),
            child: Row(
              children: [
                const Icon(
                  Icons.campaign_outlined,
                  size: 18,
                  color: Color(0xFF000080),
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'തറവാട് അപ്‌ഡേറ്റുകളും അറിയിപ്പുകളും (Global Feed)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF000080),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => CreateTharavaduStatusSheet.show(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0xFF000080),
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF000080).withValues(alpha: 0.2),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_circle, size: 14, color: Colors.white),
                        SizedBox(width: 4),
                        Text(
                          '+ സ്റ്റാറ്റസ്',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Hub Visibility Filter Bar: All, Panthi, Bandhu, Guest Hub
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                _buildFilterChip(
                  key: 'all',
                  label: 'എല്ലാം (All)',
                  icon: Icons.public,
                  activeColor: const Color(0xFF000080),
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  key: 'panthi',
                  label: 'പന്തി ഹബ് (Panthi)',
                  icon: Icons.shield_outlined,
                  activeColor: Colors.teal.shade800,
                  activeBg: Colors.teal.shade50,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  key: 'bandhu',
                  label: 'ബന്ധു ഹബ് (Bandhu)',
                  icon: Icons.diversity_3_outlined,
                  activeColor: Colors.indigo.shade800,
                  activeBg: Colors.indigo.shade50,
                ),
                const SizedBox(width: 8),
                _buildFilterChip(
                  key: 'guest_hub',
                  label: 'ഗെസ്റ്റ് ഹബ് (Guest Hub)',
                  icon: Icons.explore_outlined,
                  activeColor: Colors.deepOrange.shade800,
                  activeBg: Colors.deepOrange.shade50,
                ),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: Color(0xFFEEEEEE)),
        ],
      ),
    );
  }

  Widget _buildFilterChip({
    required String key,
    required String label,
    required IconData icon,
    required Color activeColor,
    Color? activeBg,
  }) {
    final isSelected = widget.selectedFilter == key;
    final bg = isSelected
        ? (activeBg ?? activeColor.withValues(alpha: 0.1))
        : Colors.grey.shade100;
    final fg = isSelected ? activeColor : Colors.grey.shade700;
    final borderColor = isSelected ? activeColor : Colors.transparent;

    return GestureDetector(
      onTap: () {
        widget.onFilterChanged?.call(key);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: borderColor, width: 1.2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: fg),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
