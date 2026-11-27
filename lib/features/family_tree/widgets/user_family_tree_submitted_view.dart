import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/core/widgets/clan_display_widget.dart';

/// Screen displayed when user has already submitted their family tree info
class UserFamilyTreeSubmittedView extends StatelessWidget {
  final Map<String, dynamic>? userData;

  const UserFamilyTreeSubmittedView({
    super.key,
    required this.userData,
  });

  @override
  Widget build(BuildContext context) {
    final bandhu = userData?['bandhu_list'] ?? [];
    final panthi = userData?['panthi_list'] ?? [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('എന്റെ ഫാമിലി ട്രീ വിവരങ്ങൾ'),
        backgroundColor: const Color(0xFF0F1E36),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ListView(
          children: [
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.green.shade300),
              ),
              child: const Row(
                children: [
                  Icon(Icons.lock_rounded, color: Colors.green, size: 24),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'നിങ്ങൾ രജിസ്ട്രേഷൻ വിജയകരമായി പൂർത്തിയാക്കിയിട്ടുണ്ട്. ഒരാൾക്ക് ഒരു തവണ മാത്രമേ സബ്മിറ്റ് ചെയ്യാൻ സാധിക്കൂ (Form Locked).',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'പേര്: ${userData?['fullName'] ?? ''}',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 10),
            ClanDisplayWidget.fromUserDataColumn(
              userData,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            ),
            if (userData?['phone'] != null &&
                userData?['phone'].toString().isNotEmpty == true) ...[
              const SizedBox(height: 10),
              Text(
                'ഫോൺ: ${userData?['phone'] ?? ''}',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
            ],
            const Divider(height: 30),
            const Text(
              'ബന്ധുക്കൾ (bandhu_list):',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.indigo,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              bandhu is List ? bandhu.join(', ') : bandhu.toString(),
              style: const TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 20),
            const Text(
              'പന്തി (panthi_list):',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.orange,
                fontSize: 16,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              panthi is List ? panthi.join(', ') : panthi.toString(),
              style: const TextStyle(fontSize: 15),
            ),
          ],
        ),
      ),
    );
  }
}

