import 'dart:io';
import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import 'package:record/record.dart';
import 'package:audioplayers/audioplayers.dart' as ap;
import 'package:path_provider/path_provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/models/models.dart';
import '../../../../core/models/status_category.dart';
import '../../../../core/services/status_service.dart';
import '../../../../core/services/supabase_story_service.dart';
import '../../../../core/services/app_image_picker.dart';
import '../../../../core/services/public_contact_sanitizer.dart';
import '../../../../core/utils/mock_data.dart';
import '../../../clan_feed/tharavadu_list.dart';

enum StatusComposerMode { photo, video, voice, text }

/// Interactive modal sheet to post 24-hour Tharavadu statuses & stories
/// Supports Photos, Videos, Voice notes, and Text with Polls, Location & Countdowns,
/// with the option to broadcast to a specific Tharavadu or "എല്ലാ തറവാടുകൾക്കും പൊതുവായി (Public)".
class CreateTharavaduStatusSheet extends StatefulWidget {
  final Clan? preselectedClan;

  const CreateTharavaduStatusSheet({
    super.key,
    this.preselectedClan,
  });

  static Future<bool?> show(BuildContext context, {Clan? preselectedClan}) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => CreateTharavaduStatusSheet(preselectedClan: preselectedClan),
    );
  }

  @override
  State<CreateTharavaduStatusSheet> createState() => _CreateTharavaduStatusSheetState();
}

class _CreateTharavaduStatusSheetState extends State<CreateTharavaduStatusSheet> {
  final TextEditingController _contentController = TextEditingController();
  StatusComposerMode _currentMode = StatusComposerMode.photo;

  // Media state
  File? _imageFile;
  Uint8List? _imageBytes;
  File? _videoFile;
  VideoPlayerController? _videoPlayerController;
  bool _isVideoPlaying = false;

  // Audio recording state
  AudioRecorder? _audioRecorder;
  bool _isRecordingAudio = false;
  int _recordSeconds = 0;
  Timer? _recordTimer;
  String? _recordedAudioPath;
  ap.AudioPlayer? _audioPlayer;
  bool _isPlayingAudio = false;

  // Audience & Broadcast state
  bool _isPublicBroadcast = true;
  late Clan _selectedClan;

  // Categorization & Customization
  StatusCategory _selectedCategory = StatusCategory.general;
  int _selectedGradientIndex = 0;
  bool _isUploading = false;
  String _uploadProgressText = '';

  // Interactive Widgets State
  bool _showPollWidget = false;
  final TextEditingController _pollQuestionController = TextEditingController();
  final TextEditingController _pollOption1Controller = TextEditingController();
  final TextEditingController _pollOption2Controller = TextEditingController();

  bool _showLocationWidget = false;
  final TextEditingController _locationController = TextEditingController();

  bool _showCountdownWidget = false;
  final TextEditingController _countdownTitleController = TextEditingController();
  DateTime? _countdownTargetDateTime;

  static const List<List<Color>> _gradientPresets = [
    [Color(0xFF000080), Color(0xFF1E3A8A)], // Traditional Royal Blue
    [Color(0xFF0F766E), Color(0xFF115E59)], // Festive Emerald
    [Color(0xFF881337), Color(0xFF4C0519)], // Royal Maroon
    [Color(0xFFB45309), Color(0xFF78350F)], // Warm Amber
    [Color(0xFF581C87), Color(0xFF3B0764)], // Mystic Purple
  ];

  static final Clan publicAllClan = Clan(
    id: 0,
    tharavaduNumber: 0,
    name: 'All Tharavadus (Public)',
    nameMl: 'എല്ലാ തറവാടുകൾക്കും പൊതുവായി (Public)',
    type: 'PUBLIC',
    clanGroup: 'പൊതുവായത്',
    groupName: 'പൊതുവായത്',
  );

