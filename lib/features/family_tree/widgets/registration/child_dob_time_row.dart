import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';

/// Row of date picker and time picker buttons for a child in Family Registration
class ChildDobTimeRow extends StatelessWidget {
  final DateTime? childDob;
  final TimeOfDay? childTime;
  final ValueChanged<DateTime> onDobChanged;
  final ValueChanged<TimeOfDay> onTimeChanged;

  const ChildDobTimeRow({
    super.key,
    required this.childDob,
    required this.childTime,
    required this.onDobChanged,
    required this.onTimeChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 10),
              side: BorderSide(
                color: childDob != null
                    ? RegistrationTheme.primaryNavy
                    : RegistrationTheme.cardBorder,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.calendar_month_outlined, size: 16),
            onPressed: () async {
              final now = DateTime.now();
              final firstDate = DateTime(1980);
              final d = await showDatePicker(
                context: context,
                initialDate: childDob ?? now,
                firstDate: firstDate,
                lastDate: now,
              );
              if (d != null) onDobChanged(d);
            },
            label: Text(
              childDob == null
                  ? 'ജനനത്തീയതി'
                  : '${childDob!.day}/${childDob!.month}/${childDob!.year}',
              style: const TextStyle(fontSize: 12),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 10),
              side: BorderSide(
                color: childTime != null
                    ? RegistrationTheme.primaryNavy
                    : RegistrationTheme.cardBorder,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            icon: const Icon(Icons.access_time_outlined, size: 16),
            onPressed: () async {
              final t = await showTimePicker(
                context: context,
                initialTime: childTime ?? const TimeOfDay(hour: 9, minute: 0),
              );
              if (t != null) onTimeChanged(t);
            },
            label: Text(
              childTime == null
                  ? 'ജനന സമയം'
                  : childTime!.format(context),
              style: const TextStyle(fontSize: 12),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }
}

