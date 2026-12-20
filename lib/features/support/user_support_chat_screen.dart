import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import '../../core/services/direct_support_call_service.dart';
import '../../core/services/main_screen_access_guard.dart';
import '../../core/services/malayalam_tts_service.dart';
import '../../core/services/notification_manager.dart';
import '../../core/services/rule_based_chatbot_service.dart';
import '../../core/services/support_unread_service.dart';
import '../../core/services/tharavadu_chat_matching_service.dart';
import '../../core/utils/gemini_helper.dart';
import '../../widgets/support/chat_message_bubble.dart';
import '../moiety_checker/checker_screen.dart';
import '../profile_detail/profile_detail_page.dart';
import '../../core/services/first_use_helper_service.dart';
import '../../core/services/malayalam_speech_service.dart';
import '../../core/services/profile_email_lookup_helper.dart';
import '../../core/services/registration_route_helper.dart';
import '../../core/widgets/voiceover_player.dart';
import '../../core/utils/mock_data.dart';
import '../../core/widgets/one_time_malayalam_helper_card.dart';
import 'support_lobby_screen.dart';

/// Clean, professional Support Desk screen with integrated offline Chatbot, FAQ Chips, and Admin Escalation.
enum LiveVoiceState {
  off,
  listening,
  transcribing,
  thinking,
  speaking,
}

class UserSupportChatScreen extends StatefulWidget {
  final String userId;
  final String userName;

  const UserSupportChatScreen({
    super.key,
    required this.userId,
    required this.userName,
  });

  @override
  State<UserSupportChatScreen> createState() => _UserSupportChatScreenState();
}

class _UserSupportChatScreenState extends State<UserSupportChatScreen> {
  final _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _messagesSub;

  List<Map<String, dynamic>> _messages = [];
  bool _isLoading = true;
  bool _isBotTyping = false;
  bool _isSpeakerOn = false;

  // Voice Recording & Speech-to-Text state
  final AudioRecorder _audioRecorder = AudioRecorder();
  bool _isRecording = false;
  String? _recordedAudioPath;
  bool _isTranscribing = false;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;
  double _maxRecordedAmplitude =
      -160.0; // Audio energy tracking for noise floor & silence detection

  // Two-Way Live Conversational Voice Mode (Interactive Voice Chat)
  bool _isLiveVoiceMode = false;
  LiveVoiceState _liveVoiceState = LiveVoiceState.off;
  int _unclearVoiceCount = 0;

  // Current user lineage context for smart Tharavadu matching
  String? _userGender;
  String? _userTharavadu;
  bool _isMarkingAsRead = false;

