import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import 'package:audioplayers/audioplayers.dart' hide Source;
import '../../core/models/models.dart';
import '../../core/utils/mock_data.dart';
import '../../core/utils/chat_filter.dart';
import '../../core/widgets/chat_status_ticks.dart';
import '../../core/widgets/watermarked_image.dart';
import '../../core/services/firebase_firestore_service.dart';
import '../../core/kinship_validator.dart';
import '../../core/services/match_status_security_service.dart';
import '../calls/services/direct_call_launcher.dart';

class ChatConversationScreen extends StatefulWidget {
  final String receiverId;
  final String receiverName;
  final UserProfile? targetProfile;

  const ChatConversationScreen({
    super.key,
    required this.receiverId,
    required this.receiverName,
    this.targetProfile,
  });

  @override
  State<ChatConversationScreen> createState() => _ChatConversationScreenState();
}

class _ChatConversationScreenState extends State<ChatConversationScreen> {
  final FirestoreService _firestore = FirestoreService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final AudioRecorder _audioRecorder = AudioRecorder();

  List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true;
  bool _canChat = false;
  bool _isMutualAccepted = false;
  bool _isCheckingMutual = true;
  String? _roomId;

  // Stream Subscriptions
  StreamSubscription? _chatSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _myProfileSub;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _targetProfileSub;
  StreamSubscription? _mutualMatchSub1;
  StreamSubscription? _mutualMatchSub2;
  StreamSubscription? _mutualMatchSub3;
  StreamSubscription? _mutualMatchSub4;
  StreamSubscription? _mutualMatchSub5;

  bool _kinshipConflict = false;

  // Voice Note Recording State
  bool _isRecording = false;
  int _recordDurationSeconds = 0;
  Timer? _recordTimer;
  String? _recordedFilePath;
  bool _isUploadingAudio = false;

  String get _currentUserId {
    return FirebaseAuth.instance.currentUser?.uid ??
        MockData().currentUser?.id ??
        'user-1';
  }

  @override
  void initState() {
    super.initState();
    _initChatRoom();
  }

  Future<void> _initChatRoom() async {
    _roomId = await _firestore.createOrGetChatRoom(
      _currentUserId,
      widget.receiverId,
    );

    // Initial check for mutual acceptance and permissions
    await _checkMutualStatus();

    // Setup real-time listeners for mutual match status
    _setupMutualStatusListeners();

    // Subscribe to messages in this room
    _subscribeToMessages();

    // Setup kinship compatibility listeners
    _setupProfileListeners();
  }

  /// Verifies if BOTH users have mutually accepted each other's interest
  Future<void> _checkMutualStatus() async {
    try {
      final isMutual =
          await MatchStatusSecurityService.isMutualAcceptedWithApproval(
        currentUserId: _currentUserId,
        targetProfileId: widget.receiverId,
      );

      if (mounted) {
        setState(() {
          _isMutualAccepted = isMutual;
          _isCheckingMutual = false;
          _canChat = isMutual && !_kinshipConflict;
        });
      }
    } catch (e) {
      debugPrint('[Chat] Error checking mutual acceptance: $e');
      if (mounted) {
        setState(() {
          _isCheckingMutual = false;
        });
      }
    }
  }

  /// Listens to real-time changes in Firestore profile_interests and matches
  void _setupMutualStatusListeners() {
    _mutualMatchSub1?.cancel();
    _mutualMatchSub1 = FirebaseFirestore.instance
        .collection('profile_interests')
        .doc('${_currentUserId}_${widget.receiverId}')
        .snapshots()
        .listen((_) => _checkMutualStatus());

    _mutualMatchSub2?.cancel();
    _mutualMatchSub2 = FirebaseFirestore.instance
        .collection('profile_interests')
        .doc('${widget.receiverId}_$_currentUserId')
        .snapshots()
        .listen((_) => _checkMutualStatus());

    _mutualMatchSub3?.cancel();
    _mutualMatchSub3 = FirebaseFirestore.instance
        .collection('matches')
        .doc('${_currentUserId}_${widget.receiverId}')
        .snapshots()
        .listen((_) => _checkMutualStatus());

    _mutualMatchSub4?.cancel();
    _mutualMatchSub4 = FirebaseFirestore.instance
        .collection('matches')
        .doc('${widget.receiverId}_$_currentUserId')
        .snapshots()
        .listen((_) => _checkMutualStatus());

    if (_roomId != null) {
      _mutualMatchSub5?.cancel();
      _mutualMatchSub5 = FirebaseFirestore.instance
          .collection('chat_rooms')
          .doc(_roomId!)
          .snapshots()
          .listen((_) => _checkMutualStatus());
    }
  }