  @override
  void initState() {
    super.initState();
    _isPublicBroadcast = true;
    _audioRecorder = AudioRecorder();
    _audioPlayer = ap.AudioPlayer();

    _audioPlayer?.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _isPlayingAudio = (state == ap.PlayerState.playing);
        });
      }
    });

    final me = MockData().currentUser;
    Clan? defaultClan = widget.preselectedClan;

    if (defaultClan == null && me != null) {
      final motherClanName = (me.motherTharavadu ?? me.motherTharavadName ?? '').trim().toLowerCase();
      if (motherClanName.isNotEmpty) {
        try {
          defaultClan = allClans.firstWhere(
            (c) =>
                c.name.toLowerCase() == motherClanName ||
                c.nameMl.toLowerCase() == motherClanName ||
                motherClanName.contains(c.name.toLowerCase()),
          );
        } catch (_) {}
      }
      if (defaultClan == null && me.motherClanId > 0) {
        defaultClan = getClanById(me.motherClanId);
      }
    }

    _selectedClan = defaultClan ?? allClans.first;
  }

  @override
  void dispose() {
    _contentController.dispose();
    _pollQuestionController.dispose();
    _pollOption1Controller.dispose();
    _pollOption2Controller.dispose();
    _locationController.dispose();
    _countdownTitleController.dispose();

    _videoPlayerController?.dispose();
    _audioRecorder?.dispose();
    _audioPlayer?.dispose();
    _recordTimer?.cancel();
    super.dispose();
  }

  // ─── MEDIA PICKERS ────────────────────────────────────────────────────────

  Future<void> _pickImage(ImageSource source) async {
    try {
      final picked = await AppImagePicker.pickImage(
        context: context,
        source: source,
      );

      if (picked != null) {
        final bytes = await picked.readAsBytes();
        setState(() {
          _imageFile = File(picked.path);
          _imageBytes = bytes;
          _videoFile = null;
          _videoPlayerController?.dispose();
          _videoPlayerController = null;
          _currentMode = StatusComposerMode.photo;
        });
      }
    } catch (e) {
      debugPrint('[CreateTharavaduStatusSheet] Pick image error: $e');
    }
  }

  Future<void> _pickVideo() async {
    try {
      final picker = ImagePicker();
      final picked = await picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(seconds: 30),
      );

      if (picked != null) {
        final file = File(picked.path);
        final controller = VideoPlayerController.file(file);
        await controller.initialize();
        controller.setLooping(true);

        setState(() {
          _videoFile = file;
          _videoPlayerController?.dispose();
          _videoPlayerController = controller;
          _imageFile = null;
          _imageBytes = null;
          _currentMode = StatusComposerMode.video;
        });
      }
    } catch (e) {
      debugPrint('[CreateTharavaduStatusSheet] Pick video error: $e');
    }
  }

  Future<void> _toggleAudioRecording() async {
    if (_isRecordingAudio) {
      // Stop recording
      _recordTimer?.cancel();
      final path = await _audioRecorder?.stop();
      setState(() {
        _isRecordingAudio = false;
        _recordedAudioPath = path;
      });
    } else {
      // Start recording
      try {
        if (await _audioRecorder?.hasPermission() == true) {
          final tempDir = await getTemporaryDirectory();
          final path = '${tempDir.path}/status_voice_${DateTime.now().millisecondsSinceEpoch}.m4a';

          await _audioRecorder?.start(
            const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 128000),
            path: path,
          );

          setState(() {
            _isRecordingAudio = true;
            _recordSeconds = 0;
            _recordedAudioPath = null;
            _currentMode = StatusComposerMode.voice;
          });

          _recordTimer?.cancel();
          _recordTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
            if (mounted) {
              setState(() => _recordSeconds++);
            }
          });
        }
      } catch (e) {
        debugPrint('[CreateTharavaduStatusSheet] Audio record error: $e');
      }
    }
  }

  Future<void> _toggleAudioPlayback() async {
    if (_recordedAudioPath == null) return;
    if (_isPlayingAudio) {
      await _audioPlayer?.pause();
    } else {
      await _audioPlayer?.play(ap.DeviceFileSource(_recordedAudioPath!));
    }
  }

  // ─── SUBMISSION & BROADCAST ───────────────────────────────────────────────

  Future<void> _submitStatus() async {
    final text = _contentController.text.trim();

    // Validation
    if (_currentMode == StatusComposerMode.text && text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ദയവായി സ്റ്റാറ്റസ് വിവരങ്ങൾ ടൈപ്പ് ചെയ്യുക.')),
      );
      return;
    }

    if (_currentMode == StatusComposerMode.photo && _imageBytes == null && text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ഒരു ഫോട്ടോ തിരഞ്ഞെടുക്കുക.')),
      );
      return;
    }

    if (_currentMode == StatusComposerMode.video && _videoFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ഒരു വീഡിയോ തിരഞ്ഞെടുക്കുക.')),
      );
      return;
    }

    if (_currentMode == StatusComposerMode.voice && _recordedAudioPath == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ദയവായി വോയ്സ് റെക്കോർഡ് ചെയ്യുക.')),
      );
      return;
    }

    setState(() {
      _isUploading = true;
      _uploadProgressText = 'തയ്യാറാക്കുന്നു...';
    });

    final me = MockData().currentUser;
    final authorId = FirebaseAuth.instance.currentUser?.uid ?? me?.id ?? 'user_${DateTime.now().millisecondsSinceEpoch}';
    final authorName = (me?.name != null && me!.name.isNotEmpty) ? me.name : 'കുറിച്ച്യർ അംഗം';

    final effectiveClanId = _isPublicBroadcast ? 0 : _selectedClan.id;
    final effectiveClanName = _isPublicBroadcast
        ? 'എല്ലാ തറവാടുകൾക്കും പൊതുവായി (Public)'
        : _selectedClan.displayName;

    String? uploadedMediaUrl;

    // 1. Upload media if present
    if (_imageBytes != null) {
      setState(() => _uploadProgressText = 'ചിത്രം അപ്‌ലോഡ് ചെയ്യുന്നു...');
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'tharavadu_${effectiveClanId}_${authorId}_$timestamp.jpg';

      uploadedMediaUrl = await SupabaseStoryService.instance.uploadMediaBytes(
        bytes: _imageBytes!,
        fileName: fileName,
        contentType: 'image/jpeg',
      );
    }

    // 2. Build Interactive Widgets Payload
    Map<String, dynamic>? pollData;
    if (_showPollWidget && _pollQuestionController.text.trim().isNotEmpty) {
      pollData = {
        'question': _pollQuestionController.text.trim(),
        'option1': _pollOption1Controller.text.trim().isNotEmpty ? _pollOption1Controller.text.trim() : 'അതെ (Yes)',
        'option2': _pollOption2Controller.text.trim().isNotEmpty ? _pollOption2Controller.text.trim() : 'അല്ല (No)',
        'votes': <String, dynamic>{},
      };
    }

    String? locationTag;
    if (_showLocationWidget && _locationController.text.trim().isNotEmpty) {
      locationTag = _locationController.text.trim();
    }

    String? countdownTitle;
    DateTime? countdownEnd;
    if (_showCountdownWidget && _countdownTitleController.text.trim().isNotEmpty) {
      countdownTitle = _countdownTitleController.text.trim();
      countdownEnd = _countdownTargetDateTime ?? DateTime.now().add(const Duration(days: 1));
    }

    // 3. PostType determination
    PostType postType = PostType.text;
    if (_currentMode == StatusComposerMode.photo) {
      postType = PostType.photo;
    } else if (_currentMode == StatusComposerMode.video) {
      postType = PostType.video;
    } else if (_currentMode == StatusComposerMode.voice) {
      postType = PostType.audio;
    }

    // 4. Create StatusPost instance
    final statusId = 'status_${DateTime.now().millisecondsSinceEpoch}';
    final newStatusPost = StatusPost(
      id: statusId,
      creatorId: authorId,
      clanId: effectiveClanId,
      content: text,
      createdAt: DateTime.now(),
      feedPhotoUrl: uploadedMediaUrl ?? (_imageFile?.path),
      imageBytes: _imageBytes,
      videoUrl: _videoFile?.path,
      feedAudioUrl: _recordedAudioPath,
      postType: postType,
      isPublic: _isPublicBroadcast,
      creatorName: authorName,
      creatorPhotoUrl: me?.photoUrl,
      creatorTharavadu: effectiveClanName,
      poll: pollData,
      location: locationTag,
      countdownEnd: countdownEnd,
      countdownTitle: countdownTitle,
    );

    // 5. Broadcast locally to MockData and StatusService immediately
    StatusService.instance.addStatusLocally(newStatusPost);

    // 6. Push to Firestore collections (statuses, tharavadu_posts, tharavadu_stories)
    try {
      final firestorePayload = {
        'id': statusId,
        'creator_id': authorId,
        'author_id': authorId,
        'user_id': authorId,
        'clan_id': effectiveClanId,
        'tharavad_id': effectiveClanId,
        'clan_name': effectiveClanName,
        'tharavadu_name': effectiveClanName,
        'content': PublicContactSanitizer.redact(text),
        'text_content': PublicContactSanitizer.redact(text),
        'caption': PublicContactSanitizer.redact(text),
        'media_url': uploadedMediaUrl ?? newStatusPost.imageUrl,
        'feed_photo_url': uploadedMediaUrl ?? newStatusPost.feedPhotoUrl,
        'post_type': postType.name,
        'status_type': postType.name,
        'is_public': _isPublicBroadcast,
        'visibility': _isPublicBroadcast ? 'public' : 'clan',
        'created_at': FieldValue.serverTimestamp(),
        'likes': <String>[],
        'likes_count': 0,
        'views': <String>[],
        if (pollData != null) 'poll': pollData,
        if (locationTag != null) 'location': locationTag,
        if (countdownEnd != null) 'countdown_end': countdownEnd.toIso8601String(),
        if (countdownTitle != null) 'countdown_title': countdownTitle,
      };

      await FirebaseFirestore.instance.collection('statuses').doc(statusId).set(firestorePayload, SetOptions(merge: true));
      await FirebaseFirestore.instance.collection('tharavadu_posts').doc(statusId).set(firestorePayload, SetOptions(merge: true));
      await FirebaseFirestore.instance.collection('tharavadu_stories').doc(statusId).set(firestorePayload, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[CreateTharavaduStatusSheet] Firestore broadcast note: $e');
    }

    if (!mounted) return;
    setState(() => _isUploading = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _isPublicBroadcast
              ? '🌐 എല്ലാ തറവാടുകൾക്കും പൊതുവായി സ്റ്റാറ്റസ് വിജയകരമായി പങ്കിട്ടു!'
              : '🎉 $effectiveClanName സ്റ്റാറ്റസ് വിജയകരമായി പങ്കിട്ടു!',
        ),
        backgroundColor: const Color(0xFF1B5E20),
        duration: const Duration(seconds: 3),
      ),
    );
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.92,
      ),
      padding: EdgeInsets.only(bottom: bottomInset),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Top Drag Handle
              Center(
                child: Container(
                  width: 44,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Title Header
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF000080).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.auto_stories, color: Color(0xFF000080), size: 20),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'തറവാട് സ്റ്റാറ്റസ് പങ്കിടുക',
                          style: TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        Text(
                          '24 മണിക്കൂർ ലൈവായി നിലനിൽക്കുന്ന വിശേഷങ്ങൾ',
                          style: TextStyle(fontSize: 11.5, color: Color(0xFF64748B)),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.grey),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(height: 20),

              // ─── 1. PUBLIC BROADCAST TOGGLE & THARAVADU SELECTOR ──────────
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _isPublicBroadcast ? const Color(0xFFEFF6FF) : const Color(0xFFFFFBEB),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _isPublicBroadcast ? const Color(0xFF3B82F6) : const Color(0xFFF59E0B),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _isPublicBroadcast ? Icons.public : Icons.temple_hindu,
                          color: _isPublicBroadcast ? const Color(0xFF1E40AF) : const Color(0xFF92400E),
                          size: 20,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _isPublicBroadcast
                                ? 'എല്ലാ തറവാടുകൾക്കും പൊതുവായി (Public Broadcast)'
                                : 'ഒരു പ്രത്യേക തറവാടിന് മാത്രം (Clan Specific)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: _isPublicBroadcast ? const Color(0xFF1E40AF) : const Color(0xFF92400E),
                            ),
                          ),
                        ),
                        Switch(
                          value: _isPublicBroadcast,
                          onChanged: (val) {
                            setState(() => _isPublicBroadcast = val);
                          },
                          activeThumbColor: const Color(0xFF1E40AF),
                        ),
                      ],
                    ),
                    if (!_isPublicBroadcast) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<Clan>(
                            value: _selectedClan,
                            isExpanded: true,
                            items: [
                              DropdownMenuItem<Clan>(
                                value: publicAllClan,
                                child: Text(
                                  publicAllClan.displayName,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF000080),
                                  ),
                                ),
                              ),
                              ...allClans.where((c) => c.isActive && c.id > 0).map((clan) {
                                return DropdownMenuItem<Clan>(
                                  value: clan,
                                  child: Text(
                                    clan.displayName,
                                    style: const TextStyle(fontSize: 12.5, color: Color(0xFF1E293B)),
                                  ),
                                );
                              }),
                            ],
                            onChanged: (Clan? newClan) {
                              if (newClan != null) {
                                setState(() {
                                  if (newClan.id == 0) {
                                    _isPublicBroadcast = true;
                                  } else {
                                    _isPublicBroadcast = false;
                                    _selectedClan = newClan;
                                  }
                                });
                              }
                            },
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ─── 2. MEDIA FORMAT TABS (Photo, Video, Voice, Text) ─────────
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildModeChip(StatusComposerMode.photo, Icons.photo_camera, 'ഫോട്ടോ'),
                    _buildModeChip(StatusComposerMode.video, Icons.videocam, 'വീഡിയോ'),
                    _buildModeChip(StatusComposerMode.voice, Icons.mic, 'വോയ്സ് നോട്ട്'),
                    _buildModeChip(StatusComposerMode.text, Icons.text_fields, 'വാചകം'),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // ─── 3. PREVIEW & INPUT BODIES ACCORDING TO MODE ───────────────
              if (_currentMode == StatusComposerMode.photo) ...[
                if (_imageBytes != null) ...[
                  Stack(
                    alignment: Alignment.topRight,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Image.memory(
                          _imageBytes!,
                          height: 200,
                          width: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: GestureDetector(
                          onTap: () => setState(() {
                            _imageFile = null;
                            _imageBytes = null;
                          }),
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close, color: Colors.white, size: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  Container(
                    height: 110,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade300, style: BorderStyle.solid),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _pickImage(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library, size: 18),
                          label: const Text('ഗാലറി'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF000080),
                            side: const BorderSide(color: Color(0xFF000080)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                        const SizedBox(width: 14),
                        OutlinedButton.icon(
                          onPressed: () => _pickImage(ImageSource.camera),
                          icon: const Icon(Icons.camera_alt, size: 18),
                          label: const Text('ക്യാമറ'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFF1E3A8A),
                            side: const BorderSide(color: Color(0xFF1E3A8A)),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
              ] else if (_currentMode == StatusComposerMode.video) ...[
                if (_videoFile != null && _videoPlayerController != null && _videoPlayerController!.value.isInitialized) ...[
                  Stack(
                    alignment: Alignment.center,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(
                          height: 200,
                          width: double.infinity,
                          child: AspectRatio(
                            aspectRatio: _videoPlayerController!.value.aspectRatio,
                            child: VideoPlayer(_videoPlayerController!),
                          ),
                        ),
                      ),
                      IconButton(
                        iconSize: 48,
                        icon: Icon(
                          _isVideoPlaying ? Icons.pause_circle_filled : Icons.play_circle_fill,
                          color: Colors.white.withValues(alpha: 0.9),
                        ),
                        onPressed: () {
                          setState(() {
                            if (_videoPlayerController!.value.isPlaying) {
                              _videoPlayerController!.pause();
                              _isVideoPlaying = false;
                            } else {
                              _videoPlayerController!.play();
                              _isVideoPlaying = true;
                            }
                          });
                        },
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: GestureDetector(
                          onTap: () {
                            _videoPlayerController?.pause();
                            _videoPlayerController?.dispose();
                            setState(() {
                              _videoFile = null;
                              _videoPlayerController = null;
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: const BoxDecoration(
                              color: Colors.black54,
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(Icons.close, color: Colors.white, size: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ] else ...[
                  Container(
                    height: 110,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Center(
                      child: OutlinedButton.icon(
                        onPressed: _pickVideo,
                        icon: const Icon(Icons.video_library, size: 20),
                        label: const Text('ഗാലറിയിൽ നിന്ന് 30-സെക്കൻഡ് വീഡിയോ തിരഞ്ഞെടുക്കുക'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFF000080),
                          side: const BorderSide(color: Color(0xFF000080)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 12),
              ] else if (_currentMode == StatusComposerMode.voice) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: _isRecordingAudio ? Colors.red.shade50 : const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: _isRecordingAudio ? Colors.red : Colors.grey.shade300),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            _isRecordingAudio ? Icons.fiber_manual_record : Icons.mic,
                            color: _isRecordingAudio ? Colors.red : const Color(0xFF000080),
                            size: 24,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            _isRecordingAudio
                                ? 'റെക്കോർഡിംഗ്: ${(_recordSeconds ~/ 60).toString().padLeft(2, '0')}:${(_recordSeconds % 60).toString().padLeft(2, '0')}'
                                : (_recordedAudioPath != null ? 'വോയ്സ് റെക്കോർഡ് ചെയ്തു!' : 'വോയ്സ് നോട്ട് റെക്കോർഡ് ചെയ്യാം'),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                              color: _isRecordingAudio ? Colors.red : const Color(0xFF1E293B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _toggleAudioRecording,
                            icon: Icon(_isRecordingAudio ? Icons.stop : Icons.mic, color: Colors.white),
                            label: Text(_isRecordingAudio ? 'നിർത്തുക (Stop)' : 'റെക്കോർഡ് ആരംഭിക്കുക'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _isRecordingAudio ? Colors.red : const Color(0xFF000080),
                            ),
                          ),
                          if (_recordedAudioPath != null && !_isRecordingAudio) ...[
                            const SizedBox(width: 12),
                            IconButton.filled(
                              icon: Icon(_isPlayingAudio ? Icons.pause : Icons.play_arrow),
                              onPressed: _toggleAudioPlayback,
                              style: IconButton.styleFrom(backgroundColor: const Color(0xFF1B5E20)),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ] else ...[
                // Text Status Live Preview
                Container(
                  height: 160,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(
                      colors: _gradientPresets[_selectedGradientIndex],
                    ),
                  ),
                  child: Center(
                    child: Text(
                      _contentController.text.trim().isNotEmpty
                          ? _contentController.text.trim()
                          : 'നിങ്ങളുടെ തറവാട് സ്റ്റാറ്റസ് ഇവിടെ കാണിക്കും...',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                // Gradient preset circles
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_gradientPresets.length, (idx) {
                    final isSel = _selectedGradientIndex == idx;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedGradientIndex = idx),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 5),
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: LinearGradient(colors: _gradientPresets[idx]),
                          border: Border.all(color: isSel ? Colors.amber : Colors.white, width: 2),
                        ),
                      ),
                    );
                  }),
                ),
                const SizedBox(height: 12),
              ],

              // Content / Caption Input
              TextField(
                controller: _contentController,
                maxLines: _currentMode == StatusComposerMode.text ? 3 : 2,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: _currentMode == StatusComposerMode.text
                      ? 'തറവാട്ടിലെ വിശേഷങ്ങളും വാർത്തകളും ഇവിടെ എഴുതുക...'
                      : 'സ്റ്റാറ്റസ് അടിക്കുറിപ്പ് നൽകുക (ഓപ്ഷണൽ)...',
                  filled: true,
                  fillColor: Colors.grey.shade50,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  contentPadding: const EdgeInsets.all(12),
                ),
              ),
              const SizedBox(height: 16),

              // ─── 4. INTERACTIVE WIDGETS (Poll, Location, Countdown) ───────
              Row(
                children: [
                  _buildInteractiveToggle(
                    icon: Icons.poll_outlined,
                    label: 'പോൾ (Poll)',
                    isActive: _showPollWidget,
                    onTap: () => setState(() => _showPollWidget = !_showPollWidget),
                  ),
                  const SizedBox(width: 8),
                  _buildInteractiveToggle(
                    icon: Icons.location_on_outlined,
                    label: 'സ്ഥലം',
                    isActive: _showLocationWidget,
                    onTap: () => setState(() => _showLocationWidget = !_showLocationWidget),
                  ),
                  const SizedBox(width: 8),
                  _buildInteractiveToggle(
                    icon: Icons.timer_outlined,
                    label: 'കൗണ്ട്‌ഡൗൺ',
                    isActive: _showCountdownWidget,
                    onTap: () => setState(() => _showCountdownWidget = !_showCountdownWidget),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Poll Input Fields
              if (_showPollWidget) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.purple.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.purple.shade200),
                  ),
                  child: Column(
                    children: [
                      TextField(
                        controller: _pollQuestionController,
                        decoration: const InputDecoration(
                          hintText: 'പോൾ ചോദ്യം നൽകുക (Poll Question)...',
                          isDense: true,
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _pollOption1Controller,
                              decoration: const InputDecoration(
                                hintText: 'ഓപ്ഷൻ 1 (ഉദാ: അതെ)',
                                isDense: true,
                                filled: true,
                                fillColor: Colors.white,
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: TextField(
                              controller: _pollOption2Controller,
                              decoration: const InputDecoration(
                                hintText: 'ഓപ്ഷൻ 2 (ഉദാ: അല്ല)',
                                isDense: true,
                                filled: true,
                                fillColor: Colors.white,
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Location Input Field
              if (_showLocationWidget) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.green.shade200),
                  ),
                  child: TextField(
                    controller: _locationController,
                    decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.place, color: Color(0xFF1B5E20)),
                      hintText: 'സ്ഥലത്തിന്റെ പേര് നൽകുക (ഉദാ: മാനന്തവാടി, വയനാട്)',
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Countdown Input Fields
              if (_showCountdownWidget) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.orange.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.orange.shade200),
                  ),
                  child: Column(
                    children: [
                      TextField(
                        controller: _countdownTitleController,
                        decoration: const InputDecoration(
                          hintText: 'പരിപാടിയുടെ പേര് (ഉദാ: തറവാട് ഉത്സവം 2026)',
                          isDense: true,
                          filled: true,
                          fillColor: Colors.white,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(
                          _countdownTargetDateTime != null
                              ? 'തീയതി: ${_countdownTargetDateTime!.day}/${_countdownTargetDateTime!.month}/${_countdownTargetDateTime!.year}'
                              : 'തീയതി തിരഞ്ഞെടുക്കുക',
                        ),
                        onPressed: () async {
                          final pickedDate = await showDatePicker(
                            context: context,
                            initialDate: DateTime.now().add(const Duration(days: 1)),
                            firstDate: DateTime.now(),
                            lastDate: DateTime.now().add(const Duration(days: 365)),
                          );
                          if (pickedDate != null) {
                            setState(() => _countdownTargetDateTime = pickedDate);
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // Category Filter Chips
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _buildCategoryChip(StatusCategory.general, '💬 പൊതുവായത്'),
                    _buildCategoryChip(StatusCategory.notice, '📢 അറിയിപ്പ്'),
                    _buildCategoryChip(StatusCategory.wedding, '💍 വിവാഹം'),
                    _buildCategoryChip(StatusCategory.celebration, '🎉 ആഘോഷം'),
                    _buildCategoryChip(StatusCategory.obituary, '🕊️ ആദരാഞ്ജലി'),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // Progress Indicator
              if (_isUploading) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF000080)),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      _uploadProgressText,
                      style: const TextStyle(fontSize: 12, color: Color(0xFF1E293B), fontWeight: FontWeight.w500),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],

              // Post Button
              ElevatedButton.icon(
                onPressed: _isUploading ? null : _submitStatus,
                icon: const Icon(Icons.send_rounded, color: Colors.white, size: 18),
                label: Text(
                  _isUploading ? 'അപ്‌ലോഡ് ചെയ്യുന്നു...' : 'സ്റ്റാറ്റസ് പങ്കിടുക (Post 24h Story)',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Colors.white),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF000080),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  elevation: 2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildModeChip(StatusComposerMode mode, IconData icon, String label) {
    final isSelected = _currentMode == mode;
    return GestureDetector(
      onTap: () => setState(() => _currentMode = mode),
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF000080) : Colors.grey.shade100,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: isSelected ? const Color(0xFF000080) : Colors.grey.shade300),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: isSelected ? Colors.white : const Color(0xFF334155)),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? Colors.white : const Color(0xFF334155),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInteractiveToggle({
    required IconData icon,
    required String label,
    required bool isActive,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: OutlinedButton.icon(
        icon: Icon(icon, size: 16, color: isActive ? const Color(0xFF000080) : Colors.grey.shade700),
        label: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: isActive ? const Color(0xFF000080) : Colors.grey.shade700,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 8),
          side: BorderSide(color: isActive ? const Color(0xFF000080) : Colors.grey.shade300),
          backgroundColor: isActive ? const Color(0xFFEFF6FF) : Colors.transparent,
        ),
        onPressed: onTap,
      ),
    );
  }

  Widget _buildCategoryChip(StatusCategory category, String label) {
    final isSelected = _selectedCategory == category;
    return Padding(
      padding: const EdgeInsets.only(right: 8.0),
      child: FilterChip(
        selected: isSelected,
        label: Text(label),
        labelStyle: TextStyle(
          fontSize: 11.5,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          color: isSelected ? Colors.white : const Color(0xFF334155),
        ),
        backgroundColor: Colors.grey.shade100,
        selectedColor: const Color(0xFF000080),
        checkmarkColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: isSelected ? const Color(0xFF000080) : Colors.grey.shade300),
        ),
        onSelected: (bool selected) {
          if (selected) setState(() => _selectedCategory = category);
        },
      ),
    );
  }
}
