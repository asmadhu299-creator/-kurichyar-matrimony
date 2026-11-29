import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'widgets/public_ad_poster_card.dart';
import 'widgets/video_kyc_urgent_banner.dart';

/// Displays pending verification status and live Firestore custom ads.
class FullScreenAdView extends StatefulWidget {
  const FullScreenAdView({super.key});
  @override
  State<FullScreenAdView> createState() => _FullScreenAdViewState();
}

class _FullScreenAdViewState extends State<FullScreenAdView> {
  String _currentUid = '';
  Stream<DocumentSnapshot<Map<String, dynamic>>>? _videoKycStream;
  Stream<QuerySnapshot<Map<String, dynamic>>>? _adsStream;

  @override
  void initState() {
    super.initState();
    if (Firebase.apps.isNotEmpty) {
      _currentUid = FirebaseAuth.instance.currentUser?.uid ?? '';
      final db = FirebaseFirestore.instance;
      if (_currentUid.trim().isNotEmpty) {
        _videoKycStream = db.collection('users').doc(_currentUid).snapshots();
      }
      _adsStream = db.collection('admin_custom_ads').where('is_active', isEqualTo: true).limit(20).snapshots();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('വാർത്തകളും പരസ്യങ്ങളും', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: const Color(0xFF1E3A8A),
        actions: [
          IconButton(icon: const Icon(Icons.logout, color: Colors.white), onPressed: () async => FirebaseAuth.instance.signOut()),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          VideoKycUrgentBanner(userId: _currentUid, stream: _videoKycStream),
          if (_adsStream == null)
            const Center(child: Text('നിലവിൽ വിവരങ്ങൾ ലഭ്യമല്ല'))
          else
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: _adsStream,
              builder: (_, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }
                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: Text('നിലവിൽ വിവരങ്ങൾ ലഭ്യമല്ല', style: TextStyle(color: Colors.grey))),
                  );
                }
                return Column(
                  children: docs.map((d) {
                    final r = d.data();
                    return PublicAdPosterCard(
                      imageUrl: (r['image_url'] ?? '').toString(),
                      title: (r['title'] ?? '').toString(),
                      subtitle: (r['description'] ?? r['subtitle'] ?? '').toString(),
                    );
                  }).toList(),
                );
              },
            ),
        ],
      ),
    );
  }
}