  void _showSafeSnackBar(SnackBar snackBar) {
    if (!mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(snackBar);
  }

  @override
  void initState() {
    super.initState();
    _initTts();
    SupportUnreadService.instance.markAllRead();
    _fetchUserProfile();
    _fetchMessages();
    _markAsRead();
    _subscribeToMessages();
  }

  Future<void> _fetchUserProfile() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .doc(widget.userId)
          .get();
      if (doc.exists && doc.data() != null) {
        final data = doc.data()!;
        _userGender = data['gender']?.toString();
        _userTharavadu = (data['motherTharavadu'] ??
                data['mothersTarawad'] ??
                data['tharavad'] ??
                data['tharavaduName'])
            ?.toString();
      }
    } catch (_) {}
  }

  void _initTts() {
    MalayalamTtsService.instance.init();
  }

  void _speakMessage(String text) {
    if (text.trim().isEmpty) return;
    MalayalamTtsService.instance.speak(text);
  }

  @override
  void dispose() {
    _recordingTimer?.cancel();
    _audioRecorder.dispose();
    MalayalamTtsService.instance.stop();
    _msgController.dispose();
    _scrollController.dispose();
    _messagesSub?.cancel();
    super.dispose();
  }

  // ── Two-Way Live Conversational Voice Mode (Gemini Live Style) ───────────────
  Future<void> _toggleLiveVoiceMode() async {
    if (_isLiveVoiceMode) {
      await _stopLiveVoiceMode();
    } else {
      await _startLiveVoiceMode();
    }
  }

  Future<void> _startLiveVoiceMode() async {
    final hasPerm = await _audioRecorder.hasPermission();
    if (!hasPerm) {
      _showSafeSnackBar(
        const SnackBar(
          content: Text('തത്സമയ സംഭാഷണത്തിന് മൈക്രോഫോൺ അനുമതി നൽകുക.'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() {
      _isLiveVoiceMode = true;
      _isSpeakerOn = true;
      _liveVoiceState = LiveVoiceState.speaking;
    });

    HapticFeedback.mediumImpact();
    // Warm Malayalam greeting before auto-listening
    await MalayalamTtsService.instance.speakWithCompletion(
      'നമസ്കാരം, തത്സമയ സംഭാഷണത്തിലേക്ക് സ്വാഗതം. താങ്കളുടെ ചോദ്യം ഇപ്പോൾ ചോദിക്കാം.',
      onComplete: () {
        if (_isLiveVoiceMode && mounted) {
          _startLiveVoiceTurn();
        }
      },
    );
  }

  Future<void> _stopLiveVoiceMode() async {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    await MalayalamTtsService.instance.stop();
    try {
      if (await _audioRecorder.isRecording()) {
        await _audioRecorder.stop();
      }
    } catch (_) {}

    if (mounted) {
      setState(() {
        _isLiveVoiceMode = false;
        _liveVoiceState = LiveVoiceState.off;
        _isRecording = false;
        _isTranscribing = false;
        _recordedAudioPath = null;
        _recordingSeconds = 0;
      });
      _showSafeSnackBar(
        const SnackBar(
          content: Text('തത്സമയ വോയ്‌സ് മോഡ് പൂർത്തിയാക്കി.'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  Future<void> _startLiveVoiceTurn() async {
    if (!_isLiveVoiceMode || !mounted) return;

    try {
      try {
        await MalayalamTtsService.instance.stop();
      } catch (_) {}
      try {
        await VoiceoverPlayer.instance.stop();
      } catch (_) {}

      // Flush OS speaker buffer before opening microphone to prevent self-hearing TTS
      await Future.delayed(const Duration(milliseconds: 300));
      if (!_isLiveVoiceMode || !mounted) return;

      String? filePath;
      if (kIsWeb) {
        await _audioRecorder.start(
          MalayalamSpeechService.instance
              .getHighSensitivityRecordConfig(isWeb: true),
          path: '',
        );
      } else {
        final tempDir = await getTemporaryDirectory();
        filePath =
            '${tempDir.path}/live_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await _audioRecorder.start(
          MalayalamSpeechService.instance
              .getHighSensitivityRecordConfig(isWeb: false),
          path: filePath,
        );
      }

      setState(() {
        _isRecording = true;
        _liveVoiceState = LiveVoiceState.listening;
        _recordedAudioPath = filePath;
        _recordingSeconds = 0;
        _maxRecordedAmplitude = -160.0;
      });

      _recordingTimer?.cancel();
      _recordingTimer =
          Timer.periodic(const Duration(seconds: 1), (timer) async {
        if (!mounted || !_isLiveVoiceMode) {
          timer.cancel();
          return;
        }
        try {
          final amp = await _audioRecorder.getAmplitude();
          if (amp.current > _maxRecordedAmplitude) {
            _maxRecordedAmplitude = amp.current;
          }
        } catch (_) {}

        if (mounted) {
          setState(() {
            _recordingSeconds++;
          });
        }

        // Hands-free turn-taking: Configured with generous threshold (12s) to avoid premature cutoff
        if (_recordingSeconds >= MalayalamSpeechService.maxSpeechTurnSeconds) {
          timer.cancel();
          _finishLiveVoiceTurnAndSend();
        }
      });
    } catch (e) {
      debugPrint('Error starting live voice turn: $e');
      if (mounted) {
        setState(() {
          _liveVoiceState = LiveVoiceState.listening;
        });
      }
    }
  }

  Future<void> _finishLiveVoiceTurnAndSend() async {
    if (!_isLiveVoiceMode || !_isRecording) return;

    _recordingTimer?.cancel();
    _recordingTimer = null;

    setState(() {
      _isRecording = false;
      _liveVoiceState = LiveVoiceState.transcribing;
    });

    try {
      final path = await _audioRecorder.stop();
      final finalPath = path ?? _recordedAudioPath;

      Uint8List? audioBytes;
      String mimeType = 'audio/mp4';

      if (kIsWeb) {
        mimeType = 'audio/ogg';
        if (finalPath != null && finalPath.isNotEmpty) {
          final res = await http.get(Uri.parse(finalPath));
          audioBytes = res.bodyBytes;
        }
      } else {
        mimeType = 'audio/mp4';
        if (finalPath != null && finalPath.isNotEmpty) {
          final file = File(finalPath);
          if (await file.exists()) {
            audioBytes = await file.readAsBytes();
          }
        }
      }

      // High sensitivity vocal energy detection (-75.0 dBFS, >= 250 bytes)
      final bool hasSufficientAudioEnergy =
          MalayalamSpeechService.instance.hasSufficientAudioEnergy(
        maxRecordedAmplitude: _maxRecordedAmplitude,
        byteLength: audioBytes?.length ?? 0,
      );

      if (audioBytes != null &&
          audioBytes.isNotEmpty &&
          hasSufficientAudioEnergy) {
        setState(() {
          _liveVoiceState = LiveVoiceState.thinking;
        });

        final transcribed = await GeminiHelper.transcribeMalayalamAudio(
          audioBytes,
          mimeType: mimeType,
        );

        if (transcribed != null &&
            transcribed.trim().isNotEmpty &&
            transcribed.trim() != '__UNCLEAR_AUDIO__') {
          await _sendMessage(transcribed.trim());
        } else {
          await _handleUnclearVoiceInput();
        }
      } else {
        await _handleUnclearVoiceInput();
      }
    } catch (e) {
      debugPrint('Error in live voice turn: $e');
      if (_isLiveVoiceMode && mounted) {
        await _handleUnclearVoiceInput();
      }
    }
  }

  /// Polite clarifying follow-up when speech input is unclear, silent, or drowned by ambient noise
  Future<void> _handleUnclearVoiceInput() async {
    if (_unclearVoiceCount > 0) {
      if (_isLiveVoiceMode && mounted) {
        setState(() {
          _liveVoiceState = LiveVoiceState.listening;
        });
        Future.delayed(const Duration(milliseconds: 1000), () {
          if (_isLiveVoiceMode && mounted && !_isRecording) {
            _startLiveVoiceTurn();
          }
        });
      }
      return;
    }

    _unclearVoiceCount++;
    const unclearPrompt =
        "ശബ്ദം വ്യക്തമായി കേൾക്കാൻ കഴിഞ്ഞില്ല. ദയവായി ചോദ്യം ഒന്നുകൂടി ചോദിക്കാമോ? (അല്ലെങ്കിൽ താഴെ ടൈപ്പ് ചെയ്യാവുന്നതാണ്)";

    final botNowIso = DateTime.now().toUtc().toIso8601String();
    final botMsg = {
      'id': 'bot_${DateTime.now().millisecondsSinceEpoch}',
      'user_id': widget.userId,
      'message': unclearPrompt,
      'sender_type': 'bot',
      'is_bot': true,
      'is_from_admin': true,
      'read_by_user': true,
      'read_by_admin': true,
      'status': 'read',
      'created_at': botNowIso,
    };

    if (mounted) {
      setState(() {
        _messages.add(botMsg);
      });
      _scrollToBottom();
    }

    try {
      await FirebaseFirestore.instance.collection('support_messages').add({
        'user_id': widget.userId,
        'message': unclearPrompt,
        'sender_type': 'bot',
        'is_bot': true,
        'is_from_admin': true,
        'read_by_user': true,
        'read_by_admin': true,
        'status': 'read',
        'created_at': botNowIso,
      }).timeout(const Duration(seconds: 4));
    } catch (_) {}

    if (_isLiveVoiceMode && mounted) {
      setState(() {
        _liveVoiceState = LiveVoiceState.speaking;
      });
      await MalayalamTtsService.instance.speakWithCompletion(
        unclearPrompt,
        onComplete: () {
          if (_isLiveVoiceMode && mounted) {
            Future.delayed(const Duration(milliseconds: 1000), () {
              if (_isLiveVoiceMode && mounted) {
                _startLiveVoiceTurn();
              }
            });
          }
        },
      );
    } else if (_isSpeakerOn) {
      _speakMessage(unclearPrompt);
    }
  }

  String get _liveVoiceStatusTitle {
    switch (_liveVoiceState) {
      case LiveVoiceState.listening:
        return 'തത്സമയ സംഭാഷണം: കേൾക്കുന്നു...';
      case LiveVoiceState.transcribing:
        return 'ശബ്ദം മലയാളത്തിലേക്ക് മാറ്റുന്നു...';
      case LiveVoiceState.thinking:
        return 'എഐ മറുപടി കണ്ടെത്തുന്നു...';
      case LiveVoiceState.speaking:
        return 'എഐ സംസാരിക്കുന്നു (വനിതാ ശബ്ദം)...';
      case LiveVoiceState.off:
        return 'തത്സമയ സംഭാഷണം';
    }
  }

  String get _liveVoiceStatusSubtitle {
    switch (_liveVoiceState) {
      case LiveVoiceState.listening:
        return 'സംസാരിക്കുക ($_recordingSeconds സെക്കൻഡ്) • സംസാരിച്ച് കഴിയുമ്പോൾ ഓട്ടോമാറ്റിക് ആയി മറുപടി നൽകും';
      case LiveVoiceState.transcribing:
        return 'ശബ്ദം തിരിച്ചറിയുന്നു...';
      case LiveVoiceState.thinking:
        return 'കുറിച്ച്യർ പാരമ്പര്യ മാച്ചിംഗ് പരിശോധിക്കുന്നു...';
      case LiveVoiceState.speaking:
        return 'കേട്ടു കഴിയുമ്പോൾ അടുത്ത ചോദ്യം ഓട്ടോമാറ്റിക് ആയി ചോദിക്കാം';
      case LiveVoiceState.off:
        return '';
    }
  }

  Future<void> _toggleVoiceRecording() async {
    if (_isRecording) {
      await _stopAndTranscribeRecording();
    } else {
      await _startVoiceRecording();
    }
  }

  Future<void> _startVoiceRecording() async {
    if (_isTranscribing) return;
    try {
      final hasPerm = await _audioRecorder.hasPermission();
      if (!hasPerm) {
        _showSafeSnackBar(
          const SnackBar(
            content: Text('ശബ്ദം റെക്കോർഡ് ചെയ്യാൻ മൈക്രോഫോൺ അനുമതി നൽകുക.'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }

      String? filePath;
      if (kIsWeb) {
        await _audioRecorder.start(
          MalayalamSpeechService.instance
              .getHighSensitivityRecordConfig(isWeb: true),
          path: '',
        );
      } else {
        final tempDir = await getTemporaryDirectory();
        filePath =
            '${tempDir.path}/chat_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';
        await _audioRecorder.start(
          MalayalamSpeechService.instance
              .getHighSensitivityRecordConfig(isWeb: false),
          path: filePath,
        );
      }

      setState(() {
        _isRecording = true;
        _recordedAudioPath = filePath;
        _recordingSeconds = 0;
        _maxRecordedAmplitude = -160.0;
      });

      _recordingTimer?.cancel();
      _recordingTimer =
          Timer.periodic(const Duration(seconds: 1), (timer) async {
        try {
          final amp = await _audioRecorder.getAmplitude();
          if (amp.current > _maxRecordedAmplitude) {
            _maxRecordedAmplitude = amp.current;
          }
        } catch (_) {}

        if (mounted) {
          setState(() {
            _recordingSeconds++;
          });
        }
      });
    } catch (e) {
      debugPrint('Error starting audio recording: $e');
      _showSafeSnackBar(
        SnackBar(content: Text('റെക്കോർഡിംഗ് ആരംഭിക്കാൻ കഴിഞ്ഞില്ല: $e')),
      );
    }
  }

  Future<void> _stopAndTranscribeRecording() async {
    if (!_isRecording) return;
    _recordingTimer?.cancel();
    _recordingTimer = null;

    setState(() {
      _isRecording = false;
      _isTranscribing = true;
    });

    try {
      final path = await _audioRecorder.stop();
      final finalPath = path ?? _recordedAudioPath;

      Uint8List? audioBytes;
      String mimeType = 'audio/mp4';

      if (kIsWeb) {
        mimeType = 'audio/ogg';
        if (finalPath != null && finalPath.isNotEmpty) {
          final res = await http.get(Uri.parse(finalPath));
          audioBytes = res.bodyBytes;
        }
      } else {
        mimeType = 'audio/mp4';
        if (finalPath != null && finalPath.isNotEmpty) {
          final file = File(finalPath);
          if (await file.exists()) {
            audioBytes = await file.readAsBytes();
          }
        }
      }

      // High sensitivity vocal energy detection (-75.0 dBFS, >= 250 bytes)
      final bool hasSufficientAudioEnergy =
          MalayalamSpeechService.instance.hasSufficientAudioEnergy(
        maxRecordedAmplitude: _maxRecordedAmplitude,
        byteLength: audioBytes?.length ?? 0,
      );

      if (audioBytes != null &&
          audioBytes.isNotEmpty &&
          hasSufficientAudioEnergy) {
        final transcribed = await GeminiHelper.transcribeMalayalamAudio(
          audioBytes,
          mimeType: mimeType,
        );

        if (transcribed != null &&
            transcribed.trim().isNotEmpty &&
            transcribed.trim() != '__UNCLEAR_AUDIO__') {
          _msgController.text = transcribed.trim();
          await _sendMessage(transcribed.trim());
        } else {
          await _handleUnclearVoiceInput();
        }
      } else {
        await _handleUnclearVoiceInput();
      }
    } catch (e) {
      debugPrint('Error stopping/transcribing audio recording: $e');
      _showSafeSnackBar(
        SnackBar(content: Text('വോയ്‌സ് ട്രാൻസ്ക്രിപ്ഷൻ തടസ്സപ്പെട്ടു: $e')),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isTranscribing = false;
          _recordedAudioPath = null;
          _recordingSeconds = 0;
        });
      }
    }
  }

  Future<void> _cancelVoiceRecording() async {
    _recordingTimer?.cancel();
    _recordingTimer = null;
    try {
      await _audioRecorder.stop();
      if (_recordedAudioPath != null && !kIsWeb) {
        final f = File(_recordedAudioPath!);
        if (await f.exists()) await f.delete();
      }
    } catch (_) {}
    if (mounted) {
      setState(() {
        _isRecording = false;
        _isTranscribing = false;
        _recordedAudioPath = null;
        _recordingSeconds = 0;
      });
      _showSafeSnackBar(
        const SnackBar(
          content: Text('വോയ്‌സ് റെക്കോർഡിംഗ് റദ്ദാക്കി.'),
          duration: Duration(seconds: 1),
        ),
      );
    }
  }

  Set<String> _resolveTargetIds() {
    final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(
      MockData().currentUser?.email ?? FirebaseAuth.instance.currentUser?.email,
    );
    final fbUid = FirebaseAuth.instance.currentUser?.uid.trim() ?? '';
    return {
      if (widget.userId.trim().isNotEmpty) widget.userId.trim(),
      if (fbUid.isNotEmpty) fbUid,
      if (cleanEmail.isNotEmpty) cleanEmail,
    };
  }

  bool _matchesDocTarget(Map<String, dynamic> data, Set<String> targetIds) {
    final msgUid =
        (data['user_id'] ?? data['recipient_id'] ?? data['uid'] ?? '')
            .toString()
            .trim();
    if (msgUid.isNotEmpty && targetIds.contains(msgUid)) return true;
    final msgEmail = ProfileEmailLookupHelper.normalizeEmail(
      data['email'] ?? data['recipient_email'] ?? data['user_email'],
    );
    if (msgEmail.isNotEmpty && targetIds.contains(msgEmail)) return true;
    final rawTargets = data['target_ids'];
    if (rawTargets is List) {
      for (final t in rawTargets) {
        if (targetIds.contains(t.toString().trim())) return true;
      }
    }
    return false;
  }

  void _subscribeToMessages() {
    _messagesSub?.cancel();
    final targetIds = _resolveTargetIds();

    _messagesSub = FirebaseFirestore.instance
        .collection('support_messages')
        .snapshots()
        .listen((snapshot) {
      if (mounted) {
        final Map<String, Map<String, dynamic>> dedupDocs = {};

        for (final doc in snapshot.docs) {
          final data = Map<String, dynamic>.from(doc.data());
          data['id'] = doc.id;

          if (_matchesDocTarget(data, targetIds)) {
            dedupDocs[doc.id] = data;
          }
        }

        final docsList = dedupDocs.values.toList();
        docsList.sort((a, b) {
          final aTime = a['created_at']?.toString() ?? '';
          final bTime = b['created_at']?.toString() ?? '';
          return aTime.compareTo(bTime);
        });

        setState(() {
          _messages = docsList;
          _isLoading = false;
        });
        _scrollToBottom();
        _markAsRead();
      }
    }, onError: (err) {
      debugPrint('Error listening to support messages: $err');
      if (mounted) setState(() => _isLoading = false);
    });
  }

  Future<void> _fetchMessages() async {
    try {
      final targetIds = _resolveTargetIds();
      final snap =
          await FirebaseFirestore.instance.collection('support_messages').get();

      if (mounted) {
        final Map<String, Map<String, dynamic>> dedupDocs = {};

        for (final doc in snap.docs) {
          final data = Map<String, dynamic>.from(doc.data());
          data['id'] = doc.id;

          if (_matchesDocTarget(data, targetIds)) {
            dedupDocs[doc.id] = data;
          }
        }

        final docsList = dedupDocs.values.toList();
        docsList.sort((a, b) {
          final aTime = a['created_at']?.toString() ?? '';
          final bTime = b['created_at']?.toString() ?? '';
          return aTime.compareTo(bTime);
        });

        setState(() {
          _messages = docsList;
          _isLoading = false;
        });
        _scrollToBottom();
      }
    } catch (e) {
      debugPrint('Error fetching support messages: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  /// Safe update of read status across matched unread admin messages
  Future<void> _markAsRead() async {
    if (_isMarkingAsRead) return;
    _isMarkingAsRead = true;
    try {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      final unreadIds = _messages
          .where(
              (m) => m['is_from_admin'] == true && m['read_by_user'] == false)
          .map((m) => m['id']?.toString() ?? '')
          .where((id) =>
              id.isNotEmpty &&
              !id.startsWith('temp_') &&
              !id.startsWith('bot_'))
          .toSet();
      if (unreadIds.isEmpty) return;

      final batch = FirebaseFirestore.instance.batch();
      final col = FirebaseFirestore.instance.collection('support_messages');
      for (final docId in unreadIds) {
        batch.update(col.doc(docId), {
          'read_by_user': true,
          'is_seen': true,
          'status': 'read',
          'read_at': nowIso,
        });
      }
      await batch.commit();
      SupportUnreadService.instance.markAllRead();
    } catch (e) {
      debugPrint('Error marking messages as read: $e');
    } finally {
      _isMarkingAsRead = false;
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// Trigger message send (either from typing text or tapping a FAQ chip)
  Future<void> _sendMessage([String? customText]) async {
    final text = (customText ?? _msgController.text).trim();
    if (text.isEmpty) return;

    _unclearVoiceCount = 0;

    if (customText == null) {
      _msgController.clear();
    }

    final nowIso = DateTime.now().toUtc().toIso8601String();

    // 1. Optimistic User Message UI update
    final userTempMsg = {
      'id': 'temp_${DateTime.now().millisecondsSinceEpoch}',
      'user_id': widget.userId,
      'message': text,
      'sender_type': 'user',
      'is_from_admin': false,
      'status': 'sent',
      'is_seen': false,
      'read_by_admin': false,
      'created_at': nowIso,
    };

    setState(() {
      _messages.add(userTempMsg);
      _isBotTyping = true;
    });
    _scrollToBottom();

    // Save User message to Firestore DB
    try {
      await FirebaseFirestore.instance.collection('support_messages').add({
        'user_id': widget.userId,
        'message': text,
        'sender_type': 'user',
        'is_from_admin': false,
        'read_by_user': true,
        'read_by_admin': false,
        'status': 'sent',
        'is_seen': false,
        'created_at': nowIso,
      }).timeout(const Duration(seconds: 4));
    } catch (e) {
      debugPrint('Error saving user message to DB: $e');
    }

    try {
      // 2. Process Chatbot Response: Strictly enforcing Malayalam script (ml) regardless of input language
      const String targetLang = 'ml';
      String? botResponseText;
      List<Map<String, dynamic>> matchingProfiles = [];

      // Conversational Step-by-Step Tharavadu Compatibility Assistant (No Profile Cards)
      final detectedTharavadu =
          TharavaduChatMatchingService.instance.findTharavadu(text);

      if (detectedTharavadu != null ||
          text.contains("തറവാട്") ||
          text.contains("പൊരുത്തം") ||
          text.contains("ചെക്കൻ") ||
          text.contains("പെൺ") ||
          text.contains("ആൺ")) {
        botResponseText =
            RuleBasedChatbotService.instance.processConversationalCompatibility(
          text,
          currentUserName: widget.userName,
          currentUserGender: _userGender,
          currentUserTharavadu: _userTharavadu,
        );
        matchingProfiles =
            []; // Strictly no profile cards rendered in Support Assistant
      }

      // 0ms Fast-Path: If query matches known community rules, chips or intents, respond instantly
      if (botResponseText == null &&
          RuleBasedChatbotService.instance.hasDirectMatch(text)) {
        botResponseText =
            RuleBasedChatbotService.instance.processConversationalCompatibility(
          text,
          currentUserName: widget.userName,
          currentUserGender: _userGender,
          currentUserTharavadu: _userTharavadu,
        );
      }

      if (botResponseText == null) {
        final history = _messages.take(6).map((m) {
          return {
            'role': m['is_from_admin'] == true ? 'assistant' : 'user',
            'content': m['message']?.toString() ?? '',
          };
        }).toList();

        try {
          botResponseText = await GeminiHelper.getSupportChatResponse(
            text,
            language: targetLang,
            conversationHistory: history,
          ).timeout(const Duration(
              seconds:
                  4)); // Tight 4-second timeout for instant real-time response
        } catch (e) {
          debugPrint('Gemini chatbot error or timeout: $e');
          botResponseText = null;
        }

        // Ensure response is non-empty and contains natural Malayalam script
        final bool hasMalayalamScript = botResponseText != null &&
            RegExp(r'[\u0D00-\u0D7F]').hasMatch(botResponseText);

        if (botResponseText == null ||
            botResponseText.trim().isEmpty ||
            !hasMalayalamScript) {
          botResponseText = RuleBasedChatbotService.instance.getResponse(
            text,
            language: 'ml',
          );
        }
      }

      // If still empty or failed, guaranteed polite conversational fallback message in Malayalam
      if (botResponseText.trim().isEmpty) {
        botResponseText =
            "ക്ഷമിക്കണം, ചെറിയൊരു കണക്ഷൻ തടസ്സം നേരിട്ടു. താങ്കൾ ചോദിച്ച കാര്യം ഒന്നുകൂടി വ്യക്തമാക്കാമോ? (ഉദാഹരണത്തിന്: നിങ്ങളുടെ തറവാട്ടുപേര് നൽകിയാൽ അനുയോജ്യമായ മാച്ചുകൾ കണ്ടെത്താൻ സഹായിക്കാം, അല്ലെങ്കിൽ താഴെയുള്ള ലൈവ് അഡ്മിൻ ബട്ടൺ വഴിയും ബന്ധപ്പെടാം).";
      }

      final isEscalated =
          RuleBasedChatbotService.instance.isEscalationRequested(
        text,
      );
      final botNowIso = DateTime.now().toUtc().toIso8601String();

      final botMsg = {
        'id': 'bot_${DateTime.now().millisecondsSinceEpoch}',
        'user_id': widget.userId,
        'message': botResponseText,
        'sender_type': 'bot',
        'is_bot': true,
        'is_from_admin': true,
        'read_by_user': true,
        'read_by_admin': true,
        'status': 'read',
        'created_at': botNowIso,
        if (matchingProfiles.isNotEmpty) 'matching_profiles': matchingProfiles,
      };

      if (mounted) {
        setState(() {
          _messages.add(botMsg);
        });
        _scrollToBottom();
        if (_isLiveVoiceMode) {
          setState(() {
            _liveVoiceState = LiveVoiceState.speaking;
          });
          // Real-time Turn-Taking Loop: AI Speaks back in Malayalam Female TTS, then automatically listens for user's next turn!
          await MalayalamTtsService.instance.speakWithCompletion(
            botResponseText,
            onComplete: () {
              if (_isLiveVoiceMode && mounted) {
                Future.delayed(const Duration(milliseconds: 600), () {
                  if (_isLiveVoiceMode && mounted) {
                    _startLiveVoiceTurn();
                  }
                });
              }
            },
          );
        } else if (_isSpeakerOn) {
          _speakMessage(botResponseText);
        }
      }

      // Save Bot message to Firestore DB
      try {
        await FirebaseFirestore.instance.collection('support_messages').add({
          'user_id': widget.userId,
          'message': botResponseText,
          'sender_type': 'bot',
          'is_bot': true,
          'is_from_admin': true,
          'read_by_user': true,
          'read_by_admin': true,
          'status': 'read',
          'created_at': botNowIso,
          if (matchingProfiles.isNotEmpty)
            'matching_profiles': matchingProfiles,
        }).timeout(const Duration(seconds: 4));
      } catch (e) {
        debugPrint('Error saving bot message to DB: $e');
      }

      // Registration Flow Link: navigate seamlessly when user requests registration
      if (text.contains("രജിസ്ട്രേഷൻ ആരംഭിക്കുക") ||
          text.contains("രജിസ്റ്റർ ചെയ്യണം") ||
          text.contains("പുതിയ രജിസ്ട്രേഷൻ") ||
          text.contains("start registration")) {
        Future.delayed(const Duration(milliseconds: 1800), () {
          if (mounted) {
            RegistrationRouteHelper.openMatrimonyRegistration(context);
          }
        });
      }

      // 3. Admin Escalation handling
      if (isEscalated) {
        _triggerAdminEscalation(text);
        if (mounted) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _initiateLiveAdminCall();
          });
        }
      }
    } catch (fatalError) {
      debugPrint('Support chat unhandled exception: $fatalError');
      if (mounted) {
        final fallbackMsg = {
          'id': 'bot_${DateTime.now().millisecondsSinceEpoch}',
          'user_id': widget.userId,
          'message':
              "ക്ഷമിക്കണം, നെറ്റ്‌വർക്ക് പ്രശ്നം മൂലം സന്ദേശം പ്രോസസ്സ് ചെയ്യാൻ കഴിഞ്ഞില്ല. താഴെയുള്ള 'ലൈവ് അഡ്മിനെ വിളിക്കുക' ബട്ടൺ അമർത്തി അഡ്മിനുമായി നേരിട്ട് സംസാരിക്കാവുന്നതാണ്.",
          'sender_type': 'bot',
          'is_bot': true,
          'is_from_admin': true,
          'read_by_user': true,
          'read_by_admin': true,
          'status': 'read',
          'created_at': DateTime.now().toUtc().toIso8601String(),
        };
        setState(() {
          _messages.add(fallbackMsg);
        });
        _scrollToBottom();
      }
    } finally {
      // GUARANTEED: typing indicator is ALWAYS dismissed immediately
      if (mounted) {
        setState(() {
          _isBotTyping = false;
        });
      }
    }
  }

  /// Notify Super Admin via FCM and mark thread as escalated
  Future<void> _triggerAdminEscalation(String userQuery) async {
    try {
      final adminProfiles = await FirebaseFirestore.instance
          .collection('kurichiyar_profiles')
          .where('role', isEqualTo: 'super_admin')
          .limit(1)
          .get();

      if (adminProfiles.docs.isNotEmpty) {
        final adminId = adminProfiles.docs.first.id;
        await NotificationManager.instance.sendPushNotification(
          adminId,
          '⚠️ Support Thread Escalated',
          '${widget.userName} requested live support: "$userQuery"',
          data: {
            'type': 'support_escalation',
            'user_id': widget.userId,
            'is_escalated_to_admin': 'true',
          },
          actorUid: widget.userId,
          recipientUid: adminId,
        );
      }
    } catch (err) {
      debugPrint('Support admin escalation notification error: $err');
    }
  }

  Future<void> _initiateLiveAdminCall() async {
    try {
      await MalayalamTtsService.instance.speak(
        "കുറിച്ച്യർ മാട്രിമോണി ലൈവ് അഡ്മിനുമായി ബന്ധപ്പെടുത്തുന്നു. ദയവായി കാത്തിരിക്കുക.",
      );
    } catch (_) {}

    if (!mounted) return;
    await showLiveAdminCallOptions(
      context,
      userId: widget.userId,
      userName: widget.userName,
    );
  }

  String _formatDateDivider(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final msgDate = DateTime(date.year, date.month, date.day);

    if (msgDate == today) return 'Today';
    if (msgDate == yesterday) return 'Yesterday';
    return '${date.day} ${_monthName(date.month)} ${date.year}';
  }

  String _monthName(int month) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month - 1];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
        elevation: 2,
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
        titleSpacing: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'കുറിച്ച്യർ എഐ സപ്പോർട്ട്',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: Colors.greenAccent,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 4),
                const Flexible(
                  child: Text(
                    'എഐ & ലൈവ് സപ്പോർട്ട്',
                    style: TextStyle(fontSize: 10, color: Colors.white70),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          // Two-Way Live Conversational Voice Mode (Interactive Voice Chat)
          IconButton(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            constraints: const BoxConstraints(),
            tooltip: _isLiveVoiceMode
                ? 'ലൈവ് വോയ്‌സ് മോഡ് നിർത്തുക (Exit Live Voice)'
                : 'തത്സമയ സംഭാഷണം (Two-Way Live Voice Mode)',
            icon: Icon(
              _isLiveVoiceMode
                  ? Icons.record_voice_over
                  : Icons.record_voice_over_outlined,
              color: _isLiveVoiceMode ? Colors.amberAccent : Colors.white,
              size: 20,
            ),
            onPressed: _toggleLiveVoiceMode,
          ),
          IconButton(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            constraints: const BoxConstraints(),
            tooltip: _isSpeakerOn
                ? 'ശബ്ദം ഓഫ് ചെയ്യുക (Mute Voice)'
                : 'ശബ്ദം ഓൺ ചെയ്യുക (വനിതാ ശബ്ദം - Female Voice)',
            icon: Icon(
              _isSpeakerOn ? Icons.volume_up : Icons.volume_off,
              color: _isSpeakerOn ? Colors.greenAccent : Colors.white70,
              size: 21,
            ),
            onPressed: () {
              setState(() {
                _isSpeakerOn = !_isSpeakerOn;
                if (!_isSpeakerOn) {
                  MalayalamTtsService.instance.stop();
                }
              });
            },
          ),
          IconButton(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            constraints: const BoxConstraints(),
            tooltip: 'സഹായത്തിനായി വിളിക്കുക (Live Call)',
            icon: Container(
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                color: Colors.green.shade700,
                shape: BoxShape.circle,
              ),
              child: const Icon(Icons.phone_in_talk,
                  color: Colors.white, size: 15),
            ),
            onPressed: _initiateLiveAdminCall,
          ),
          IconButton(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            constraints: const BoxConstraints(),
            tooltip: 'സപ്പോർട്ട് ലോബി',
            icon: const Icon(Icons.meeting_room_outlined,
                color: Colors.white, size: 20),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SupportLobbyScreen(
                    userId: widget.userId,
                    userName: widget.userName,
                  ),
                ),
              );
            },
          ),
          IconButton(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            constraints: const BoxConstraints(),
            tooltip: 'Refresh Chat',
            icon: const Icon(Icons.refresh, color: Colors.white, size: 20),
            onPressed: _fetchMessages,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                const OneTimeMalayalamHelperCard(
                  featureKey: FirstUseHelperService.supportChatIntro,
                  title: 'സപ്പോർട്ട് അസിസ്റ്റന്റ് വഴികാട്ടി (First-Time Guide)',
                  description:
                      'കുറിച്ച്യർ മാട്രിമോണി എഐ സപ്പോർട്ടിലേക്ക് സ്വാഗതം! പ്രധാന ഫീച്ചറുകൾ:',
                  bulletPoints: [
                    '🏹 57 തറവാട് മാച്ചിംഗ്: നിങ്ങളുടെ തറവാട് തിരഞ്ഞെടുക്കുകയോ പേര് നൽകുകയോ ചെയ്താൽ അനുയോജ്യമായ പ്രൊഫൈലുകൾ കാണാം.',
                    '🎙️ തത്സമയ വോയ്‌സ് സംഭാഷണം: മൈക്ക് അമർത്തി സംസാരിച്ചാൽ വനിതാ ശബ്ദത്തിൽ ഉത്തരം ലഭിക്കും.',
                    '📞 ലൈവ് അഡ്മിൻ കോൾ: സംശയങ്ങൾക്ക് അഡ്മിനുമായി നേരിട്ട് ഫോണിൽ സംസാരിക്കാം.',
                  ],
                  icon: Icons.support_agent,
                  accentColor: Color(0xFF000080),
                ),
                Expanded(
                  child: _messages.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.smart_toy_outlined,
                                size: 64,
                                color: Colors.teal.shade300,
                              ),
                              const SizedBox(height: 12),
                              const Text(
                                'എങ്ങനെയാണ് ഞങ്ങൾ സഹായിക്കേണ്ടത്?',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF334155),
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                'താഴെയുള്ള വിഷയങ്ങളിൽ ക്ലിക്ക് ചെയ്യുകയോ ചോദ്യങ്ങൾ ചോദിക്കുകയോ ചെയ്യാം.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 16,
                          ),
                          itemCount: _messages.length + (_isBotTyping ? 1 : 0),
                          itemBuilder: (context, index) {
                            // Render bot typing indicator
                            if (index == _messages.length && _isBotTyping) {
                              return Padding(
                                padding: const EdgeInsets.only(
                                  bottom: 12,
                                  left: 4,
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 14,
                                      backgroundColor: const Color(0xFF005F73),
                                      child: const Icon(
                                        Icons.smart_toy,
                                        size: 14,
                                        color: Colors.cyanAccent,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                        vertical: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.teal.shade50,
                                        borderRadius: BorderRadius.circular(16),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          SizedBox(
                                            width: 12,
                                            height: 12,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: Colors.teal.shade700,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          const Text(
                                            'സപ്പോർട്ട് അസിസ്റ്റന്റ് ടൈപ്പ് ചെയ്യുന്നു...',
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Color(0xFF005F73),
                                              fontStyle: FontStyle.italic,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }

                            final msg = _messages[index];
                            final String senderType = (msg['sender_type'] ?? '')
                                .toString()
                                .toLowerCase();
                            final rawAdmin = msg['is_from_admin'];
                            final senderId = msg['sender_id']?.toString();
                            final isFromAdmin = rawAdmin == true ||
                                rawAdmin == 1 ||
                                rawAdmin.toString().toLowerCase() == 'true' ||
                                msg['is_admin_reply'] == true ||
                                senderType == 'admin' ||
                                senderType == 'bot' ||
                                msg['is_bot'] == true ||
                                (senderId != null &&
                                    senderId.isNotEmpty &&
                                    senderId != widget.userId);
                            final isMe = !isFromAdmin;

                            // Date divider check
                            bool showDivider = false;
                            String? dividerText;
                            if (msg['created_at'] != null) {
                              final dt = DateTime.tryParse(
                                msg['created_at'].toString(),
                              )?.toLocal();
                              if (dt != null) {
                                if (index == 0) {
                                  showDivider = true;
                                  dividerText = _formatDateDivider(dt);
                                } else {
                                  final prevMsg = _messages[index - 1];
                                  if (prevMsg['created_at'] != null) {
                                    final prevDt = DateTime.tryParse(
                                      prevMsg['created_at'].toString(),
                                    )?.toLocal();
                                    if (prevDt != null &&
                                        (dt.day != prevDt.day ||
                                            dt.month != prevDt.month ||
                                            dt.year != prevDt.year)) {
                                      showDivider = true;
                                      dividerText = _formatDateDivider(dt);
                                    }
                                  }
                                }
                              }
                            }

                            return ChatMessageBubble(
                              message: msg,
                              isMe: isMe,
                              senderTitle: isMe
                                  ? 'നിങ്ങൾ (You)'
                                  : (senderType == 'bot' ||
                                          msg['is_bot'] == true
                                      ? '🤖 എഐ സപ്പോർട്ട് അസിസ്റ്റന്റ്'
                                      : 'സപ്പോർട്ട് ടീം'),
                              showDateDivider: showDivider,
                              dateDividerText: dividerText,
                              onSpeakTap: !isMe
                                  ? () => _speakMessage(
                                        msg['message']?.toString() ?? '',
                                      )
                                  : null,
                              onLiveAdminCallTap: _initiateLiveAdminCall,
                              onSuggestedReplyTap: (reply) =>
                                  _sendMessage(reply),
                              onOpenLineageCheckerTap: () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const MoietyCheckerScreen(),
                                  ),
                                );
                              },
                              onOpenProfileDetailTap: (profileId) {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ProfileDetailPage(
                                      profileId: profileId,
                                    ),
                                  ),
                                );
                              },
                              onSelectTharavadu: (tharavaduName) {
                                _sendMessage(tharavaduName);
                              },
                            );
                          },
                        ),
                ),

                // 1. Horizontal Scrollable FAQ Action Chips (Strictly Malayalam)
                Container(
                  height: 48,
                  color: Colors.grey.shade50,
                  child: Builder(builder: (context) {
                    final chips = RuleBasedChatbotService.getQuickActionChips(
                      language: 'ml',
                    );
                    return ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      itemCount: chips.length,
                      itemBuilder: (context, idx) {
                        final chipText = chips[idx];
                        final isEscalateChip =
                            chipText.contains("Live Admin") ||
                                chipText.contains("അഡ്മിൻ") ||
                                chipText.contains("Call Admin");
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ActionChip(
                            avatar: Icon(
                              isEscalateChip
                                  ? Icons.headset_mic
                                  : Icons.help_outline,
                              size: 14,
                              color: isEscalateChip
                                  ? Colors.white
                                  : const Color(0xFF000080),
                            ),
                            label: Text(
                              chipText,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: isEscalateChip
                                    ? Colors.white
                                    : const Color(0xFF000080),
                              ),
                            ),
                            backgroundColor: isEscalateChip
                                ? Colors.orange.shade800
                                : Colors.blue.shade50,
                            side: BorderSide(
                              color: isEscalateChip
                                  ? Colors.orange.shade800
                                  : Colors.blue.shade200,
                            ),
                            onPressed: () {
                              if (isEscalateChip) {
                                _sendMessage(chipText);
                                _initiateLiveAdminCall();
                              } else {
                                _sendMessage(chipText);
                              }
                            },
                          ),
                        );
                      },
                    );
                  }),
                ),

                // Active Recording Banner (Fixed overflow with Expanded & TextOverflow.ellipsis)
                if (_isRecording)
                  Container(
                    width: double.infinity,
                    color: Colors.red.shade50,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.fiber_manual_record,
                          color: Colors.red,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'ശബ്ദം റെക്കോർഡ് ചെയ്യുന്നു... ($_recordingSeconds സെക്കൻഡ്)',
                            style: TextStyle(
                              color: Colors.red.shade800,
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: _cancelVoiceRecording,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'റദ്ദാക്കുക (Cancel)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Transcribing Progress Banner (Fixed overflow with Expanded)
                if (_isTranscribing)
                  Container(
                    width: double.infinity,
                    color: Colors.teal.shade50,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: const Row(
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF005F73),
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'ശബ്ദം മലയാളത്തിലേക്ക് മാറ്റുന്നു (Transcribing voice)...',
                            style: TextStyle(
                              color: Color(0xFF005F73),
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Two-Way Live Conversational Voice Mode Overlay / Floating Bar
                if (_isLiveVoiceMode)
                  Container(
                    margin:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF000080), Color(0xFF1E3A8A)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color:
                              const Color(0xFF000080).withValues(alpha: 0.35),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: SafeArea(
                      top: false,
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _liveVoiceState == LiveVoiceState.listening
                                  ? Colors.redAccent.withValues(alpha: 0.25)
                                  : (_liveVoiceState == LiveVoiceState.speaking
                                      ? Colors.tealAccent
                                          .withValues(alpha: 0.25)
                                      : Colors.amberAccent
                                          .withValues(alpha: 0.25)),
                            ),
                            child: Center(
                              child: Icon(
                                _liveVoiceState == LiveVoiceState.listening
                                    ? Icons.mic_rounded
                                    : (_liveVoiceState ==
                                            LiveVoiceState.speaking
                                        ? Icons.volume_up_rounded
                                        : Icons.hourglass_top_rounded),
                                color:
                                    _liveVoiceState == LiveVoiceState.listening
                                        ? Colors.redAccent
                                        : (_liveVoiceState ==
                                                LiveVoiceState.speaking
                                            ? Colors.tealAccent
                                            : Colors.amberAccent),
                                size: 20,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _liveVoiceStatusTitle,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _liveVoiceStatusSubtitle,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10.5,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (_liveVoiceState == LiveVoiceState.listening) ...[
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green.shade600,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 6),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: const Icon(Icons.send_rounded, size: 13),
                              label: const Text('അയക്കുക',
                                  style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold)),
                              onPressed: _finishLiveVoiceTurnAndSend,
                            ),
                            const SizedBox(width: 4),
                          ] else if (_liveVoiceState ==
                              LiveVoiceState.speaking) ...[
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange.shade700,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 6),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: const Icon(Icons.mic_rounded, size: 13),
                              label: const Text('ചോദിക്കുക',
                                  style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold)),
                              onPressed: () {
                                MalayalamTtsService.instance.stop();
                                _startLiveVoiceTurn();
                              },
                            ),
                            const SizedBox(width: 4),
                          ],
                          IconButton(
                            tooltip: 'ലൈവ് മോഡ് നിർത്തുക (Exit Live Mode)',
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                                minWidth: 32, minHeight: 32),
                            icon: const Icon(Icons.close_rounded,
                                color: Colors.white70, size: 20),
                            onPressed: _stopLiveVoiceMode,
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  // Standard Input Bar with Live Voice quick launch & overflow prevention
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 6,
                          offset: const Offset(0, -2),
                        ),
                      ],
                    ),
                    child: SafeArea(
                      top: false,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // Live Two-Way Voice Mode button
                          Material(
                            color: Colors.amber.shade50,
                            shape: const CircleBorder(),
                            child: IconButton(
                              tooltip: 'തത്സമയ സംഭാഷണം (Live Voice Mode)',
                              padding: const EdgeInsets.all(8),
                              constraints: const BoxConstraints(
                                  minWidth: 40, minHeight: 40),
                              icon: const Icon(
                                Icons.record_voice_over_rounded,
                                color: Color(0xFF8C6D32),
                                size: 22,
                              ),
                              onPressed: _startLiveVoiceMode,
                            ),
                          ),
                          const SizedBox(width: 4),
                          // Single Turn Voice Recording Button
                          Material(
                            color: _isRecording
                                ? Colors.red.shade100
                                : Colors.transparent,
                            shape: const CircleBorder(),
                            child: IconButton(
                              tooltip: _isRecording
                                  ? 'റെക്കോർഡിംഗ് നിർത്തുക (Stop & Transcribe)'
                                  : 'വോയ്‌സ് റെക്കോർഡിംഗ് (Voice Record)',
                              padding: const EdgeInsets.all(8),
                              constraints: const BoxConstraints(
                                  minWidth: 40, minHeight: 40),
                              icon: Icon(
                                _isRecording
                                    ? Icons.stop_circle_rounded
                                    : Icons.mic_rounded,
                                color: _isRecording
                                    ? Colors.red.shade800
                                    : const Color(0xFF000080),
                                size: 24,
                              ),
                              onPressed: _toggleVoiceRecording,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: TextField(
                              controller: _msgController,
                              decoration: InputDecoration(
                                hintText: _isRecording
                                    ? 'സംസാരിക്കുക...'
                                    : 'ചോദ്യങ്ങൾ ചോദിക്കുക / സംസാരിക്കുക...',
                                hintStyle: TextStyle(
                                  color: Colors.grey.shade500,
                                  fontSize: 12.5,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(24),
                                  borderSide: BorderSide.none,
                                ),
                                filled: true,
                                fillColor: Colors.grey.shade100,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                isDense: true,
                              ),
                              textCapitalization: TextCapitalization.sentences,
                              minLines: 1,
                              maxLines: 4,
                            ),
                          ),
                          const SizedBox(width: 6),
                          // Send Button (Accessible, clearly visible and tap-friendly on all screens)
                          Material(
                            color: const Color(0xFF000080),
                            shape: const CircleBorder(),
                            elevation: 1.5,
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: () => _sendMessage(),
                              child: const Padding(
                                padding: EdgeInsets.all(10),
                                child: Icon(
                                  Icons.send_rounded,
                                  color: Colors.white,
                                  size: 19,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
