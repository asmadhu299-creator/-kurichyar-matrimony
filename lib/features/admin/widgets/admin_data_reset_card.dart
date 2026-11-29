import 'package:flutter/material.dart';
import 'admin_data_reset_dialog.dart';

/// Admin panel card exposing a safe test-data & feed clear action.
class AdminDataResetCard extends StatelessWidget {
  final VoidCallback? onResetCompleted;

  const AdminDataResetCard({super.key, this.onResetCompleted});

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.red.shade200, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.red.shade50,
                  child: Icon(Icons.restart_alt, color: Colors.red.shade800),
                ),
                const SizedBox(width: 12),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'ടെസ്റ്റ് ഡാറ്റ & ഫീഡ് റീസെറ്റ്',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'അഡ്മിൻ കോൺഫിഗ് നിലനിർത്തി ടെസ്റ്റ് രേഖകൾ മാത്രം മായ്ക്കുന്നു',
                        style: TextStyle(fontSize: 12, color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ElevatedButton.icon(
              onPressed: () => AdminDataResetDialog.show(
                context,
                onResetCompleted: onResetCompleted,
              ),
              icon: const Icon(Icons.delete_sweep_outlined),
              label: const Text('ടെസ്റ്റ് ഡാറ്റ ക്ലിയർ ചെയ്യുക (Reset Data)'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF991B1B),
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 44),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
