import 'package:flutter/material.dart';

/// Clean "Coming Soon" dialog displayed when tapping the Family Tree button.
class FamilyTreeComingSoonDialog extends StatelessWidget {
  const FamilyTreeComingSoonDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => const FamilyTreeComingSoonDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: const Row(
        children: [
          Icon(Icons.account_tree_outlined, color: Color(0xFF000080)),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'കുടുംബമാല',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
          ),
        ],
      ),
      content: const Text(
        'കുടുംബമാല ഫീച്ചർ ഉടൻ വരുന്നു (Coming Soon)',
        style: TextStyle(fontSize: 15, height: 1.45),
      ),
      actions: [
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF000080),
            foregroundColor: Colors.white,
          ),
          child: const Text('ശരി'),
        ),
      ],
    );
  }
}
