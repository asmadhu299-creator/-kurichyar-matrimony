import 'package:flutter/material.dart';
import '../../core/services/feature_toggle_service.dart';
import 'family_tree_login_screen.dart';

typedef LoginScreen = FamilyTreeLoginScreen;

/// Always displays the clean Coming Soon dialog when Family Tree ("കുടുംബമാല") is tapped.
Future<void> handleFamilyTreeNavigation(BuildContext context) async {
  FeatureToggleService.showComingSoonDialog(
    context,
    featureName: 'കുടുംബമാല (Family Tree)',
  );
}

/// On-screen Family Tree button card kept visible with Coming Soon behavior.
class FamilyTreeGuideCardWidget extends StatelessWidget {
  final VoidCallback? onTap;

  const FamilyTreeGuideCardWidget({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      elevation: 3,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      color: const Color(0xFFE8F5E9),
      child: InkWell(
        onTap: onTap ?? () => handleFamilyTreeNavigation(context),
        borderRadius: BorderRadius.circular(16),
        child: const Padding(
          padding: EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: Colors.teal,
                child: Icon(
                  Icons.account_tree_outlined,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'കുടുംബമാല (Coming Soon)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.teal,
                      ),
                    ),
                    SizedBox(height: 3),
                    Text(
                      'കുടുംബമാല ഫീച്ചർ ഉടൻ വരുന്നു (Coming Soon)',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ],
                ),
              ),
              Icon(Icons.arrow_forward_ios, size: 16, color: Colors.teal),
            ],
          ),
        ),
      ),
    );
  }
}
