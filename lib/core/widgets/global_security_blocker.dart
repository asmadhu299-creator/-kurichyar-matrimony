import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class GlobalSecurityBlocker extends StatefulWidget {
  final Widget child;

  const GlobalSecurityBlocker({super.key, required this.child});

  @override
  State<GlobalSecurityBlocker> createState() => _GlobalSecurityBlockerState();
}

class _GlobalSecurityBlockerState extends State<GlobalSecurityBlocker> {
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _profileSubscription;
  StreamSubscription<User?>? _authSub;

  bool _isBanned = false;

  @override
  void initState() {
    super.initState();
    try {
      _checkAndSubscribe();

      _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
        if (mounted) {
          _checkAndSubscribe();
        }
      });
    } catch (_) {}
  }

  void _checkAndSubscribe() {
    User? user;
    try {
      user = FirebaseAuth.instance.currentUser;
    } catch (_) {}

    if (user == null) {
      _cancelSubscription();
      if (mounted) {
        setState(() {
          _isBanned = false;
        });
      }
      return;
    }

    try {
      _profileSubscription?.cancel();
      _profileSubscription = FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(user.uid)
          .snapshots()
          .listen(
        (doc) {
          if (!doc.exists || !mounted) return;
          final profile = doc.data() ?? {};
          final dbStatus = profile['status']?.toString().toUpperCase();

          final isBanned = (profile['is_banned'] == true ||
                  profile['registration_status'] == 'banned') &&
              dbStatus != 'LIVE' &&
              dbStatus != 'APPROVED';

          setState(() {
            _isBanned = isBanned;
          });
        },
        onError: (err) {
          debugPrint('GlobalSecurityBlocker stream error: $err');
        },
      );
    } catch (_) {}
  }

  void _cancelSubscription() {
    _profileSubscription?.cancel();
    _profileSubscription = null;
  }

  @override
  void dispose() {
    _cancelSubscription();
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isBanned) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.block, size: 72, color: Colors.red),
                  const SizedBox(height: 16),
                  const Text(
                    'Account Suspended',
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Your account has been suspended by administration. Please contact support.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => FirebaseAuth.instance.signOut(),
                    child: const Text('Sign Out'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    return widget.child;
  }
}