  void _setupProfileListeners() {
    final targetId = widget.targetProfile?.id ?? widget.receiverId;

    _myProfileSub?.cancel();
    _myProfileSub = FirebaseFirestore.instance
        .collection('kurichiyar_profiles')
        .doc(_currentUserId)
        .snapshots()
        .listen((_) => _revalidateKinship());

    _targetProfileSub?.cancel();
    _targetProfileSub = FirebaseFirestore.instance
        .collection('kurichiyar_profiles')
        .doc(targetId)
        .snapshots()
        .listen((_) => _revalidateKinship());

    _revalidateKinship();
  }

  Future<void> _revalidateKinship() async {
    final targetId = widget.targetProfile?.id ?? widget.receiverId;

    try {
      final myDoc = await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(_currentUserId)
          .get();
      final targetDoc = await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(targetId)
          .get();

      if (myDoc.exists &&
          targetDoc.exists &&
          myDoc.data() != null &&
          targetDoc.data() != null) {
        final me = UserProfile.fromMap(myDoc.data()!);
        final them = UserProfile.fromMap(targetDoc.data()!);

        final isValid = KinshipValidator.checkCompatibility(me, them);

        if (mounted) {
          setState(() {
            _kinshipConflict = !isValid;
            if (_kinshipConflict) {
              _canChat = false;
            } else {
              _canChat = _isMutualAccepted;
            }
          });
        }
      }
    } catch (e) {
      debugPrint('Error revalidating kinship: $e');
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _recordTimer?.cancel();
    _audioRecorder.dispose();
    _chatSub?.cancel();
    _myProfileSub?.cancel();
    _targetProfileSub?.cancel();
    _mutualMatchSub1?.cancel();
    _mutualMatchSub2?.cancel();
    _mutualMatchSub3?.cancel();
    _mutualMatchSub4?.cancel();
    _mutualMatchSub5?.cancel();
    super.dispose();
  }

  void _subscribeToMessages() {
    if (_roomId == null) return;
    _chatSub?.cancel();
    _chatSub = _firestore.streamChatMessages(_roomId!).listen((snapshot) {
      if (mounted) {
        setState(() {
          _messages = snapshot.docs
              .map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                return {
                  'id': doc.id,
                  'sender_id': data['senderId'],
                  'content': data['text'],
                  'type': data['type'] ?? 'text',
                  'audio_url': data['audioUrl'] ?? data['media_url'],
                  'duration': data['duration'] ?? data['duration_seconds'],
                  'created_at': (data['timestamp'] as Timestamp?)
                      ?.toDate()
                      .toIso8601String(),
                  'is_seen': data['isRead'] ?? false,
                };
              })
              .toList()
              .reversed
              .toList();
          _isLoading = false;
        });
        _scrollToBottom();
      }
    });
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ── FEATURE 1 & 2: Text Messaging & Prohibited Content Filtering ──────────

  Future<void> _sendMessage() async {
    // 1. Mutual Acceptance Guard
    if (!_isMutualAccepted) {
      _showMutualAcceptanceLockedDialog();
      return;
    }

    if (_kinshipConflict) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Kinship Conflict: Chat is permanently locked.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final text = _messageController.text.trim();
    if (text.isEmpty || _roomId == null) return;

    // 2. Contact & Social Media Blocking Check
    final validationResult = ChatFilter.validateMessage(text);
    if (validationResult.isBlocked) {
      _showProhibitedContentDialog(validationResult);
      return;
    }

    final senderId = _currentUserId;
    _messageController.clear();

    try {
      await _firestore.sendMessage(_roomId!, senderId, text);
      _scrollToBottom();
    } catch (e) {
      debugPrint('[ChatConversationScreen] Error sending message: $e');
    }
  }

