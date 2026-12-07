import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:video_player/video_player.dart';
import '../../../core/utils/mock_data.dart';
import '../../../core/services/matching_service.dart';
import '../../../core/services/tharavadu_feed_service.dart';
import '../../../widgets/tharavadu/tharavadu_media_service.dart';
import '../../../core/services/guest_permission_service.dart';
import '../../../core/services/app_image_picker.dart';
import '../tharavadu_list.dart';

class CreateFeedPostDialog extends StatefulWidget {
  const CreateFeedPostDialog({super.key});

  @override
  State<CreateFeedPostDialog> createState() => _CreateFeedPostDialogState();
}

class _CreateFeedPostDialogState extends State<CreateFeedPostDialog> {
  final TextEditingController _textController = TextEditingController();
  final ImagePicker _imagePicker = ImagePicker();

  // Photo state
  File? _selectedImage;
  Uint8List? _imageBytes;
  XFile? _pickedXFile;

  // Video state (up to 30s)
  File? _selectedVideo;
  int? _videoDurationSeconds;
  VideoPlayerController? _videoPreviewController;

  bool _isVideo = false;
  String _selectedVisibility = 'public'; // 'public', 'panthi', 'bandhu', 'guest_hub'
  bool _isSubmitting = false;

  @override
  void dispose() {
    _textController.dispose();
    _videoPreviewController?.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    if (GuestPermissionService.isGuest) {
      GuestPermissionService.showUploadRestrictedDialog(context);
      return;
    }
    try {
      final XFile? pickedFile = await AppImagePicker.pickImage(
        context: context,
        source: source,
      );
      if (pickedFile != null) {
        final bytes = await pickedFile.readAsBytes();
        _clearMedia();
        setState(() {
          _pickedXFile = pickedFile;
          _imageBytes = bytes;
          _isVideo = false;
          try {
            _selectedImage = File(pickedFile.path);
          } catch (_) {
            _selectedImage = null;
          }
        });
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
    }
  }

  Future<void> _pickVideo(ImageSource source) async {
    if (GuestPermissionService.isGuest) {
      GuestPermissionService.showUploadRestrictedDialog(context);
      return;
    }
    try {
      final XFile? pickedFile = await _imagePicker.pickVideo(
        source: source,
        maxDuration: const Duration(seconds: 30),
      );
      if (pickedFile == null) return;

      final file = File(pickedFile.path);

      // Validate strict 30-second duration constraint
      VideoPlayerController tempController = VideoPlayerController.file(file);
      await tempController.initialize();
      final duration = tempController.value.duration;

      if (duration.inSeconds > 30) {
        await tempController.dispose();
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'വീഡിയോ ദൈർഘ്യം പരമാവധി 30 സെക്കൻഡ് ആയിരിക്കണം (${duration.inSeconds} സെക്കൻഡ് കണ്ടെത്തി).',
              ),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }

      _clearMedia();
      _videoPreviewController = tempController;
      _videoPreviewController!.setLooping(true);
      _videoPreviewController!.play();

      setState(() {
        _selectedVideo = file;
        _videoDurationSeconds = duration.inSeconds;
        _isVideo = true;
      });
    } catch (e) {
      debugPrint('Error picking video: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('വീഡിയോ തിരഞ്ഞെടുക്കാൻ കഴിഞ്ഞില്ല: $e')),
        );
      }
    }
  }

  void _clearMedia() {
    _videoPreviewController?.dispose();
    _videoPreviewController = null;
    _selectedVideo = null;
    _videoDurationSeconds = null;
    _selectedImage = null;
    _imageBytes = null;
    _pickedXFile = null;
    _isVideo = false;
  }

  Future<void> _submitPost() async {
    if (GuestPermissionService.isGuest) {
      GuestPermissionService.showUploadRestrictedDialog(context);
      return;
    }

    final text = _textController.text.trim();
    if (text.isEmpty && _imageBytes == null && _selectedImage == null && _selectedVideo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'ദയവായി കുറിപ്പോ ഫോട്ടോയോ ഷോർട്ട് വീഡിയോയോ ചേർക്കുക.',
          ),
        ),
      );
      return;
    }

    final user = MockData().currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('ലോഗിൻ വിവരങ്ങൾ ലഭ്യമല്ല. ദയവായി ലോഗിൻ ചെയ്യുക.'),
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      String? uploadedMediaUrl;

      // 1. Upload Video (if selected)
      if (_isVideo && _selectedVideo != null) {
        uploadedMediaUrl = await TharavaduMediaService.instance.uploadMediaFile(
          file: _selectedVideo!,
          userId: user.id,
          bucket: 'feed_media',
        );
      }
      // 2. Upload Photo (if selected)
      else if (_imageBytes != null) {
        final ext = _pickedXFile?.name.split('.').last ?? 'jpg';
        uploadedMediaUrl = await TharavaduMediaService.instance.uploadMediaBytes(
          bytes: _imageBytes!,
          fileExt: ext,
          userId: user.id,
          bucket: 'feed_media',
        );
      } else if (_selectedImage != null) {
        uploadedMediaUrl = await TharavaduMediaService.instance.uploadMediaFile(
          file: _selectedImage!,
          userId: user.id,
          bucket: 'feed_media',
        );
      }

      // Resolve clan, tharavadu tag, and moiety
      final myTharavaduId = user.tharavaduId != 0 ? user.tharavaduId : user.motherClanId;
      final clan = getClanById(myTharavaduId);
      final tharavaduTag = (user.motherTharavadu?.isNotEmpty == true
              ? user.motherTharavadu!
              : (user.tharavaduName.isNotEmpty ? user.tharavaduName : (clan?.name ?? 'തറവാട്')))
          .trim();
      final moiety = MatchingService.resolveUserMoiety(user);

      final mediaType = _isVideo ? 'video' : (uploadedMediaUrl != null ? 'photo' : 'text');

      // Create post with 7-day TTL and dual-sync to Supabase & Firestore
      final success = await TharavaduFeedService.instance.createFeedPost(
        authorId: user.id,
        authorName: user.name,
        authorPhoto: user.photoUrl,
        tharavaduTag: tharavaduTag,
        clanId: myTharavaduId,
        moiety: moiety,
        content: text,
        mediaUrl: uploadedMediaUrl,
        mediaType: mediaType,
        isVideo: _isVideo,
        videoDurationSeconds: _videoDurationSeconds,
        visibility: _selectedVisibility,
      );

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              success
                  ? 'തറവാട് ഫീഡിലേക്ക് വിജയകരമായി പോസ്റ്റ് ചെയ്തു! (7-day active)'
                  : 'പോസ്റ്റ് പ്രാദേശികമായി സേവ് ചെയ്തു.',
            ),
            backgroundColor: const Color(0xFF000080),
          ),
        );
      }
    } catch (e) {
      debugPrint('Error submitting feed post: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('പോസ്റ്റ് ചെയ്യാൻ കഴിഞ്ഞില്ല: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = MockData().currentUser;
    final myTharavaduId = user != null
        ? (user.tharavaduId != 0 ? user.tharavaduId : user.motherClanId)
        : 1;
    final clan = getClanById(myTharavaduId);
    final tharavaduTag = user != null
        ? (user.motherTharavadu?.isNotEmpty == true
            ? user.motherTharavadu!
            : (user.tharavaduName.isNotEmpty ? user.tharavaduName : (clan?.name ?? 'തറവാട്')))
        : 'തറവാട്';
    final moiety = user != null ? MatchingService.resolveUserMoiety(user) : 'panthi';
    final isPanthi = moiety.toLowerCase() == 'panthi';

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Padding(
        padding: const EdgeInsets.all(20.0),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Row(
                      children: [
                        Icon(Icons.campaign, color: Color(0xFF000080), size: 22),
                        SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'തറവാട് പോസ്റ്റ് നിർമ്മിക്കുക',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF000080),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: _isSubmitting ? null : () => Navigator.pop(context),
                  ),
                ],
              ),
              const Divider(),
              const SizedBox(height: 8),

              // Poster Info Preview: Photo + Name + Tharavadu Tag + Moiety
              Builder(
                builder: (context) {
                  final photoUrl = user?.photoUrl;
                  final hasValidPhoto = photoUrl != null && photoUrl.startsWith('http');
                  return Row(
                    children: [
                      CircleAvatar(
                        radius: 20,
                        backgroundColor: const Color(0xFF000080).withValues(alpha: 0.1),
                        backgroundImage: hasValidPhoto ? NetworkImage(photoUrl) : null,
                        child: !hasValidPhoto
                            ? const Icon(Icons.person, color: Color(0xFF000080), size: 22)
                            : null,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user?.name ?? 'അംഗം',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5),
                            ),
                            const SizedBox(height: 2),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF000080).withValues(alpha: 0.08),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    tharavaduTag,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: Color(0xFF000080),
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: isPanthi ? Colors.teal.shade50 : Colors.indigo.shade50,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    isPanthi ? 'പന്തി (Panthi)' : 'ബന്ധു (Bandhu)',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.bold,
                                      color: isPanthi ? Colors.teal.shade800 : Colors.indigo.shade800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),

              // Visibility Scope Selector
              const Text(
                'ആരൊക്കെ കാണണം? (Visibility Scope)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: _selectedVisibility,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(
                        value: 'members_only',
                        child: Text('🔒 സ്വന്തം തറവാട്ടുകാർക്ക് മാത്രം (Tharavadu Members Only)'),
                      ),
                      DropdownMenuItem(
                        value: 'public',
                        child: Text('🌐 പൊതു കമ്മ്യൂണിറ്റി ഫീഡ് (All Community)'),
                      ),
                      DropdownMenuItem(
                        value: 'panthi',
                        child: Text('🛡️ പന്തി ഹബ് മാത്രം (Panthi Hub Only)'),
                      ),
                      DropdownMenuItem(
                        value: 'bandhu',
                        child: Text('🤝 ബന്ധു ഹബ് മാത്രം (Bandhu Hub Only)'),
                      ),
                      DropdownMenuItem(
                        value: 'guest_hub',
                        child: Text('✨ ഗെസ്റ്റ് ഹബ് (Guest Hub & Visitors)'),
                      ),
                    ],
                    onChanged: _isSubmitting
                        ? null
                        : (val) {
                            if (val != null) {
                              setState(() => _selectedVisibility = val);
                            }
                          },
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Post Text Composer
              TextField(
                controller: _textController,
                maxLines: 4,
                decoration: InputDecoration(
                  hintText: 'നിങ്ങളുടെ തറവാട് അറിയിപ്പുകളും വിശേഷങ്ങളും ഇവിടെ എഴുതുക...',
                  hintStyle: TextStyle(fontSize: 13, color: Colors.grey.shade400),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide(color: Colors.grey.shade300),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: Color(0xFF000080)),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Rich Media Preview Area (Video or Photo)
              if (_isVideo && _selectedVideo != null) ...[
                Stack(
                  alignment: Alignment.topRight,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        height: 180,
                        width: double.infinity,
                        color: Colors.black,
                        child: _videoPreviewController != null &&
                                _videoPreviewController!.value.isInitialized
                            ? AspectRatio(
                                aspectRatio: _videoPreviewController!.value.aspectRatio,
                                child: VideoPlayer(_videoPreviewController!),
                              )
                            : const Center(
                                child: CircularProgressIndicator(color: Colors.white),
                              ),
                      ),
                    ),
                    // Video Duration Badge
                    Positioned(
                      bottom: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(Icons.timer, color: Colors.amberAccent, size: 12),
                            const SizedBox(width: 4),
                            Text(
                              '${_videoDurationSeconds ?? 0}s (30s Max)',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Close button
                    GestureDetector(
                      onTap: () => setState(() => _clearMedia()),
                      child: Container(
                        margin: const EdgeInsets.all(8),
                        padding: const EdgeInsets.all(5),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close, color: Colors.white, size: 18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ] else if (_imageBytes != null || _selectedImage != null) ...[
                Stack(
                  alignment: Alignment.topRight,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: _imageBytes != null
                          ? Image.memory(
                              _imageBytes!,
                              width: double.infinity,
                              height: 160,
                              fit: BoxFit.cover,
                            )
                          : Image.file(
                              _selectedImage!,
                              width: double.infinity,
                              height: 160,
                              fit: BoxFit.cover,
                            ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _clearMedia()),
                      child: Container(
                        margin: const EdgeInsets.all(8),
                        padding: const EdgeInsets.all(5),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(Icons.close, color: Colors.white, size: 18),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ] else ...[
                // Media Upload Buttons: Photos + Short Videos (up to 30s)
                const Text(
                  'മീഡിയ ചേർക്കുക (Photos & Short Videos up to 30s)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    // Photo Pick
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isSubmitting ? null : () => _pickImage(ImageSource.gallery),
                        icon: const Icon(Icons.photo_library_outlined, size: 18, color: Color(0xFF000080)),
                        label: const Text(
                          'ഫോട്ടോ',
                          style: TextStyle(fontSize: 12, color: Color(0xFF000080)),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          side: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Video Pick (30s)
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isSubmitting ? null : () => _pickVideo(ImageSource.gallery),
                        icon: const Icon(Icons.videocam_outlined, size: 20, color: Colors.deepOrange),
                        label: const Text(
                          'വീഡിയോ (30s)',
                          style: TextStyle(fontSize: 12, color: Colors.deepOrange, fontWeight: FontWeight.bold),
                        ),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          side: BorderSide(color: Colors.deepOrange.shade200),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    // Camera Action
                    IconButton(
                      onPressed: _isSubmitting ? null : () => _pickImage(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined, color: Color(0xFF000080)),
                      tooltip: 'ക്യാമറ',
                      style: IconButton.styleFrom(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],

              // 7-day TTL Notice
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.auto_delete_outlined, size: 14, color: Colors.amber),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'ഈ പോസ്റ്റ് 7 ദിവസം കഴിയുമ്പോൾ സ്വയമേവ നീക്കം ചെയ്യപ്പെടും (7-day TTL).',
                        style: TextStyle(fontSize: 10.5, color: Color(0xFF854D0E)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Submit / Cancel
              if (_isSubmitting)
                const Center(
                  child: Column(
                    children: [
                      CircularProgressIndicator(color: Color(0xFF000080)),
                      SizedBox(height: 10),
                      Text(
                        'പോസ്റ്റ് അപ്‌ലോഡ് ചെയ്യുന്നു...',
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                    ],
                  ),
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('റദ്ദാക്കുക', style: TextStyle(color: Colors.grey)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF000080),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                        onPressed: _submitPost,
                        child: const Text(
                          'പോസ്റ്റ് ചെയ്യുക',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}
