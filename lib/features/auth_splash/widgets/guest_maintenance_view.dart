import 'package:flutter/material.dart';

/// Maintenance blocker view displayed inside GuestScreen when enabled in config.
class GuestMaintenanceView extends StatelessWidget {
  final VoidCallback onRefresh;

  const GuestMaintenanceView({super.key, required this.onRefresh});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        color: const Color(0xFF000080),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.build_circle_outlined,
              size: 80,
              color: Colors.amber,
            ),
            const SizedBox(height: 24),
            const Text(
              'അറ്റകുറ്റപ്പണി നടക്കുന്നു (Under Maintenance)',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            const Text(
              'സിസ്റ്റം മെച്ചപ്പെടുത്തുന്നതിനായി ആപ്പ് താത്കാലികമായി നിർത്തിവെച്ചിരിക്കുന്നു.',
              style: TextStyle(color: Colors.white70, fontSize: 14),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 32),
            ElevatedButton(
              onPressed: onRefresh,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.amber,
                foregroundColor: Colors.black,
              ),
              child: const Text('വീണ്ടും ശ്രമിക്കുക (Refresh)'),
            ),
          ],
        ),
      ),
    );
  }
}
