import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/services/tharavadu_presence_service.dart';
import '../tharavadu_media_service.dart';

class TharavadChatInputBar extends StatefulWidget {
  final Clan clan;
  final UserProfile? currentUser;

  const TharavadChatInputBar({super.key, required this.clan, this.currentUser});

  @override
  State<TharavadChatInputBar> createState() => _TharavadChatInputBarState();
}

class _TharavadChatInputBarState extends State<TharavadChatInputBar> {
  final TextEditingController _messageController = TextEditingController();
  final ValueNotifier<bool> _hasTextNotifier = ValueNotifier<bool>(false);

  final AudioRecorder _audioRecorder = AudioRecorder();
  bool _isRecording = false;
  String? _recordedAudioPath;
  Timer? _typingDebounce;
  bool _isCurrentlyTyping = false;

  @override
  void initState() {
    super.initState();
    _messageController.addListener(_handleTypingState);
  }

  void _handleTypingState() {
    final hasText = _messageController.text.trim().isNotEmpty;
    _hasTextNotifier.value = hasText;

    final myId = _getCurrentUserId();
    final user = widget.currentUser ?? MockData().currentUser;
    final myName = user?.name.isNotEmpty == true ? user!.name : 'അംഗം';

    if (hasText) {
      if (!_isCurrentlyTyping) {
        _isCurrentlyTyping = true;
        TharavaduPresenceService.instance.setTyping(
          clanId: widget.clan.id,
          userId: myId,
          userName: myName,
          isTyping: true,
        );
      }
      _typingDebounce?.cancel();
      _typingDebounce = Timer(const Duration(seconds: 3), () {
        if (_isCurrentlyTyping) {
          _isCurrentlyTyping = false;
          TharavaduPresenceService.instance.setTyping(
            clanId: widget.clan.id,
            userId: myId,
            userName: myName,
            isTyping: false,
          );
        }
      });
    } else if (_isCurrentlyTyping) {
      _isCurrentlyTyping = false;
      _typingDebounce?.cancel();
      TharavaduPresenceService.instance.setTyping(
        clanId: widget.clan.id,
        userId: myId,
        userName: myName,
        isTyping: false,
      );
    }
  }

  @override
  void dispose() {
    _typingDebounce?.cancel();
    if (_isCurrentlyTyping) {
      final user = widget.currentUser ?? MockData().currentUser;
      final myName = user?.name.isNotEmpty == true ? user!.name : 'അംഗം';
      TharavaduPresenceService.instance.setTyping(
        clanId: widget.clan.id,
        userId: _getCurrentUserId(),
        userName: myName,
        isTyping: false,
      );
    }
    _messageController.removeListener(_handleTypingState);
    _messageController.dispose();
    _hasTextNotifier.dispose();
    _audioRecorder.dispose();
    super.dispose();
  }

  String _getCurrentUserId() {
    return FirebaseAuth.instance.currentUser?.uid ??
        widget.currentUser?.id ??
        MockData().currentUser?.id ??
        'user_1';
  }