  /// Displays warning alert when sharing phone numbers, emails, Instagram, or social IDs
  void _showProhibitedContentDialog(ProhibitedContentResult result) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.gpp_bad_rounded,
                color: Colors.red,
                size: 26,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'സുരക്ഷാ മുന്നറിയിപ്പ്',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'സന്ദേശങ്ങളിൽ ഫോൺ നമ്പർ, ഇമെയിൽ, Instagram അല്ലെങ്കിൽ മറ്റ് സോഷ്യൽ മീഡിയ വിവരങ്ങൾ പങ്കുവെക്കുന്നത് കർശനമായി നിരോധിച്ചിരിക്കുന്നു.',
              style: TextStyle(
                fontSize: 14,
                height: 1.4,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'കണ്ടെത്തിയത്: ${result.reasonMl}',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                      color: Colors.red,
                    ),
                  ),
                  if (result.matchedText.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '"${result.matchedText}"',
                      style: TextStyle(
                        fontStyle: FontStyle.italic,
                        fontSize: 12,
                        color: Colors.red.shade900,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Note: കുടുംബ സുരക്ഷ മുൻനിർത്തി അംഗീകൃത വഴികളിലൂടെ മാത്രമേ ഔദ്യോഗികമായി വിവരങ്ങൾ കൈമാറാൻ അനുവാദമുള്ളൂ.',
              style: TextStyle(fontSize: 11, color: Colors.grey),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            style: TextButton.styleFrom(
              foregroundColor: const Color(0xFF000080),
            ),
            child: const Text(
              'മനസ്സിലായി (I Understand)',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  /// Displays notice when user tries to interact before mutual acceptance
  void _showMutualAcceptanceLockedDialog() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.lock_rounded, color: Color(0xFF000080)),
            SizedBox(width: 8),
            Expanded(child: Text('ചാറ്റ് ലോക്ക് ചെയ്തിരിക്കുന്നു')),
          ],
        ),
        content: Text(
          'നിങ്ങൾ ഇരുവരും പരസ്പരം താല്പര്യം സ്വീകരിച്ചാൽ മാത്രമേ ${widget.receiverName}-മായി സന്ദേശങ്ങൾ അയക്കാനും ചാറ്റ് വിൻഡോ അൺലോക്ക് ചെയ്യാനും സാധിക്കൂ.',
          style: const TextStyle(height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('ശരി (OK)'),
          ),
        ],
      ),
    );
  }

  // ── FEATURE 3: Voice / Audio Recording & Playback ─────────────────────────

  Future<void> _startVoiceRecording() async {
    if (!_isMutualAccepted) {
      _showMutualAcceptanceLockedDialog();
      return;
    }

    try {
      final hasPerm = await _audioRecorder.hasPermission();
      if (!hasPerm) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'മൈക്രോഫോൺ അനുമതി ആവശ്യമാണ് (Microphone permission required)',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      final tempDir = await getTemporaryDirectory();
      final path =
          '${tempDir.path}/chat_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          sampleRate: 44100,
        ),
        path: path,
      );

      _recordedFilePath = path;
      _recordDurationSeconds = 0;
      _recordTimer?.cancel();
      _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (mounted) {
          setState(() => _recordDurationSeconds++);
        }
      });

      setState(() {
        _isRecording = true;
      });
    } catch (e) {
      debugPrint('[Chat] Error starting voice recording: $e');
    }
  }

  Future<void> _cancelVoiceRecording() async {
    try {
      _recordTimer?.cancel();
      await _audioRecorder.stop();
      if (_recordedFilePath != null) {
        final file = File(_recordedFilePath!);
        if (file.existsSync()) {
          file.deleteSync();
        }
      }
      setState(() {
        _isRecording = false;
        _recordDurationSeconds = 0;
        _recordedFilePath = null;
      });
    } catch (e) {
      debugPrint('[Chat] Error cancelling voice recording: $e');
      setState(() => _isRecording = false);
    }
  }

  Future<void> _stopAndSendVoiceRecording() async {
    if (!_isRecording) return;

    try {
      _recordTimer?.cancel();
      final path = await _audioRecorder.stop();
      final duration = _recordDurationSeconds;
      final finalPath = path ?? _recordedFilePath;

      setState(() {
        _isRecording = false;
        _recordDurationSeconds = 0;
        _recordedFilePath = null;
        _isUploadingAudio = true;
      });

      if (finalPath != null && File(finalPath).existsSync()) {
        await _uploadAndSendAudioNote(finalPath, duration);
      }
    } catch (e) {
      debugPrint('[Chat] Error stopping and sending voice recording: $e');
    } finally {
      if (mounted) {
        setState(() => _isUploadingAudio = false);
      }
    }
  }

  Future<void> _uploadAndSendAudioNote(
    String localPath,
    int durationSeconds,
  ) async {
    String audioUrl = localPath;

    try {
      final fileName =
          'voice_${DateTime.now().millisecondsSinceEpoch}_$_currentUserId.m4a';
      final ref = FirebaseStorage.instance
          .ref()
          .child('chat_voice_notes/$_roomId/$fileName');
      final file = File(localPath);
      final bytes = await file.readAsBytes();

      final uploadTask = await ref.putData(
        bytes,
        SettableMetadata(contentType: 'audio/m4a'),
      );
      audioUrl = await uploadTask.ref.getDownloadURL();
    } catch (e) {
      debugPrint('[Chat] Voice note storage upload error, using local/cached: $e');
    }

    final m = (durationSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (durationSeconds % 60).toString().padLeft(2, '0');
    final summaryText = '🎤 വോയ്‌സ് നോട്ട് ($m:$s)';

    try {
      await _firestore.sendMessage(
        _roomId!,
        _currentUserId,
        summaryText,
        type: 'audio',
        audioUrl: audioUrl,
        duration: durationSeconds,
      );
      _scrollToBottom();
    } catch (e) {
      debugPrint('[Chat] Error sending voice note to chat: $e');
    }
  }

  // ── BUILD UI ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final photoUrl = widget.targetProfile?.photoUrl ?? '';

    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: Colors.white24,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: photoUrl.startsWith('http')
                    ? WatermarkedImage(
                        imageUrl: photoUrl,
                        width: 36,
                        height: 36,
                      )
                    : const Icon(Icons.person, color: Colors.white, size: 20),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.receiverName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  Row(
                    children: [
                      Icon(
                        _isMutualAccepted ? Icons.lock_open : Icons.lock,
                        size: 11,
                        color: _isMutualAccepted
                            ? Colors.greenAccent
                            : Colors.amberAccent,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          _isMutualAccepted
                              ? 'Mutual Connected'
                              : 'Mutual Interest Locked 🔒',
                          style: TextStyle(
                            fontSize: 11,
                            color: _isMutualAccepted
                                ? Colors.greenAccent
                                : Colors.amberAccent,
                            fontWeight: FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'സുരക്ഷിത ഓഡിയോ കോൾ',
            icon: Icon(
              _isMutualAccepted && !_kinshipConflict ? Icons.call : Icons.lock_outline,
              color: _isMutualAccepted && !_kinshipConflict ? Colors.greenAccent : Colors.white54,
              size: 20,
            ),
            onPressed: () => _launchChatCall('audio'),
          ),
          IconButton(
            tooltip: 'സുരക്ഷിത വീഡിയോ കോൾ',
            icon: Icon(
              _isMutualAccepted && !_kinshipConflict ? Icons.videocam : Icons.videocam_off_outlined,
              color: _isMutualAccepted && !_kinshipConflict ? Colors.amberAccent : Colors.white54,
              size: 21,
            ),
            onPressed: () => _launchChatCall('video'),
          ),
        ],
      ),
      body: Column(
        children: [
          // ── MUTUAL ACCEPTANCE GUARD VIEW OR MESSAGE LIST ──
          Expanded(
            child: _isCheckingMutual
                ? const Center(child: CircularProgressIndicator())
                : !_isMutualAccepted
                    ? _buildMutualAcceptanceLockedView()
                    : _buildMessagesList(photoUrl),
          ),

          if (_kinshipConflict)
            Container(
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.red.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.red.shade400, width: 2),
              ),
              child: const Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.red),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "മുറയല്ല / പൊരുത്തമില്ല (Kinship Conflict: Shared Mother's Tharavadu / Lineage)",
                      style: TextStyle(
                        color: Colors.red,
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (_isUploadingAudio)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 16),
              color: Colors.blue.shade50,
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 14,
                    height: 14,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 8),
                  Text(
                    'വോയ്‌സ് മെസ്സേജ് അയക്കുന്നു (Sending audio)...',
                    style: TextStyle(fontSize: 12, color: Color(0xFF000080)),
                  ),
                ],
              ),
            ),

          // ── BOTTOM INPUT BAR (TEXT + VOICE RECORDING) ──
          _buildBottomInputBar(),
        ],
      ),
    );
  }

  Future<void> _launchChatCall(String callType) async {
    if (!_isMutualAccepted || _kinshipConflict) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _kinshipConflict
                ? 'പൊരുത്തക്കേട് ഉള്ളതിനാൽ കോൾ അനുവദനീയമല്ല.'
                : 'പരസ്പര താല്പര്യം സ്വീകരിച്ച ശേഷമേ സുരക്ഷിത കോൾ ചെയ്യാൻ കഴിയൂ.',
          ),
          backgroundColor: Colors.orange.shade800,
        ),
      );
      return;
    }
    final me = MockData().currentUser;
    await DirectCallLauncher.startDirectCall(
      context: context,
      callerId: _currentUserId,
      callerName: me?.name ?? 'User',
      targetUserId: widget.receiverId,
      targetUserName: widget.receiverName,
      callType: callType,
      callerProfile: me,
      isAdmin: me?.isAdmin == true,
    );
  }

  /// Lock view shown when mutual acceptance is not yet established
  Widget _buildMutualAcceptanceLockedView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: const Color(0xFF000080).withValues(alpha: 0.08),
                shape: BoxShape.circle,
                border: Border.all(
                  color: const Color(0xFF000080).withValues(alpha: 0.2),
                  width: 2,
                ),
              ),
              child: const Icon(
                Icons.lock_rounded,
                size: 64,
                color: Color(0xFF000080),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              "ചാറ്റ് വിൻഡോ ലോക്ക് ചെയ്തിരിക്കുന്നു",
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF000080),
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 10),
            Text(
              "രണ്ട് പേരും പരസ്പരം താല്പര്യം സ്വീകരിച്ചാൽ (Mutual Acceptance) മാത്രമേ ചാറ്റ് വിൻഡോയും സന്ദേശങ്ങളും പൂർണ്ണമായി അൺലോക്ക് ചെയ്യപ്പെടുകയുള്ളൂ.",
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade700,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: Colors.amber.shade900),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      "${widget.receiverName} താങ്കളുടെ താല്പര്യം സ്വീകരിക്കുമ്പോൾ ചാറ്റ് യാന്ത്രികമായി അൺലോക്ക് ചെയ്യപ്പെടും.",
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.amber.shade900,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _checkMutualStatus,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('സ്റ്റാറ്റസ് വീണ്ടും പരിശോധിക്കുക'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF000080),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Message List View
  Widget _buildMessagesList(String photoUrl) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_messages.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.chat_bubble_outline,
              size: 48,
              color: Colors.grey.shade400,
            ),
            const SizedBox(height: 12),
            Text(
              'No messages yet. Say hello to ${widget.receiverName}!',
              style: TextStyle(
                color: Colors.grey.shade600,
                fontSize: 14,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: _messages.length,
      itemBuilder: (context, index) {
        final msg = _messages[index];
        final isMe = msg['sender_id'] == _currentUserId;
        final isAudio = msg['type'] == 'audio' || msg['audio_url'] != null;
        final content = (msg['content'] ?? msg['message'] ?? '').toString();

        final createdAt = msg['created_at'] != null
            ? DateTime.tryParse(msg['created_at'].toString())?.toLocal()
            : null;
        final timeStr = createdAt != null
            ? '${createdAt.hour.toString().padLeft(2, '0')}:${createdAt.minute.toString().padLeft(2, '0')}'
            : '';

        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            mainAxisAlignment:
                isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (!isMe) ...[
                CircleAvatar(
                  radius: 14,
                  backgroundColor: Colors.blueGrey.shade100,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: photoUrl.startsWith('http')
                        ? Image.network(
                            photoUrl,
                            width: 28,
                            height: 28,
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) =>
                                const Icon(Icons.person, size: 16),
                          )
                        : const Icon(
                            Icons.person,
                            size: 16,
                            color: Color(0xFF000080),
                          ),
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  constraints: BoxConstraints(
                    maxWidth: MediaQuery.of(context).size.width * 0.78,
                  ),
                  decoration: BoxDecoration(
                    color: isMe
                        ? const Color(0xFF000080)
                        : Colors.white,
                    border: isMe
                        ? null
                        : Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(16),
                      topRight: const Radius.circular(16),
                      bottomLeft: Radius.circular(isMe ? 16 : 0),
                      bottomRight: Radius.circular(isMe ? 0 : 16),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.05),
                        blurRadius: 3,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: isMe
                        ? CrossAxisAlignment.end
                        : CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!isMe) ...[
                        Text(
                          widget.receiverName,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF000080),
                          ),
                        ),
                        const SizedBox(height: 3),
                      ],

                      // Message Payload: Audio Bubble OR Text
                      if (isAudio && msg['audio_url'] != null)
                        _ChatVoiceBubble(
                          audioUrl: msg['audio_url'].toString(),
                          isMe: isMe,
                          durationSeconds: msg['duration'] is int
                              ? msg['duration']
                              : int.tryParse(msg['duration']?.toString() ?? ''),
                        )
                      else
                        Text(
                          content,
                          style: TextStyle(
                            color: isMe ? Colors.white : Colors.black87,
                            fontSize: 15,
                            height: 1.3,
                          ),
                        ),

                      const SizedBox(height: 4),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (timeStr.isNotEmpty)
                            Text(
                              timeStr,
                              style: TextStyle(
                                fontSize: 10,
                                color: isMe
                                    ? Colors.white70
                                    : Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          if (isMe) ...[
                            const SizedBox(width: 4),
                            ChatStatusTicks.fromMap(
                              msg,
                              isMe: true,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              if (isMe) const SizedBox(width: 24),
              if (!isMe) const SizedBox(width: 24),
            ],
          ),
        );
      },
    );
  }

  /// Bottom Chat Input Bar with Voice Recording Controls
  Widget _buildBottomInputBar() {
    final m = (_recordDurationSeconds ~/ 60).toString().padLeft(2, '0');
    final s = (_recordDurationSeconds % 60).toString().padLeft(2, '0');

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: _isRecording
            ? Row(
                children: [
                  // Cancel / Delete Recording
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.red),
                    tooltip: 'Cancel recording',
                    onPressed: _cancelVoiceRecording,
                  ),
                  const SizedBox(width: 8),
                  // Blinking recording indicator and timer
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Colors.red.shade200),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(
                              color: Colors.red,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Recording... $m:$s',
                            style: const TextStyle(
                              color: Colors.red,
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const Spacer(),
                          const Icon(
                            Icons.graphic_eq,
                            color: Colors.red,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  // Send Audio Recording
                  CircleAvatar(
                    backgroundColor: Colors.green.shade700,
                    child: IconButton(
                      icon: const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 20,
                      ),
                      onPressed: _stopAndSendVoiceRecording,
                    ),
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      enabled: _canChat,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: !_isMutualAccepted
                            ? 'പരസ്പരം സ്വീകരിച്ച ശേഷം ചാറ്റ് അൺലോക്ക് ആകും 🔒'
                            : _kinshipConflict
                                ? 'Kinship conflict: Chat locked'
                                : 'സന്ദേശം അയക്കുക (Send a message)...',
                        hintStyle: TextStyle(
                          color: Colors.grey.shade500,
                          fontSize: 14,
                        ),
                        filled: true,
                        fillColor: Colors.grey.shade100,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  const SizedBox(width: 6),
                  // Voice Recording Mic Button
                  CircleAvatar(
                    backgroundColor: _canChat
                        ? const Color(0xFF000080)
                        : Colors.grey.shade400,
                    radius: 20,
                    child: IconButton(
                      icon: const Icon(
                        Icons.mic,
                        color: Colors.white,
                        size: 20,
                      ),
                      tooltip: 'Record Voice Note',
                      onPressed: _canChat ? _startVoiceRecording : null,
                    ),
                  ),
                  const SizedBox(width: 6),
                  // Send Message Button
                  CircleAvatar(
                    backgroundColor: _canChat
                        ? const Color(0xFF000080)
                        : Colors.grey.shade400,
                    radius: 20,
                    child: IconButton(
                      icon: const Icon(
                        Icons.send,
                        color: Colors.white,
                        size: 19,
                      ),
                      tooltip: 'Send Message',
                      onPressed: _canChat ? _sendMessage : null,
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

// ── INLINE VOICE BUBBLE WIDGET ───────────────────────────────────────────────

class _ChatVoiceBubble extends StatefulWidget {
  final String audioUrl;
  final bool isMe;
  final int? durationSeconds;

  const _ChatVoiceBubble({
    required this.audioUrl,
    required this.isMe,
    this.durationSeconds,
  });

  @override
  State<_ChatVoiceBubble> createState() => _ChatVoiceBubbleState();
}

class _ChatVoiceBubbleState extends State<_ChatVoiceBubble> {
  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  StreamSubscription? _durationSub;
  StreamSubscription? _positionSub;
  StreamSubscription? _completeSub;

  @override
  void initState() {
    super.initState();
    if (widget.durationSeconds != null && widget.durationSeconds! > 0) {
      _duration = Duration(seconds: widget.durationSeconds!);
    }
    _durationSub = _player.onDurationChanged.listen((d) {
      if (mounted) setState(() => _duration = d);
    });
    _positionSub = _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _completeSub = _player.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _isPlaying = false;
          _position = Duration.zero;
        });
      }
    });
  }

  @override
  void dispose() {
    _durationSub?.cancel();
    _positionSub?.cancel();
    _completeSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggleAudio() async {
    try {
      if (_isPlaying) {
        await _player.pause();
        if (mounted) setState(() => _isPlaying = false);
      } else {
        final url = widget.audioUrl;
        if (url.startsWith('http://') || url.startsWith('https://')) {
          await _player.play(UrlSource(url));
        } else {
          final cleanPath = url.replaceFirst('file://', '');
          await _player.play(DeviceFileSource(cleanPath));
        }
        if (mounted) setState(() => _isPlaying = true);
      }
    } catch (e) {
      debugPrint('[ChatVoiceBubble] Playback failed: $e');
    }
  }

  String _formatDuration(Duration d) {
    final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final activeColor =
        widget.isMe ? Colors.white : const Color(0xFF000080);
    final inactiveColor =
        widget.isMe ? Colors.white38 : Colors.grey.shade300;
    final textColor =
        widget.isMe ? Colors.white70 : Colors.grey.shade700;

    final maxMs = _duration.inMilliseconds.toDouble();
    final posMs = _position.inMilliseconds
        .toDouble()
        .clamp(0.0, maxMs > 0 ? maxMs : 1.0);

    return Container(
      constraints: const BoxConstraints(minWidth: 160, maxWidth: 220),
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: activeColor,
            radius: 18,
            child: IconButton(
              padding: EdgeInsets.zero,
              icon: Icon(
                _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: widget.isMe ? const Color(0xFF000080) : Colors.white,
                size: 22,
              ),
              onPressed: _toggleAudio,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SliderTheme(
                  data: SliderThemeData(
                    thumbShape:
                        const RoundSliderThumbShape(enabledThumbRadius: 6),
                    trackShape: const RectangularSliderTrackShape(),
                    trackHeight: 3,
                    activeTrackColor: activeColor,
                    inactiveTrackColor: inactiveColor,
                    thumbColor: activeColor,
                    overlayColor: activeColor.withValues(alpha: 0.2),
                  ),
                  child: Slider(
                    min: 0.0,
                    max: maxMs > 0 ? maxMs : 1.0,
                    value: posMs,
                    onChanged: (val) {
                      _player.seek(Duration(milliseconds: val.toInt()));
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        _formatDuration(_position),
                        style: TextStyle(fontSize: 10, color: textColor),
                      ),
                      Row(
                        children: [
                          Icon(Icons.mic, size: 11, color: textColor),
                          const SizedBox(width: 2),
                          Text(
                            _formatDuration(_duration),
                            style: TextStyle(fontSize: 10, color: textColor),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
