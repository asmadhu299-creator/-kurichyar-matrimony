import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../core/services/registration_route_helper.dart';
import '../../core/services/feature_toggle_service.dart';
import '../../core/widgets/matrimony_loading_screen.dart';
import 'family_tree_constants.dart';
import 'family_registration_screen.dart';
import 'realtime_family_tree_screen.dart';
import 'family_tree_disabled_view.dart';

// ==========================================
// 1. എൻട്രി പോയിന്റ് (MAIN GATEWAY SCREEN)
// ==========================================
class FamilyTreeModuleEntry extends StatefulWidget {
  final bool hideAppBar;
  const FamilyTreeModuleEntry({super.key, this.hideAppBar = false});

  @override
  State<FamilyTreeModuleEntry> createState() => _FamilyTreeModuleEntryState();
}

class _FamilyTreeModuleEntryState extends State<FamilyTreeModuleEntry> {
  bool _isChecking = true;
  bool _isRegistered = false;
  Map<String, dynamic>? _memberData;
  StreamSubscription<User?>? _fbAuthSub;
  Timer? _timeoutTimer;

  @override
  void initState() {
    super.initState();
    if (!FeatureToggleService.instance.isFamilyTreeEnabled) {
      _isChecking = false;
      return;
    }
    try {
      _checkRegistrationStatus();
      _listenToAuthChanges();

      // 2.5 സെക്കൻഡിൽ കൂടുതൽ വൈകിയാൽ ലോഡിംഗ് ഒഴിവാക്കി ഫോമിലേക്ക് അല്ലെങ്കിൽ പ്രിവ്യൂവിലേക്ക് മാറുന്നു
      _timeoutTimer = Timer(const Duration(milliseconds: 2500), () {
        if (mounted && _isChecking) {
          setState(() {
            _isChecking = false;
          });
        }
      });
    } catch (e) {
      debugPrint('[FamilyTreeModuleEntry] initState error: $e');
    }
  }

  @override
  void dispose() {
    _timeoutTimer?.cancel();
    _fbAuthSub?.cancel();
    super.dispose();
  }

  void _listenToAuthChanges() {
    try {
      _fbAuthSub = FirebaseAuth.instance.authStateChanges().listen((user) {
        if (!mounted) return;
        if (user != null && !_isRegistered) {
          _checkRegistrationStatus();
        }
      }, onError: (e) {
        debugPrint('[FamilyTreeModuleEntry] authStateChanges error: $e');
      });
    } catch (_) {}
  }