  String _normalizeTharavad(String? str) {
    if (str == null) return '';
    return str
        .toLowerCase()
        .replaceAll(RegExp(r'[()[\]{}\-_,.:;/\\|]'), ' ')
        .replaceAll('panthi', '')
        .replaceAll('bandhu', '')
        .replaceAll('പന്തി', '')
        .replaceAll('ബന്ധു', '')
        .replaceAll('തറവാട്', '')
        .replaceAll('tharavadu', '')
        .replaceAll('tharavad', '')
        .replaceAll('ഗ്രൂപ്പ്', '')
        .replaceAll('group', '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  bool _isUserOwnClan() {
    if (widget.clan.id == 9999) return true;
    final user = widget.currentUser ?? MockData().currentUser;
    if (user == null || user.id == 'guest' || user.id.isEmpty) return false;
    if (user.isAdmin) return true;

    final targetClanId = widget.clan.id;
    if (targetClanId != 0) {
      if (user.tharavaduId == targetClanId ||
          user.motherClanId == targetClanId ||
          (user.motherIllamId != null && user.motherIllamId == targetClanId)) {
        return true;
      }
    }

    final String userTharavadStr = (user.motherTharavadu ??
            user.motherTharavadName ??
            user.mothersTarawad ??
            user.tharavaduName ??
            '')
        .trim();

    final normUser = _normalizeTharavad(userTharavadStr);
    final normClanName = _normalizeTharavad(widget.clan.name);
    final normClanMl = _normalizeTharavad(widget.clan.nameMl);
    final normClanEn = _normalizeTharavad(widget.clan.nameEn);

    if (normUser.isNotEmpty) {
      if (normClanName.isNotEmpty &&
          (normUser == normClanName ||
              normUser.contains(normClanName) ||
              normClanName.contains(normUser))) {
        return true;
      }
      if (normClanMl.isNotEmpty &&
          (normUser == normClanMl ||
              normUser.contains(normClanMl) ||
              normClanMl.contains(normUser))) {
        return true;
      }
      if (normClanEn.isNotEmpty &&
          (normUser == normClanEn ||
              normUser.contains(normClanEn) ||
              normClanEn.contains(normUser))) {
        return true;
      }
    }

    return false;
  }

  Future<void> sendClanMessage({
    required String tharavadName,
    required String messageType,
    required String content,
    String? mediaUrl,
    int duration = 0,
  }) async {
    final user = widget.currentUser ?? MockData().currentUser;
    if (user == null) return;
    if (!_isUserOwnClan()) return;

    final currentUserName = user.name.isNotEmpty ? user.name : 'അംഗം';
    final now = DateTime.now();
    final expiresAt = now.add(const Duration(days: 7));

    await FirebaseFirestore.instance.collection('tharavad_chat_messages').add({
      'sender_id': user.id,
      'sender_name': currentUserName,
      'tharavad_name': tharavadName,
      'clan_id': widget.clan.id,
      'message_type': messageType,
      'content': content,
      'media_url': mediaUrl ?? (messageType != 'TEXT' ? content : null),
      'media_duration': duration,
      'is_video': messageType == 'VIDEO',
      'audience_scope': 'THARAVAD_ONLY', // Strict member restriction
      'visibility': 'members_only',
      'status': 'SENT',
      'likes_count': 0,
      'likes': <String>[],
      'created_at': FieldValue.serverTimestamp(),
      'expires_at': expiresAt.toIso8601String(), // 7-day TTL auto-deletion
      'expires_at_timestamp': Timestamp.fromDate(expiresAt), // native Firestore TTL
    });
  }

  void _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    if (!_isUserOwnClan()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('നിങ്ങളുടെ സ്വന്തം തറവാട്ടിൽ മാത്രമേ സന്ദേശങ്ങൾ അയക്കാൻ അനുവാദമുള്ളൂ.'),
            backgroundColor: Colors.red,
          ),
        );
      }
      return;
    }

    _typingDebounce?.cancel();
    if (_isCurrentlyTyping) {
      _isCurrentlyTyping = false;
      final user = widget.currentUser ?? MockData().currentUser;
      final myName = user?.name.isNotEmpty == true ? user!.name : 'അംഗം';
      TharavaduPresenceService.instance.setTyping(
        clanId: widget.clan.id,
        userId: _getCurrentUserId(),
        userName: myName,
        isTyping: false,
      );
    }

    _messageController.clear();

    try {
      await sendClanMessage(
        tharavadName: widget.clan.name,
        messageType: 'TEXT',
        content: text,
      );
    } catch (e) {
      debugPrint('Error sending message: $e');
    }
  }

  Future<void> _startVoiceRecording() async {
    if (_isRecording) {
      try {
        final path = await _audioRecorder.stop();
        final finalPath = path ?? _recordedAudioPath;
        setState(() {
          _isRecording = false;
        });
        if (finalPath != null && File(finalPath).existsSync()) {
          _uploadAndSendVoiceNote(finalPath);
        }
      } catch (e) {
        debugPrint('Error stopping voice recording: $e');
        setState(() => _isRecording = false);
      }
      return;
    }

    try {
      final hasPerm = await _audioRecorder.hasPermission();
      if (!hasPerm) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('മൈക്രോഫോൺ അനുമതി ആവശ്യമാണ്.')),
          );
        }
        return;
      }

      final tempDir = await getTemporaryDirectory();
      final filePath =
          '${tempDir.path}/voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

      await _audioRecorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          bitRate: 128000,
          sampleRate: 44100,
        ),
        path: filePath,
      );

      setState(() {
        _isRecording = true;
        _recordedAudioPath = filePath;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'വോയ്‌സ് റെക്കോർഡിംഗ് ആരംഭിച്ചു. നിർത്താൻ വീണ്ടും അമർത്തുക.',
            ),
            duration: Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error starting voice recording: $e');
    }
  }

  Future<void> _uploadAndSendVoiceNote(String localPath) async {
    try {
      final userId = _getCurrentUserId();
      final fileName =
          'voice_${DateTime.now().millisecondsSinceEpoch}_$userId.m4a';
      final file = File(localPath);
      final bytes = await file.readAsBytes();

      String audioUrl = localPath;
      try {
        final ref = FirebaseStorage.instance
            .ref()
            .child('clan_chat_media/$fileName');
        final uploadTask = await ref.putData(
          bytes,
          SettableMetadata(contentType: 'audio/m4a'),
        );
        audioUrl = await uploadTask.ref.getDownloadURL();
      } catch (e) {
        debugPrint('Voice note storage upload error: $e');
      }

      await sendClanMessage(
        tharavadName: widget.clan.name,
        messageType: 'AUDIO',
        content: audioUrl,
        mediaUrl: audioUrl,
      );
    } catch (e) {
      debugPrint('Voice upload error: $e');
    }
  }

  Future<void> _pickAndSendImage() async {
    final file = await TharavaduMediaService.instance.pickImage();
    if (file != null) {
      final userId = _getCurrentUserId();

      String? imageUrl;
      try {
        imageUrl = await TharavaduMediaService.instance.uploadMediaFile(
          file: file,
          userId: userId,
          bucket: 'clan_chat_media',
        );
      } catch (e) {
        debugPrint('Media upload error: $e');
        imageUrl = file.path;
      }

      if (imageUrl != null) {
        await sendClanMessage(
          tharavadName: widget.clan.name,
          messageType: 'IMAGE',
          content: imageUrl,
          mediaUrl: imageUrl,
        );
      }
    }
  }

  Future<void> _pickAndSendVideo() async {
    final picked = await TharavaduMediaService.instance.pickVideo(
      context: context,
    );
    if (picked != null) {
      final userId = _getCurrentUserId();

      String? videoUrl;
      try {
        videoUrl = await TharavaduMediaService.instance.uploadMediaFile(
          file: picked.file,
          userId: userId,
          bucket: 'clan_chat_media',
        );
      } catch (e) {
        debugPrint('Video upload error: $e');
        videoUrl = picked.file.path;
      }

      if (videoUrl != null) {
        await sendClanMessage(
          tharavadName: widget.clan.name,
          messageType: 'VIDEO',
          content: videoUrl,
          mediaUrl: videoUrl,
        );
      }
    }
  }

  void _showAttachmentOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) => SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _attachmentOptionItem(
                icon: Icons.photo,
                color: Colors.blueAccent,
                label: 'Image Gallery',
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndSendImage();
                },
              ),
              _attachmentOptionItem(
                icon: Icons.videocam,
                color: Colors.redAccent,
                label: 'Video Clip',
                onTap: () {
                  Navigator.pop(ctx);
                  _pickAndSendVideo();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _attachmentOptionItem({
    required IconData icon,
    required Color color,
    required String label,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: color.withValues(alpha: 0.1),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScopeSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFF000080).withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFF000080).withValues(alpha: 0.15),
              ),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock, size: 11, color: Color(0xFF000080)),
                SizedBox(width: 4),
                Text(
                  'ഈ തറവാട്ടിലെ അംഗങ്ങൾക്ക് മാത്രം · 7 ദിവസം active (TTL)',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF000080),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }


  void _pickAndSendMedia(BuildContext ctx) {
    _showAttachmentOptions();
  }

  void _recordAndSendVoiceNote() {
    _startVoiceRecording();
  }

  void _sendTextMessage() {
    _sendMessage();
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildScopeSelector(),
          const Divider(height: 1, color: Colors.black12),
          Container(
            padding: const EdgeInsets.all(8),
            color: Colors.white,
            child: Row(
              children: [
                // Attachment / Gallery / Camera (Photos & Videos)
                IconButton(
                  icon: const Icon(
                    Icons.attach_file_rounded,
                    color: Colors.blue,
                  ),
                  onPressed: () => _pickAndSendMedia(context),
                ),
                // Text Field
                Expanded(
                  child: TextField(
                    controller: _messageController,
                    decoration: const InputDecoration(
                      hintText: 'മെസ്സേജ് അല്ലെങ്കിൽ മീഡിയ അയക്കുക...',
                      border: InputBorder.none,
                    ),
                  ),
                ),
                // Audio / Voice Record Button
                IconButton(
                  icon: Icon(
                    Icons.mic_rounded,
                    color: _isRecording ? Colors.redAccent : Colors.teal,
                  ),
                  onPressed: () => _recordAndSendVoiceNote(),
                ),
                // Send Button
                IconButton(
                  icon: const Icon(Icons.send_rounded, color: Colors.indigo),
                  onPressed: () => _sendTextMessage(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
