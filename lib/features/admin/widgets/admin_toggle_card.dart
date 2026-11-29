import 'package:flutter/material.dart';

/// Reusable toggle switch card for the Admin Feature Control panel.
class AdminToggleCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final bool value;
  final ValueChanged<bool> onChanged;

  const AdminToggleCard({
    super.key,
    required this.title,
    required this.icon,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final activeColor = Colors.green.shade800;
    final offColor = Colors.red.shade800;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: value ? Colors.green.shade200 : Colors.red.shade200,
          width: 1.5,
        ),
      ),
      child: SwitchListTile(
        secondary: CircleAvatar(
          backgroundColor: value ? Colors.green.shade50 : Colors.red.shade50,
          child: Icon(icon, color: value ? activeColor : offColor),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          value
              ? 'പ്രവർത്തനക്ഷമം (Active) - ഉപയോക്താക്കൾക്ക് പ്രവേശിക്കാം'
              : 'ഓഫ് ചെയ്താൽ മെയിൻ ആപ്പിൽ "Coming Soon" കാണിക്കും',
          style: TextStyle(
            color: value ? Colors.green.shade700 : Colors.red.shade700,
            fontSize: 12,
          ),
        ),
        value: value,
        activeThumbColor: const Color(0xFF166534),
        onChanged: onChanged,
      ),
    );
  }
}
