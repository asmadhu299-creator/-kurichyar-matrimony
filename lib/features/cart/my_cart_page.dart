import 'package:flutter/material.dart';
import '../../core/localization/app_strings.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/models/models.dart';
import '../../core/utils/mock_data.dart';
import '../profile_detail/profile_detail_page.dart';

typedef ShortlistScreen = MyCartPage;

class MyCartPage extends StatefulWidget {
  const MyCartPage({super.key});

  @override
  State<MyCartPage> createState() => _MyCartPageState();
}

class _MyCartPageState extends State<MyCartPage> {
  bool _loading = true;
  List<UserProfile> _cartProfiles = [];

  @override
  void initState() {
    super.initState();
    _loadCart();
  }

  Future<void> _loadCart() async {
    final me = MockData().currentUser;
    if (me == null) return;
    final currentUserId =
        FirebaseAuth.instance.currentUser?.uid ?? me.id;

    final List<UserProfile> profiles = [];

    try {
      final snap = await FirebaseFirestore.instance
          .collection('user_shortlists')
          .where('user_id', isEqualTo: currentUserId)
          .get();

      for (var doc in snap.docs) {
        final data = doc.data();
        final pId = data['shortlisted_profile_id']?.toString() ??
            data['shortlisted_user_id']?.toString();
        if (pId != null && pId.isNotEmpty) {
          final cached = MockData().profiles.firstWhere(
            (p) => p.id == pId,
            orElse: () => UserProfile.guest(),
          );
          if (cached.id.isNotEmpty && cached.id != 'guest') {
            profiles.add(cached);
          } else {
            final pDoc = await FirebaseFirestore.instance
                .collection('kurichiyar_profiles')
                .doc(pId)
                .get();
            if (pDoc.exists && pDoc.data() != null) {
              final pData = Map<String, dynamic>.from(pDoc.data()!);
              pData['id'] = pDoc.id;
              profiles.add(UserProfile.fromMap(pData));
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Error loading user_shortlists: $e');
    }

    setState(() {
      _cartProfiles = profiles;
      _loading = false;
    });
  }

  Future<void> _removeFromCart(String savedProfileId) async {
    final me = MockData().currentUser;
    if (me == null) return;
    final currentUserId =
        FirebaseAuth.instance.currentUser?.uid ?? me.id;

    try {
      final snap = await FirebaseFirestore.instance
          .collection('user_shortlists')
          .where('user_id', isEqualTo: currentUserId)
          .where('shortlisted_profile_id', isEqualTo: savedProfileId)
          .get();

      for (var doc in snap.docs) {
        await doc.reference.delete();
      }

      setState(() {
        _cartProfiles.removeWhere((p) => p.id == savedProfileId);
      });
    } catch (e) {
      debugPrint('Error removing from cart: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('My Shortlist')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _cartProfiles.isEmpty
          ? const Center(
              child: Text(
                'Your shortlist is empty.\nTap the star icon on a profile to save it here!',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 16),
              ),
            )
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _cartProfiles.length,
              itemBuilder: (context, index) {
                final p = _cartProfiles[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    contentPadding: const EdgeInsets.all(8),
                    leading: CircleAvatar(
                      radius: 28,
                      backgroundImage: p.photoUrl.startsWith('http')
                          ? NetworkImage(p.photoUrl)
                          : const AssetImage('assets/images/default_avatar.png')
                                as ImageProvider,
                    ),
                    title: Text(
                      p.name,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      '${AppStrings.of(context, 'ageYears', args: {'age': '${p.age}'})} • ${p.job.isNotEmpty ? p.job : AppStrings.of(context, 'noJob')}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, color: Colors.red),
                      onPressed: () => _removeFromCart(p.id),
                    ),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) =>
                              ProfileDetailPage(profileId: p.id),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
    );
  }
}
