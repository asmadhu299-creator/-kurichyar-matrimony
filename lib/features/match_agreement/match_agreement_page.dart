import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/models/models.dart';
import '../../core/services/support_contact_service.dart';
import '../../core/widgets/logo_widget.dart'; // Import LogoWidget

class MatchAgreementPage extends StatefulWidget {
  final UserProfile currentUser;
  final UserProfile targetProfile;

  const MatchAgreementPage({
    super.key,
    required this.currentUser,
    required this.targetProfile,
  });

  @override
  State<MatchAgreementPage> createState() => _MatchAgreementPageState();
}

class _MatchAgreementPageState extends State<MatchAgreementPage> {
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  bool _isLoading = false;
  bool _isOtpSent = false;
  String? _error;
  bool _isMeVerified = false;
  bool _isTargetVerified = false;
  String? _matchId;

  @override
  void initState() {
    super.initState();
    _fetchOrCreateMatchId();
  }

  Future<void> _fetchOrCreateMatchId() async {
    setState(() => _isLoading = true);
    try {
      final me = widget.currentUser.id;
      final target = widget.targetProfile.id;

      Map<String, dynamic>? res;
      // 1. Try to find existing match where sender=me, receiver=target
      final q1 = await FirebaseFirestore.instance
          .collection('profile_matches')
          .where('sender_id', isEqualTo: me)
          .where('receiver_id', isEqualTo: target)
          .limit(1)
          .get();

      if (q1.docs.isNotEmpty) {
        res = Map<String, dynamic>.from(q1.docs.first.data());
        res['id'] = q1.docs.first.id;
      }

      // 2. Try where sender=target, receiver=me
      if (res == null) {
        final q2 = await FirebaseFirestore.instance
            .collection('profile_matches')
            .where('sender_id', isEqualTo: target)
            .where('receiver_id', isEqualTo: me)
            .limit(1)
            .get();
        if (q2.docs.isNotEmpty) {
          res = Map<String, dynamic>.from(q2.docs.first.data());
          res['id'] = q2.docs.first.id;
        }
      }

      // 3. Insert new row as AGREED
      if (res == null) {
        final newDoc = await FirebaseFirestore.instance
            .collection('profile_matches')
            .add({
              'sender_id': me,
              'receiver_id': target,
              'status': 'AGREED',
              'is_bride_parent_verified': false,
              'is_groom_parent_verified': false,
              'created_at': FieldValue.serverTimestamp(),
            });
        _matchId = newDoc.id;
        res = {
          'id': newDoc.id,
          'is_bride_parent_verified': false,
          'is_groom_parent_verified': false,
        };
      } else {
        _matchId = res['id'];
      }

      await _checkVerificationStatus(res);
    } catch (e) {
      debugPrint("Error fetching match ID: $e");
    }
  }

