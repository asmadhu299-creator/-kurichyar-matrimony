import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'family_tree_login_screen.dart';
import 'realtime_family_tree_screen.dart';

/// Alias for FamilyTreeLoginScreen to support universal naming
typedef LoginScreen = FamilyTreeLoginScreen;

/// Universal Family Tree Navigation Handler
/// Directly navigates into RealtimeFamilyTreeScreen with live Firestore sync
Future<void> handleFamilyTreeNavigation(BuildContext context) async {
  final user = FirebaseAuth.instance.currentUser;
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => RealtimeFamilyTreeScreen(
        currentUserId: user?.uid,
      ),
    ),
  );
}

/// Universal Family Tree Guide Card Widget
/// Reusable card component for Guest Screen, Main Screen, and Dashboard
class FamilyTreeGuideCardWidget extends StatelessWidget {
  final VoidCallback? onTap;

  const FamilyTreeGuideCardWidget({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      elevation: 3,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      color: const Color(0xFFE8F5E9),
      child: InkWell(
        onTap: onTap ?? () => handleFamilyTreeNavigation(context),
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14.0),
          child: Row(
            children: [
              const CircleAvatar(
                backgroundColor: Colors.teal,
                child: Icon(
                  Icons.account_tree_outlined,
                  color: Colors.white,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'കുടുംബ വൃക്ഷം / പാരമ്പര്യം (Family Tree Guide)',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Colors.teal,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '57 തറവാടുകളുടെയും പന്തി/ബന്ധു പാരമ്പര്യത്തിന്റെയും വിവരങ്ങൾ കാണുക',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: Colors.grey.shade800,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.arrow_forward_ios,
                size: 16,
                color: Colors.teal,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
