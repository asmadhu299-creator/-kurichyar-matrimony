import 'package:flutter/material.dart';
import '../../../core/services/admin_data_reset_service.dart';

/// Confirmation dialog for safely clearing test data from Admin screens.
class AdminDataResetDialog extends StatefulWidget {
  final VoidCallback? onResetCompleted;
  const AdminDataResetDialog({super.key, this.onResetCompleted});

  static Future<void> show(BuildContext context, {VoidCallback? onResetCompleted}) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AdminDataResetDialog(onResetCompleted: onResetCompleted),
    );
  }

  @override
  State<AdminDataResetDialog> createState() => _AdminDataResetDialogState();
}

class _AdminDataResetDialogState extends State<AdminDataResetDialog> {
  bool _confirmed = false;
  bool _isRunning = false;

  Future<void> _executeReset() async {
    setState(() => _isRunning = true);
    final summary = await AdminDataResetService.wipeAllTestData();
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.onResetCompleted?.call();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'റീസെറ്റ് പൂർത്തിയായി: ${summary.deletedDocuments} രേഖകൾ '
          '(${summary.clearedCollections} കളക്ഷനുകൾ) നീക്കം ചെയ്തു.',
        ),
        backgroundColor: Colors.green.shade800,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Row(
        children: [
          Icon(Icons.delete_sweep_rounded, color: Color(0xFF991B1B)),
          SizedBox(width: 8),
          Expanded(
            child: Text('ടെസ്റ്റ് ഡാറ്റ ക്ലിയർ ചെയ്യുക',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'Realtime Registration ലീഡുകൾ, അപൂർണ്ണ അപേക്ഷകൾ, '
            'ടെസ്റ്റ് പ്രൊഫൈലുകൾ, പേയ്‌മെന്റുകൾ, ഫീഡുകൾ, സ്റ്റാറ്റസുകൾ, '
            'പരസ്യങ്ങൾ, കാഷ് എന്നിവ നീക്കം ചെയ്യും.\n\n'
            'അഡ്മിൻ അക്കൗണ്ട്, സെറ്റിംഗ്സ്, കുടുംബമാല, തറവാട് മാസ്റ്റർ ഡാറ്റ '
            'എന്നിവ സുരക്ഷിതമായി നിലനിർത്തും.',
            style: TextStyle(fontSize: 13, height: 1.4),
          ),
          const SizedBox(height: 10),
          CheckboxListTile(
            value: _confirmed,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('തുടരാൻ ഞാൻ സ്ഥിരീകരിക്കുന്നു',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
            onChanged: _isRunning
                ? null
                : (v) => setState(() => _confirmed = v ?? false),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isRunning ? null : () => Navigator.of(context).pop(),
          child: const Text('റദ്ദാക്കുക'),
        ),
        ElevatedButton.icon(
          onPressed: (!_confirmed || _isRunning) ? null : _executeReset,
          icon: const Icon(Icons.cleaning_services_rounded, size: 18),
          label: Text(_isRunning ? 'നീക്കം ചെയ്യുന്നു...' : 'ക്ലിയർ ചെയ്യുക'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF991B1B),
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}