  Future<void> _checkVerificationStatus(Map<String, dynamic>? res) async {
    setState(() => _isLoading = true);
    try {
      if (res == null && _matchId != null) {
        final doc = await FirebaseFirestore.instance
            .collection('profile_matches')
            .doc(_matchId!)
            .get();
        if (doc.exists && doc.data() != null) {
          res = Map<String, dynamic>.from(doc.data()!);
          res['id'] = doc.id;
        }
      }

      if (res != null) {
        final isBride = widget.currentUser.gender == Gender.female;

        setState(() {
          _isMeVerified = isBride
              ? (res!['is_bride_parent_verified'] == true)
              : (res!['is_groom_parent_verified'] == true);
          _isTargetVerified = isBride
              ? (res['is_groom_parent_verified'] == true)
              : (res['is_bride_parent_verified'] == true);
        });
      }
    } catch (e) {
      debugPrint("Error checking verification: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _sendOtpToAdmin() async {
    if (_phoneController.text.trim().length < 10) {
      setState(() => _error = 'Please enter a valid 10-digit phone number.');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      // 1. Generate 6 digit code
      final code = (100000 + DateTime.now().microsecondsSinceEpoch % 900000)
          .toString();
      final parentPhone = _phoneController.text.trim();

      // 2. Insert/Update DB without onConflict/upsert
      final existingSnap = await FirebaseFirestore.instance
          .collection('parent_confirmations')
          .where('match_id', isEqualTo: _matchId!)
          .where('user_id', isEqualTo: widget.currentUser.id)
          .limit(1)
          .get();

      if (existingSnap.docs.isNotEmpty) {
        await existingSnap.docs.first.reference.update({
          'parent_phone': parentPhone,
          'otp_code': code,
          'updated_at': FieldValue.serverTimestamp(),
        });
      } else {
        await FirebaseFirestore.instance.collection('parent_confirmations').add({
          'match_id': _matchId!,
          'user_id': widget.currentUser.id,
          'parent_phone': parentPhone,
          'otp_code': code,
          'created_at': FieldValue.serverTimestamp(),
        });
      }

      // 3. Open WhatsApp trigger
      final isBride = widget.currentUser.gender == Gender.female;
      final role = isBride ? "വധു" : "വരൻ";
      final msg = "$role, കോഡ്: $code. രക്ഷിതാവിന്റെ നമ്പർ: $parentPhone.";

      final url = Uri.parse(
        "whatsapp://send?phone=${SupportContactService.instance.current.dialablePhone}&text=${Uri.encodeComponent(msg)}",
      );
      if (await canLaunchUrl(url)) {
        await launchUrl(url);
      }

      setState(() {
        _isOtpSent = true;
      });
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _verifyOtp() async {
    if (_otpController.text.trim().length != 6) {
      setState(() => _error = 'Please enter the 6-digit OTP.');
      return;
    }

    setState(() {
      _isLoading = true;
      _error = null;
    });

    try {
      final code = _otpController.text.trim();

      // Master Bypass for Local Testing
      QuerySnapshot<Map<String, dynamic>> checkSnap;
      if (code == '101337') {
        // Bypass verification and fetch the row ID to update it
        checkSnap = await FirebaseFirestore.instance
            .collection('parent_confirmations')
            .where('match_id', isEqualTo: _matchId!)
            .where('user_id', isEqualTo: widget.currentUser.id)
            .limit(1)
            .get()
            .timeout(const Duration(seconds: 10));
      } else {
        // Normal verification
        checkSnap = await FirebaseFirestore.instance
            .collection('parent_confirmations')
            .where('match_id', isEqualTo: _matchId!)
            .where('user_id', isEqualTo: widget.currentUser.id)
            .where('otp_code', isEqualTo: code)
            .limit(1)
            .get()
            .timeout(const Duration(seconds: 10));
      }

      if (checkSnap.docs.isEmpty) {
        setState(() => _error = 'Invalid OTP Code.');
        return;
      }

      // Mark as verified
      await checkSnap.docs.first.reference
          .update({'is_verified': true, 'updated_at': FieldValue.serverTimestamp()})
          .timeout(const Duration(seconds: 10));

      final isBride = widget.currentUser.gender == Gender.female;
      final column = isBride
          ? 'is_bride_parent_verified'
          : 'is_groom_parent_verified';

      // Update match status
      await FirebaseFirestore.instance
          .collection('profile_matches')
          .doc(_matchId!)
          .update({column: true, 'updated_at': FieldValue.serverTimestamp()})
          .timeout(const Duration(seconds: 10));

      await _checkVerificationStatus(null);

      if (_isMeVerified && _isTargetVerified && mounted) {
        // Final Match Confirmed
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => AlertDialog(
            title: const Row(
              children: [
                Icon(Icons.handshake, color: Colors.green),
                SizedBox(width: 8),
                Expanded(
                  child: Text('Match Confirmed!'),
                ),
              ],
            ),
            content: const Text(
              'Both sides have successfully verified their parent codes. The match is fully confirmed!',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.pop(context); // close agreement page
                },
                child: const Text('OK'),
              ),
            ],
          ),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Your Parent Verification is successful! Waiting for the other party.',
            ),
          ),
        );
      }
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Parental Consent')),
      body: _isLoading && !_isOtpSent && !_isMeVerified
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const LogoWidget(height: 80),
                  const SizedBox(height: 24),

                  if (_isMeVerified) ...[
                    const Icon(
                      Icons.check_circle,
                      color: Colors.green,
                      size: 64,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Your Parent is Verified!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (!_isTargetVerified)
                      const Text(
                        'Waiting for the other party to complete their parental verification...',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey),
                      ),
                  ] else if (!_isOtpSent) ...[
                    const Text(
                      'Parent Verification Required',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'To finalize this match, please provide your parent\'s phone number. You will request an OTP code from the Admin via WhatsApp.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'അമ്മയുടെ/അച്ഛന്റെ ഫോൺ നമ്പർ (/)',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      decoration: InputDecoration(
                        hintText: 'Enter 10-digit mobile number',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        prefixIcon: const Icon(Icons.phone),
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: Colors.red),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ElevatedButton(
                      onPressed: _isLoading ? null : _sendOtpToAdmin,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF000080),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: _isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text('Request OTP from Admin'),
                    ),
                  ] else ...[
                    const Icon(Icons.security, color: Colors.amber, size: 64),
                    const SizedBox(height: 16),
                    const Text(
                      'Enter OTP Code',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Please enter the 6-digit code provided by the Admin.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 24),
                    TextField(
                      controller: _otpController,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.center,
                      maxLength: 6,
                      style: const TextStyle(
                        fontSize: 24,
                        letterSpacing: 8,
                        fontWeight: FontWeight.bold,
                      ),
                      decoration: InputDecoration(
                        hintText: '      6           ',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (_error != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Text(
                          _error!,
                          style: const TextStyle(color: Colors.red),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ElevatedButton(
                      onPressed: _isLoading ? null : _verifyOtp,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      child: _isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text('Verify OTP'),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
