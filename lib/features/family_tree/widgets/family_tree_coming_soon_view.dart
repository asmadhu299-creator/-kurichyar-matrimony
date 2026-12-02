import 'package:flutter/material.dart';

/// Clean "Coming Soon" view replacing old Family Tree tab destinations.
class FamilyTreeComingSoonView extends StatelessWidget {
  final VoidCallback? onBackToHome;

  const FamilyTreeComingSoonView({super.key, this.onBackToHome});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          elevation: 2,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircleAvatar(
                  radius: 34,
                  backgroundColor: Color(0xFFE8EEF9),
                  child: Icon(
                    Icons.account_tree_outlined,
                    size: 36,
                    color: Color(0xFF000080),
                  ),
                ),
                const SizedBox(height: 18),
                const Text(
                  'കുടുംബമാല ഫീച്ചർ ഉടൻ വരുന്നു (Coming Soon)',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF000080),
                    height: 1.4,
                  ),
                ),
                if (onBackToHome != null) ...[
                  const SizedBox(height: 20),
                  ElevatedButton.icon(
                    onPressed: onBackToHome,
                    icon: const Icon(Icons.home_outlined),
                    label: const Text('പൊതു ഹബ്ബിലേക്ക് മടങ്ങുക'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Standalone route screen showing the Family Tree Coming Soon message.
class FamilyTreeComingSoonScreen extends StatelessWidget {
  const FamilyTreeComingSoonScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('കുടുംബമാല'),
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
      ),
      body: FamilyTreeComingSoonView(
        onBackToHome: () => Navigator.of(context).maybePop(),
      ),
    );
  }
}
