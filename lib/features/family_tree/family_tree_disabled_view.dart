import 'package:flutter/material.dart';

/// Coming Soon view shown whenever Family Tree ("കുടുംബമാല") is opened while paused.
class FamilyTreeDisabledView extends StatelessWidget {
  final bool showBackButton;

  const FamilyTreeDisabledView({super.key, this.showBackButton = true});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: showBackButton
          ? AppBar(
              title: const Text('കുടുംബമാല (Coming Soon)'),
              backgroundColor: const Color(0xFF000080),
              foregroundColor: Colors.white,
            )
          : null,
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.account_tree_outlined,
                  size: 64,
                  color: Colors.amber.shade800,
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'കുടുംബമാല ഫീച്ചർ ഉടൻ വരുന്നു (Coming Soon)',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'കുടുംബമാല ഫീച്ചർ ഉടൻ വരുന്നതാണ്. അതുവരെ മുൻപ് ചേർത്ത എല്ലാ '
                'കുടുംബവൃക്ഷ വിവരങ്ങളും സുരക്ഷിതമായിരിക്കും.',
                style: TextStyle(
                  fontSize: 13.5,
                  color: Colors.grey.shade700,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              if (showBackButton) ...[
                const SizedBox(height: 24),
                ElevatedButton.icon(
                  onPressed: () => Navigator.maybePop(context),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('തിരികെ പോകുക'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF000080),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