  /// 1. One-time Registration Check:
  /// - Reads local SharedPreferences state first for instant display
  /// - Verifies against database (Firestore `ft_members` or `is_registered == true`)
  /// - Persists status so Web reloads & tab switching never reset to the form
  Future<void> _checkRegistrationStatus() async {
    final prefs = await SharedPreferences.getInstance();

    // A. FAST-PATH: Check local state (SharedPreferences) first
    final localRegistered = prefs.getBool('ft_is_registered') ?? false;
    final cachedDataStr = prefs.getString('ft_member_data');
    if (localRegistered && cachedDataStr != null && cachedDataStr.isNotEmpty) {
      try {
        final cachedMap = jsonDecode(cachedDataStr) as Map<String, dynamic>;
        if (mounted) {
          setState(() {
            _isRegistered = true;
            _memberData = cachedMap;
            _isChecking = false;
          });
        }
      } catch (e) {
        debugPrint('[FamilyTree] Error parsing cached member data: $e');
      }
    }

    // B. Resolve Effective User ID across all auth sources
    final fbUser = FirebaseAuth.instance.currentUser;
    final cachedUid = prefs.getString('ft_member_uid') ??
        prefs.getString('auth_user_id') ??
        prefs.getString('pending_user_id') ??
        prefs.getString('user_id');
    final uid = fbUser?.uid ?? cachedUid ?? getEffectiveUserId();

    if (uid != null && uid.isNotEmpty) {
      setCachedEffectiveUserId(uid);
      try {
        // C. Check Firestore 'ft_members' by UID
        final doc = await FirebaseFirestore.instance
            .collection('ft_members')
            .doc(uid)
            .get(const GetOptions(source: Source.serverAndCache));

        if (doc.exists && doc.data() != null) {
          final data = doc.data()!;
          final isRegisteredDoc = data['is_registered'] == true ||
              (data['full_name'] != null && data['full_name'].toString().isNotEmpty) ||
              data['approval_status'] != null;

          if (isRegisteredDoc) {
            final cleanData = sanitizeForJson(data);
            await _persistRegistrationState(prefs, uid, cleanData);

            if (mounted) {
              setState(() {
                _isRegistered = true;
                _memberData = cleanData;
                _isChecking = false;
              });
            }
            return;
          }
        }

        // D. Fallback search by email
        final email = fbUser?.email ?? prefs.getString('auth_user_email');
        if (email != null && email.isNotEmpty) {
          final q = await FirebaseFirestore.instance
              .collection('ft_members')
              .where('email', isEqualTo: email)
              .limit(1)
              .get();
          if (q.docs.isNotEmpty) {
            final data = sanitizeForJson(q.docs.first.data());
            await _persistRegistrationState(prefs, uid, data);
            if (mounted) {
              setState(() {
                _isRegistered = true;
                _memberData = data;
                _isChecking = false;
              });
            }
            return;
          }
        }

        // E. Fallback search by phone
        final phone = fbUser?.phoneNumber ?? prefs.getString('auth_user_phone');
        if (phone != null && phone.isNotEmpty) {
          final cleanPhone = cleanPhoneNumber(phone);
          final q = await FirebaseFirestore.instance
              .collection('ft_members')
              .where('phone_clean', isEqualTo: cleanPhone)
              .limit(1)
              .get();
          if (q.docs.isNotEmpty) {
            final data = sanitizeForJson(q.docs.first.data());
            await _persistRegistrationState(prefs, uid, data);
            if (mounted) {
              setState(() {
                _isRegistered = true;
                _memberData = data;
                _isChecking = false;
              });
            }
            return;
          }
        }
      } catch (err) {
        debugPrint('[FamilyTree] Error checking Firestore ft_members: $err');
      }
    }

    // F. If local registration was true, maintain it
    if (localRegistered && _memberData != null) {
      if (mounted) {
        setState(() {
          _isRegistered = true;
          _isChecking = false;
        });
      }
      return;
    }

    // G. User is NOT registered -> Show registration form
    if (mounted) {
      setState(() {
        _isRegistered = false;
        _isChecking = false;
      });
    }
  }

  Future<void> _persistRegistrationState(
    SharedPreferences prefs,
    String uid,
    Map<String, dynamic> data,
  ) async {
    try {
      await prefs.setBool('ft_is_registered', true);
      await prefs.setString('ft_member_uid', uid);
      await prefs.setString('ft_member_data', jsonEncode(data));
      await RegistrationRouteHelper.persistWebSession(
        uid: uid,
        email: data['email']?.toString(),
        status: data['approval_status']?.toString() ?? 'pending',
        isSubmitted: true,
      );
    } catch (e) {
      debugPrint('[FamilyTree] Error persisting registration state: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!FeatureToggleService.instance.isFamilyTreeEnabled) {
      return FamilyTreeDisabledView(
        showBackButton: !widget.hideAppBar,
      );
    }

    // 1. Initial Checking State - കസ്റ്റം ആനിമേഷൻ ലോഡർ
    if (_isChecking) {
      return const MatrimonyLoadingScreen(
        statusText: 'കുടുംബ വിവരങ്ങൾ പരിശോധിക്കുന്നു...',
        hasScaffold: true,
      );
    }

    // 2. ALREADY REGISTERED:
    // Directly display the Family Tree view / pending approval screen.
    // Bypasses the registration form completely!
    if (_isRegistered && _memberData != null) {
      return RealtimeFamilyTreeScreen(
        currentUserId: _memberData?['uid']?.toString() ??
            _memberData?['id']?.toString() ??
            _memberData?['member_id']?.toString(),
      );
    }

    // 3. NOT REGISTERED:
    // Display the Family Tree Registration Form.
    // Once submitted, onRegistrationSuccess immediately updates state and persists.
    final currentUser = FirebaseAuth.instance.currentUser;
    return FamilyRegistrationScreen(
      hideAppBar: widget.hideAppBar,
      initialName: currentUser?.displayName,
      initialEmail: currentUser?.email,
      initialPhotoUrl: currentUser?.photoURL,
      onRegistrationSuccess: (submittedData) {
        setState(() {
          _isRegistered = true;
          _memberData = submittedData;
        });
      },
    );
  }
}
