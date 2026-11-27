import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class WaitingScreen extends StatefulWidget {
  const WaitingScreen({super.key});

  @override
  State<WaitingScreen> createState() => _WaitingScreenState();
}

class _WaitingScreenState extends State<WaitingScreen> {
  // ഗാർഡ് ഫ്ലാഗ്: ഒരൊറ്റ തവണ മാത്രം നാവിഗേറ്റ് ചെയ്യുന്നുവെന്ന് ഉറപ്പാക്കാൻ
  bool _hasNavigated = false;
  bool _isLoading = false;
  bool _isManualRefreshing = false;
  String? _errorMessage;
  String? _currentUserId;
  final Map<String, dynamic> _profileData = {};

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<DocumentSnapshot>? _profileSubscription;
  StreamSubscription<DocumentSnapshot>? _userSubscription;
  StreamSubscription<DocumentSnapshot>? _profilesAltSubscription;

  @override
  void initState() {
    super.initState();
    // 1. Auth state changes വഴി ലോഗിൻ സ്റ്റാറ്റസ് ഉറപ്പുവരുത്തി ലിസണർ സജ്ജമാക്കുന്നു
    _authSubscription = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null && !_hasNavigated) {
        if (mounted) {
          setState(() => _currentUserId = user.uid);
        } else {
          _currentUserId = user.uid;
        }
        _startListeningApprovalStatus(user.uid);
      } else if (user == null && mounted && !_hasNavigated) {
        setState(() {
          _errorMessage = 'ലോഗിൻ വിവരങ്ങൾ ലഭ്യമല്ല. ദയവായി വീണ്ടും ലോഗിൻ ചെയ്യുക.';
        });
      }
    });

    final currentUser = FirebaseAuth.instance.currentUser;
    if (currentUser != null && currentUser.uid.isNotEmpty) {
      _currentUserId = currentUser.uid;
      _startListeningApprovalStatus(currentUser.uid);
    } else {
      SharedPreferences.getInstance().then((prefs) {
        final cachedId = prefs.getString('pending_user_id') ??
            prefs.getString('auth_user_id') ??
            prefs.getString('user_id') ??
            prefs.getString('uid');
        if (cachedId != null && cachedId.isNotEmpty && mounted) {
          setState(() {
            _currentUserId = cachedId;
          });
          _startListeningApprovalStatus(cachedId);
        }
      });
    }

    // Safeguard: Ensure loading state is released within 1.2s to prevent infinite spinner
    Timer(const Duration(milliseconds: 1200), () {
      if (mounted && _isLoading) {
        setState(() => _isLoading = false);
      }
    });
  }

  @override
  void dispose() {
    // മെമ്മറി ലീക്കും ആവശ്യമില്ലാത്ത ഇവന്റുകളും ഒഴിവാക്കാൻ എല്ലാ ലിസണറുകളും കാൻസൽ ചെയ്യുന്നു
    _cancelSubscriptions();
    _authSubscription?.cancel();
    _authSubscription = null;
    super.dispose();
  }

  void _cancelSubscriptions() {
    _profileSubscription?.cancel();
    _profileSubscription = null;
    _userSubscription?.cancel();
    _userSubscription = null;
    _profilesAltSubscription?.cancel();
    _profilesAltSubscription = null;
  }

  /// റിയൽ-ടൈം ഫയർസ്റ്റോർ ലിസണർ സജ്ജീകരിക്കുന്നു (kurichiyar_profiles, users, profiles)
  void _startListeningApprovalStatus([String? explicitUid]) {
    final uid = explicitUid ?? FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid.isEmpty) {
      if (mounted) {
        setState(() {
          _errorMessage = 'ലോഗിൻ വിവരങ്ങൾ ലഭ്യമല്ല. ദയവായി വീണ്ടും ലോഗിൻ ചെയ്യുക.';
        });
      }
      return;
    }
    if (_hasNavigated) return;

    _cancelSubscriptions();

    // 1. `kurichiyar_profiles/{uid}` റിയൽടൈം സ്ട്രീം
    try {
      _profileSubscription = FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(uid)
          .snapshots()
          .listen(
        (doc) {
          if (!mounted || _hasNavigated) return;
          if (doc.exists && doc.data() != null) {
            _processIncomingData(doc.data()!);
          }
        },
        onError: (err) {
          debugPrint('WaitingScreen kurichiyar_profiles stream notice: $err');
        },
      );
    } catch (e) {
      debugPrint('Error starting kurichiyar_profiles stream: $e');
    }

    // 2. `users/{uid}` റിയൽടൈം സ്ട്രീം
    try {
      _userSubscription = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .snapshots()
          .listen(
        (doc) {
          if (!mounted || _hasNavigated) return;
          if (doc.exists && doc.data() != null) {
            _processIncomingData(doc.data()!);
          }
        },
        onError: (err) {
          debugPrint('WaitingScreen users stream notice: $err');
        },
      );
    } catch (e) {
      debugPrint('Error starting users stream: $e');
    }

    // 3. `profiles/{uid}` റിയൽടൈം സ്ട്രീം
    try {
      _profilesAltSubscription = FirebaseFirestore.instance
          .collection('profiles')
          .doc(uid)
          .snapshots()
          .listen(
        (doc) {
          if (!mounted || _hasNavigated) return;
          if (doc.exists && doc.data() != null) {
            _processIncomingData(doc.data()!);
          }
        },
        onError: (err) {
          debugPrint('WaitingScreen profiles stream notice: $err');
        },
      );
    } catch (e) {
      debugPrint('Error starting profiles stream: $e');
    }
  }

  /// കളക്ഷനുകളിൽ നിന്നും വരുന്ന വിവരങ്ങൾ ക്രോഡീകരിച്ച് വിലയിരുത്തുന്നു
  void _processIncomingData(Map<String, dynamic> incoming) {
    if (!mounted || _hasNavigated) return;

    _profileData.addAll(incoming);

    if (mounted) {
      setState(() {
        _errorMessage = null;
      });
    }

    // അപ്രൂവൽ പരിശോധന
    _checkAndHandleApproval(_profileData);
  }

  /// അഡ്മിൻ അപ്രൂവൽ സ്റ്റാറ്റസ് കൃത്യമായി പരിശോധിക്കുന്നു (Fixed validation)
  bool _isApproved(Map<String, dynamic> data) {
    // 1. Boolean flags പരിശോധിക്കുന്നു
    final bool isApprovedBool = data['isApproved'] == true ||
        data['isApproved']?.toString().toLowerCase() == 'true' ||
        data['isApproved'] == 1 ||
        data['is_approved'] == true ||
        data['is_approved']?.toString().toLowerCase() == 'true' ||
        data['is_approved'] == 1 ||
        data['admin_approved'] == true ||
        data['approved'] == true ||
        data['verified'] == true;

    if (isApprovedBool) return true;

    // 2. String status values പരിശോധിക്കുന്നു
    final rawStatus = (data['approval_status'] ??
            data['approvalStatus'] ??
            data['status'] ??
            data['registration_status'] ??
            data['account_status'] ??
            '')
        .toString()
        .toLowerCase()
        .trim();

    return rawStatus == 'approved' ||
        rawStatus == 'verified' ||
        rawStatus == 'live' ||
        rawStatus == 'active' ||
        rawStatus == 'completed';
  }

  /// അപ്രൂവൽ ഉണ്ടെങ്കിൽ മാത്രം ഹോം സ്ക്രീനിലേക്ക് സുരക്ഷിതമായി നാവിഗേറ്റ് ചെയ്യുക
  void _checkAndHandleApproval(Map<String, dynamic> data) {
    if (_hasNavigated || !mounted) return;

    if (_isApproved(data)) {
      _triggerSafeHomeNavigation();
    }
  }

  /// WidgetsBinding.instance.addPostFrameCallback വഴി ഒരൊറ്റ തവണ മാത്രം സുരക്ഷിതമായി നാവിഗേറ്റ് ചെയ്യുന്നു
  Future<void> _triggerSafeHomeNavigation() async {
    if (_hasNavigated || !mounted) return;

    // മൾട്ടിപ്പിൾ നാവിഗേഷൻ തടയാൻ ഉടൻ ട്രൂ ആക്കുന്നു
    _hasNavigated = true;

    // റീഡയറക്ട് ചെയ്യുന്നതിന് മുൻപ് ലിസണറുകൾ കാൻസൽ ചെയ്യുന്നു
    _cancelSubscriptions();
    _authSubscription?.cancel();
    _authSubscription = null;

    // SharedPreferences-ൽ അപ്രൂവൽ സ്റ്റാറ്റസ് രേഖപ്പെടുത്തുന്നു (AuthWrapper റീഡയറക്ഷൻ സുഗമമാക്കാൻ)
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('approval_status', 'approved');
      await prefs.setBool('registration_submitted', false);
      await prefs.setBool('is_approved', true);
      await prefs.setBool('isApproved', true);
    } catch (e) {
      debugPrint('WaitingScreen SharedPreferences update notice: $e');
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/home', (route) => false);
      }
    });
  }

  /// യൂസർ "Refresh Status" ബട്ടൺ അമർത്തുമ്പോൾ ഫയർസ്റ്റോറിൽ നിന്ന് നേരിട്ട് വീണ്ടും പരിശോധിക്കുന്നു
  Future<void> _manualRefreshStatus() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ലോഗിൻ വിവരങ്ങൾ ലഭ്യമല്ല. ദയവായി വീണ്ടും ലോഗിൻ ചെയ്യുക.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    setState(() => _isManualRefreshing = true);

    try {
      // സർവറിൽ നിന്ന് നേരിട്ട് ലേറ്റസ്റ്റ് ഡാറ്റ ഫെച്ച് ചെയ്യുന്നു (kurichiyar_profiles, users, profiles)
      final results = await Future.wait([
        FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .doc(user.uid)
            .get(const GetOptions(source: Source.serverAndCache))
            .catchError((_) => null as dynamic),
        FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .get(const GetOptions(source: Source.serverAndCache))
            .catchError((_) => null as dynamic),
        FirebaseFirestore.instance
            .collection('profiles')
            .doc(user.uid)
            .get(const GetOptions(source: Source.serverAndCache))
            .catchError((_) => null as dynamic),
      ]);

      final kpSnap = results[0] as DocumentSnapshot?;
      final userSnap = results[1] as DocumentSnapshot?;
      final profSnap = results[2] as DocumentSnapshot?;

      final Map<String, dynamic> freshData = {};
      if (profSnap != null && profSnap.exists && profSnap.data() != null) {
        freshData.addAll(profSnap.data() as Map<String, dynamic>);
      }
      if (userSnap != null && userSnap.exists && userSnap.data() != null) {
        freshData.addAll(userSnap.data() as Map<String, dynamic>);
      }
      if (kpSnap != null && kpSnap.exists && kpSnap.data() != null) {
        freshData.addAll(kpSnap.data() as Map<String, dynamic>);
      }

      if (!mounted) return;

      if (freshData.isNotEmpty) {
        setState(() {
          _profileData.addAll(freshData);
        });
      }

      if (_isApproved(_profileData)) {
        await _triggerSafeHomeNavigation();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('പരിശോധന തുടരുകയാണ്. അഡ്മിൻ അപ്രൂവൽ ആയിട്ടില്ല.'),
            backgroundColor: Colors.orange,
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('സ്റ്റാറ്റസ് പരിശോധന പരാജയപ്പെട്ടു: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isManualRefreshing = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;
    final uid = _currentUserId ?? currentUser?.uid;

    return StreamBuilder<DocumentSnapshot>(
      stream: uid != null
          ? FirebaseFirestore.instance
              .collection('kurichiyar_profiles')
              .doc(uid)
              .snapshots()
          : null,
      builder: (context, snapshot) {
        // 1. Cleanly handle snapshot arrival and automatically trigger navigation
        if (snapshot.hasData && snapshot.data != null && snapshot.data!.exists) {
          final docData = snapshot.data!.data() as Map<String, dynamic>? ?? {};
          _profileData.addAll(docData);
          if (_isApproved(docData)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _triggerSafeHomeNavigation();
            });
          }
        }

        // 2. Handle connection state cleanly - never block screen with infinite white loader
        final bool isStreamWaiting = snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData;

        final status = (_profileData['status'] ?? '').toString().toUpperCase();
        final approvalStatus = (_profileData['approval_status'] ?? '').toString().toUpperCase();
        final bool isRejected = status == 'REJECTED' || approvalStatus == 'REJECTED';
        final String? rejectReason = _profileData['reject_reason'] ?? _profileData['rejection_reason'];

        return Scaffold(
          backgroundColor: Colors.white,
          appBar: AppBar(
            title: const Text('അക്കൗണ്ട് പരിശോധനയിൽ'),
            automaticallyImplyLeading: false,
            actions: [
              IconButton(
                tooltip: 'ലോഗൗട്ട്',
                icon: const Icon(Icons.logout),
                onPressed: () async {
                  _cancelSubscriptions();
                  await FirebaseAuth.instance.signOut();
                  if (context.mounted) {
                    Navigator.of(context).pushNamedAndRemoveUntil('/login', (route) => false);
                  }
                },
              ),
            ],
          ),
          body: SafeArea(
            child: _errorMessage != null && _profileData.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline, size: 60, color: Colors.red),
                          const SizedBox(height: 16),
                          Text(_errorMessage!, textAlign: TextAlign.center, style: const TextStyle(color: Colors.red)),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: () => _startListeningApprovalStatus(),
                            child: const Text('വീണ്ടും ശ്രമിക്കുക'),
                          ),
                        ],
                      ),
                    ),
                  )
                : Center(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 32.0),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          if (isStreamWaiting || _isManualRefreshing)
                            const Padding(
                              padding: EdgeInsets.only(bottom: 16.0),
                              child: LinearProgressIndicator(
                                backgroundColor: Color(0xFFE2E8F0),
                                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF000080)),
                                minHeight: 3,
                              ),
                            ),
                          // സ്റ്റാറ്റസ് ഐക്കൺ
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isRejected ? Colors.red.shade50 : Colors.blue.shade50,
                            ),
                            child: Icon(
                              isRejected ? Icons.cancel_outlined : Icons.hourglass_top_rounded,
                              size: 80,
                              color: isRejected ? Colors.red : Colors.blue.shade800,
                            ),
                          ),
                          const SizedBox(height: 28),
                          // തലക്കെട്ട്
                          Text(
                            isRejected
                                ? 'പ്രൊഫൈൽ അംഗീകരിച്ചില്ല'
                                : 'അക്കൗണ്ട് പരിശോധനയിലാണ്\n(Account Under Verification)',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                              height: 1.3,
                              color: Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(height: 16),
                          // വിശദീകരണം
                          Text(
                            isRejected
                                ? (rejectReason ?? 'നിങ്ങൾ നൽകിയ വിവരങ്ങളിൽ അവ്യക്തതയുള്ളതിനാൽ അഡ്മിൻ പ്രൊഫൈൽ താൽക്കാലികമായി നിരസിച്ചിരിക്കുന്നു. കൂടുതൽ വിവരങ്ങൾക്ക് ദയവായി അഡ്മിനുമായി ബന്ധപ്പെടുക.')
                                : 'നിങ്ങളുടെ മാട്രിമോണി പ്രൊഫൈൽ വിവരങ്ങൾ അഡ്മിൻ പാനലിൽ പരിശോധിച്ചുകൊണ്ടിരിക്കുകയാണ്. അഡ്മിൻ അംഗീകാരം (Approval) നൽകിയ ഉടൻ ആപ്പ് തനിയെ മെയിൻ സ്ക്രീനിലേക്ക് തുറക്കപ്പെടുന്നതാണ്.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey.shade700,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 28),
                          // തത്സമയ സ്റ്റാറ്റസ് ബാഡ്ജ്
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                            decoration: BoxDecoration(
                              color: isRejected ? Colors.red.shade50 : Colors.amber.shade50,
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                color: isRejected ? Colors.red.shade300 : Colors.amber.shade400,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: isRejected
                                      ? const Icon(Icons.close, size: 14, color: Colors.red)
                                      : const CircularProgressIndicator(strokeWidth: 2, color: Colors.orange),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  isRejected ? 'Status: Rejected' : 'Status: Verification Pending',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 13,
                                    color: isRejected ? Colors.red.shade900 : Colors.orange.shade900,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 36),
                          // "Refresh Status" ബട്ടൺ (മാനുവൽ പരിശോധനയ്ക്ക്)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: _isManualRefreshing ? null : _manualRefreshStatus,
                              icon: _isManualRefreshing
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.refresh),
                              label: Text(
                                _isManualRefreshing ? 'പരിശോധിക്കുന്നു...' : 'സ്റ്റാറ്റസ് പരിശോധിക്കുക (Refresh Status)',
                                style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                              ),
                              style: ElevatedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          // അഡ്മിനെ വിളിക്കാനുള്ള കോണ്ടാക്ട് ഓപ്ഷൻ
                          TextButton.icon(
                            onPressed: () {
                              showDialog(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: const Text('അഡ്മിൻ ഹെൽപ്പ്‌ലൈൻ'),
                                  content: const Text('രജിസ്ട്രേഷൻ വേരിഫിക്കേഷനുമായി ബന്ധപ്പെട്ട് എന്തെങ്കിലും സംശയങ്ങൾ ഉണ്ടെങ്കിൽ അഡ്മിനുമായി നേരിട്ട് ബന്ധപ്പെടാം.'),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text('ശരി'),
                                    ),
                                  ],
                                ),
                              );
                            },
                            icon: const Icon(Icons.phone_in_talk, size: 18),
                            label: const Text('അഡ്മിനുമായി ബന്ധപ്പെടുക'),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }
}
