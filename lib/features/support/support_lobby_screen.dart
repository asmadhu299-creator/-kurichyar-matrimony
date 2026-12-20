import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/services/direct_support_call_service.dart';
import '../../core/services/main_screen_access_guard.dart';

/// Support Lobby screen where users wait for Admin / Live Support,
/// listening to live spoken announcements from Firebase Firestore in Malayalam.
class SupportLobbyScreen extends StatefulWidget {
  final String? callId;
  final String? userId;
  final String? userName;

  const SupportLobbyScreen({
    super.key,
    this.callId,
    this.userId,
    this.userName,
  });

  @override
  State<SupportLobbyScreen> createState() => _SupportLobbyScreenState();
}

class _SupportLobbyScreenState extends State<SupportLobbyScreen> {
  final FlutterTts flutterTts = FlutterTts();
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _announcementSub;

  String _currentNotice = '';
  String _lastSpokenNotice = '';
  bool _isAudioEnabled = true;

  @override
  void initState() {
    super.initState();
    _initTts();
    listenToAnnouncements();
  }

  Future<void> _initTts() async {
    try {
      await flutterTts.setLanguage("ml-IN");
      await flutterTts.setSpeechRate(0.5);
      await flutterTts.setVolume(1.0);
      await flutterTts.setPitch(1.0);
    } catch (e) {
      debugPrint("TTS init error in lobby: $e");
    }
  }

  // ഫയർബേസിലെ അഡ്മിൻ അനൗൺസ്മെന്റ് ലൈവ് ആയി ചെക്ക് ചെയ്ത് വോയ്സ് ആക്കുക
  void listenToAnnouncements() {
    _announcementSub?.cancel();
    _announcementSub = FirebaseFirestore.instance
        .collection('system_announcements')
        .doc('latest_notice')
        .snapshots()
        .listen((snapshot) async {
      if (!mounted) return;
      if (snapshot.exists) {
        final noticeMessage = snapshot.data()?['message']?.toString() ?? '';
        setState(() {
          _currentNotice = noticeMessage;
        });

        if (noticeMessage.isNotEmpty &&
            noticeMessage != _lastSpokenNotice &&
            _isAudioEnabled) {
          _lastSpokenNotice = noticeMessage;
          await _speakNotice(noticeMessage);
        }
      }
    }, onError: (err) {
      debugPrint("Announcements listener error: $err");
    });
  }

  Future<void> _speakNotice(String message) async {
    try {
      await flutterTts.stop();
      await flutterTts.setLanguage("ml-IN"); // മലയാളം ഭാഷ സെറ്റ് ചെയ്യുന്നു
      await flutterTts.setSpeechRate(0.5); // വായനയുടെ വേഗത ക്രമീകരിക്കുന്നു
      await flutterTts.speak("അഡ്മിന്റെ പുതിയ അറിയിപ്പ്: $message");
    } catch (e) {
      debugPrint("TTS speak error: $e");
    }
  }

  Future<void> _leaveLobby() async {
    if (widget.callId != null && widget.callId!.isNotEmpty) {
      await DirectSupportCallService.updateCallStatus(widget.callId!, 'ended');
    }
    if (mounted) {
      Navigator.pop(context);
    }
  }

  @override
  void dispose() {
    _announcementSub?.cancel();
    flutterTts.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const primaryColor = Color(0xFF000080);

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          tooltip: 'പിന്നോട്ട് (Back)',
          onPressed: () {
            if (Navigator.canPop(context)) {
              Navigator.pop(context);
            } else {
              MainScreenAccessGuard.navigateIfAllowed(context, replace: true);
            }
          },
        ),
        title: const Text(
          'സപ്പോർട്ട് ലോബി',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        backgroundColor: primaryColor,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            tooltip: _isAudioEnabled ? 'ശബ്ദം ഓഫ് ചെയ്യുക' : 'ശബ്ദം ഓൺ ചെയ്യുക',
            icon: Icon(
              _isAudioEnabled ? Icons.volume_up : Icons.volume_off,
              color: _isAudioEnabled ? Colors.greenAccent : Colors.white70,
            ),
            onPressed: () {
              setState(() {
                _isAudioEnabled = !_isAudioEnabled;
                if (!_isAudioEnabled) {
                  flutterTts.stop();
                } else if (_currentNotice.isNotEmpty) {
                  _speakNotice(_currentNotice);
                }
              });
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Spacer(),

              // Animated waiting pulse circle
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: primaryColor.withValues(alpha: 0.08),
                    ),
                  ),
                  Container(
                    width: 90,
                    height: 90,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: primaryColor.withValues(alpha: 0.15),
                    ),
                  ),
                  const SizedBox(
                    width: 60,
                    height: 60,
                    child: CircularProgressIndicator(
                      strokeWidth: 3.5,
                      valueColor: AlwaysStoppedAnimation<Color>(primaryColor),
                    ),
                  ),
                  const Icon(
                    Icons.headset_mic_rounded,
                    size: 28,
                    color: primaryColor,
                  ),
                ],
              ),
              const SizedBox(height: 32),

              const Text(
                'അഡ്മിൻ ലൈനിലേക്ക് വരുന്നതുവരെ കാത്തിരിക്കൂ...\nപ്രധാന അറിയിപ്പുകൾ വോയ്സ് ആയി കേൾക്കാവുന്നതാണ്.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.6,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF2C3E50),
                ),
              ),

              const SizedBox(height: 28),

              // Latest Announcement Live Card
              if (_currentNotice.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border(
                      top: BorderSide(color: Colors.orange.shade300, width: 2),
                      bottom: BorderSide(color: Colors.grey.shade200),
                      left: BorderSide(color: Colors.grey.shade200),
                      right: BorderSide(color: Colors.grey.shade200),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.campaign, color: Colors.orange.shade800, size: 20),
                          const SizedBox(width: 8),
                          Text(
                            'തത്സമയ അറിയിപ്പ്',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: Colors.orange.shade900,
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            icon: const Icon(Icons.replay_circle_filled, size: 20),
                            color: primaryColor,
                            tooltip: 'വീണ്ടും കേൾക്കുക',
                            onPressed: () => _speakNotice(_currentNotice),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _currentNotice,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Colors.black87,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),

              const Spacer(),

              if (widget.userId != null && widget.userId!.isNotEmpty) ...[
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green.shade700,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    icon: const Icon(Icons.phone_in_talk, size: 20),
                    label: const Text(
                      'സപ്പോർട്ട് കോളിലേക്ക് പ്രവേശിക്കുക',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                    ),
                    onPressed: () => startUserSupportCall(
                      context,
                      widget.userName ?? 'User',
                      widget.userId!,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // Leave / End Button
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red.shade700,
                    side: BorderSide(color: Colors.red.shade300),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.call_end, size: 20),
                  label: const Text(
                    'ലോബിയിൽ നിന്ന് പുറത്തുകടക്കുക',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                  onPressed: _leaveLobby,
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}
