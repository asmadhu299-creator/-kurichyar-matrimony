import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import '../../core/models/models.dart';
import '../../core/services/profile_email_lookup_helper.dart';
import '../../core/utils/mock_data.dart';
import '../../widgets/tharavadu/tharavadu_chat_feed.dart';

class TharavaduDetailsPage extends StatefulWidget {
  final Clan clan;
  final UserProfile? currentUser;
  final VoidCallback? onUploadSuccess;
  final ValueChanged<String>? onClanImageUpdate;

  const TharavaduDetailsPage({
    super.key,
    required this.clan,
    this.currentUser,
    this.onUploadSuccess,
    this.onClanImageUpdate,
  });

  @override
  State<TharavaduDetailsPage> createState() => _TharavaduDetailsPageState();
}

class _TharavaduDetailsPageState extends State<TharavaduDetailsPage> {
  String? winningPhotoUrl;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _feedSubscription;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _clanSubscription;
  bool _isTrending = false;
  String? _activeAdminId;
  String? _activeAdminName;

  bool get _isTharavaduAdmin {
    final user = widget.currentUser ?? MockData().currentUser;
    if (user == null || user.id == 'guest' || user.id.isEmpty) return false;
    if (user.isAdmin) return true;
    final r = user.role.toLowerCase().trim();
    if (r == 'admin' || r == 'super_admin') return true;
    if (_activeAdminId != null && _activeAdminId == user.id) return true;
    if (widget.clan.adminId != null && widget.clan.adminId == user.id) return true;
    final isMember = _computeIsMember();
    if (isMember && (r == 'clan_admin' || r == 'tharavad_admin' || r == 'elder' || r == 'mooppan')) {
      return true;
    }
    return false;
  }

  @override
  void initState() {
    super.initState();
    winningPhotoUrl = widget.clan.imageUrl;
    _fetchWinningPhoto();
    _subscribeToFeedRealtime();
    _subscribeToClanRealtime();
  }

  void _subscribeToClanRealtime() {
    // Spark Plan Optimization: One-time cached fetch instead of continuous .snapshots()
    _fetchClanDetails();
  }

  Future<void> _fetchClanDetails() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('kurichiyar_clans')
          .doc(widget.clan.id.toString())
          .get(const GetOptions(source: Source.serverAndCache));

      if (snap.exists && mounted) {
        final data = snap.data();
        if (data != null) {
          setState(() {
            _activeAdminId = data['admin_id']?.toString();
            _activeAdminName = data['admin_name']?.toString();
            final img = data['image_url']?.toString() ?? data['profile_image_url']?.toString();
            if (img != null && img.isNotEmpty) {
              winningPhotoUrl = img;
            }
          });
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _feedSubscription?.cancel();
    _clanSubscription?.cancel();
    super.dispose();
  }

  bool _computeIsMember() {
    final user = widget.currentUser ?? MockData().currentUser;
    if (user == null || user.id == 'guest' || user.id.isEmpty) return false;
    if (user.isAdmin) return true;

    if (user.motherClanId == widget.clan.id ||
        user.fatherClanId == widget.clan.id ||
        user.tharavaduId == widget.clan.id) {
      return true;
    }

    final cName = widget.clan.name.trim().toLowerCase();
    final cNameMl = widget.clan.nameMl.trim().toLowerCase();
    final userTharavadu =
        (user.motherTharavadu ??
                user.mothersTarawad ??
                user.fatherTharavadu ??
                '')
            .trim()
            .toLowerCase();

    return cName.isNotEmpty &&
        (userTharavadu == cName || userTharavadu == cNameMl);
  }

  Future<void> _fetchWinningPhoto() async {
    // Visibility Requirement: Dynamic Tharavadu DP is visible ONLY to members of that specific Tharavadu
    final bool isMember = _computeIsMember();
    if (!isMember) {
      if (mounted) {
        setState(() {
          winningPhotoUrl = null;
          _isTrending = false;
        });
      }
      return;
    }

    try {
      final snap = await FirebaseFirestore.instance
          .collection('tharavadu_posts')
          .where('clan_id', isEqualTo: widget.clan.id)
          .limit(20)
          .get(const GetOptions(source: Source.serverAndCache));

      final posts = snap.docs.map((d) => d.data()).where((data) {
        final mediaUrl = data['media_url']?.toString() ?? '';
        final isVideo = data['is_video'] == true || data['media_type'] == 'video';
        return mediaUrl.isNotEmpty && !isVideo;
      }).toList();

      posts.sort((a, b) {
        final aLikes = (a['likes_count'] ?? a['likes']) as int? ?? 0;
        final bLikes = (b['likes_count'] ?? b['likes']) as int? ?? 0;
        return bLikes.compareTo(aLikes);
      });

      if (mounted) {
        if (posts.isNotEmpty) {
          final top = posts.first;
          final topUrl = top['media_url']?.toString();
          if (topUrl != null && topUrl.isNotEmpty) {
            setState(() {
              winningPhotoUrl = topUrl;
              _isTrending =
                  ((top['likes_count'] ?? top['likes']) as int? ?? 0) > 0;
            });
            return;
          }
        }
        setState(() {
          winningPhotoUrl = widget.clan.imageUrl;
          _isTrending = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching winning photo: $e');
    }
  }

  void _subscribeToFeedRealtime() {
    // Spark Plan Optimization: Realtime stream removed. Photo is fetched on entry.
  }

  bool get _canEditGroupPhoto {
    final me = widget.currentUser ?? MockData().currentUser;
    if (me == null) return false;
    if (me.isAdmin || me.role == 'admin' || me.role == 'super_admin' || me.role == 'agent') {
      return true;
    }
    final isMember = _computeIsMember();
    final isTharavaduAdmin = me.role == 'tharavadu_admin' ||
        me.rawProfileData?['is_group_admin'] == true ||
        me.rawProfileData?['is_admin'] == true;
    return isMember && isTharavaduAdmin;
  }

  Future<void> _showEditClanDialog(BuildContext context) async {
    final isMl = Localizations.localeOf(context).languageCode.toLowerCase() == 'ml';

    if (!_canEditGroupPhoto) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isMl
                ? 'തറവാടിന്റെ പ്രധാന ഫോട്ടോ മാറ്റാൻ അഡ്മിന് മാത്രമാണ് അനുമതിയുള്ളത്.'
                : 'Only Admin / Tharavadu Admin is authorized to update the group photo.',
          ),
          backgroundColor: Colors.red.shade800,
        ),
      );
      return;
    }

    final imageCtrl = TextEditingController(
      text: winningPhotoUrl ?? widget.clan.imageUrl ?? '',
    );
    final formKey = GlobalKey<FormState>();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.edit, color: Color(0xFF000080)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isMl ? 'തറവാട് കവർ ഫോട്ടോ ക്രമീകരണം' : 'Edit Clan / Tharavadu Photo',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Read-Only Locked Tharavadu Name Header
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.amber.shade300),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.lock, size: 16, color: Color(0xFF5C3E00)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.clan.displayName,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF5C3E00),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: imageCtrl,
                  decoration: InputDecoration(
                    labelText: isMl ? 'ഫോട്ടോ / കവർ ഇമേജ് ലിങ്ക് (URL)' : 'Photo / Cover Image URL',
                    border: const OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(isMl ? 'റദ്ദാക്കുക' : 'Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF000080),
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              if (formKey.currentState?.validate() ?? false) {
                final newImg = imageCtrl.text.trim();
                final cleanEmail = ProfileEmailLookupHelper.normalizeEmail(
                  FirebaseAuth.instance.currentUser?.email ?? (widget.currentUser ?? MockData().currentUser)?.email,
                );
                final activeUid = FirebaseAuth.instance.currentUser?.uid ?? (widget.currentUser ?? MockData().currentUser)?.id ?? '';

                try {
                  await FirebaseFirestore.instance
                      .collection('kurichiyar_clans')
                      .doc('${widget.clan.id}')
                      .set({
                        if (newImg.isNotEmpty) 'image_url': newImg,
                        'updated_by': cleanEmail.isNotEmpty ? cleanEmail : activeUid,
                        'updatedBy': cleanEmail.isNotEmpty ? cleanEmail : activeUid,
                        'updated_at': FieldValue.serverTimestamp(),
                        'updatedAt': DateTime.now().toIso8601String(),
                      }, SetOptions(merge: true));
                  if (mounted && newImg.isNotEmpty) {
                    setState(() => winningPhotoUrl = newImg);
                  }
                  widget.onUploadSuccess?.call();
                } catch (e) {
                  debugPrint('Error updating clan: $e');
                }
                if (ctx.mounted) Navigator.pop(ctx);
              }
            },
            child: Text(isMl ? 'മാറ്റങ്ങൾ സേവ് ചെയ്യുക' : 'Save Changes'),
          ),
        ],
      ),
    );
  }

  Future<void> _updateTharavaduProfilePicture() async {
    if (!_isTharavaduAdmin) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('തറവാട് അഡ്മിന് മാത്രമേ പ്രൊഫൈൽ ചിത്രം മാറ്റാൻ അനുവാദമുള്ളൂ.'),
          backgroundColor: Colors.deepOrange,
        ),
      );
      return;
    }

    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'തറവാട് പ്രൊഫൈൽ ചിത്രം മാറ്റുക (Change DP)',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF000080),
                ),
              ),
              const SizedBox(height: 12),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFEFF6FF),
                  child: Icon(Icons.camera_alt, color: Color(0xFF000080)),
                ),
                title: const Text('ക്യാമറ വഴി ചിത്രം എടുക്കുക (Take Photo)'),
                onTap: () => Navigator.pop(ctx, ImageSource.camera),
              ),
              ListTile(
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFF0FDF4),
                  child: Icon(Icons.photo_library, color: Color(0xFF16A34A)),
                ),
                title: const Text('ഗാലറിയിൽ നിന്ന് തിരഞ്ഞെടുക്കുക (Choose from Gallery)'),
                onTap: () => Navigator.pop(ctx, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return;

    final picked = await picker.pickImage(source: source, imageQuality: 85);
    if (picked == null) return;

    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            SizedBox(
              width: 18,
              height: 18,
              child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
            ),
            SizedBox(width: 12),
            Text('തറവാട് ചിത്രം അപ്‌ലോഡ് ചെയ്യുന്നു... (Uploading DP...)'),
          ],
        ),
        duration: Duration(seconds: 4),
      ),
    );

    try {
      final bytes = await picked.readAsBytes();
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('clan_avatars/${widget.clan.id}_${DateTime.now().millisecondsSinceEpoch}.jpg');

      final uploadTask = await storageRef.putData(
        bytes,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      final downloadUrl = await uploadTask.ref.getDownloadURL();

      final currentUid = widget.currentUser?.id ?? MockData().currentUser?.id ?? '';

      await FirebaseFirestore.instance
          .collection('kurichiyar_clans')
          .doc(widget.clan.id.toString())
          .set({
        'image_url': downloadUrl,
        'profile_image_url': downloadUrl,
        'icon_url': downloadUrl,
        'updated_by_admin_id': currentUid,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));

      if (mounted) {
        setState(() {
          winningPhotoUrl = downloadUrl;
        });
        widget.onClanImageUpdate?.call(downloadUrl);
        widget.onUploadSuccess?.call();

        messenger.showSnackBar(
          const SnackBar(
            content: Text('✅ തറവാട് പ്രൊഫൈൽ ചിത്രം വിജയകരമായി മാറ്റി! (Tharavadu DP updated successfully)'),
            backgroundColor: Color(0xFF006400),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('ചിത്രം മാറ്റുന്നതിൽ പരാജയപ്പെട്ടു: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final displayName = widget.clan.displayName;
    final activeTharavaduPhoto = winningPhotoUrl ?? widget.clan.imageUrl;
    final bool isAdmin = _isTharavaduAdmin;

    return Scaffold(
      backgroundColor: const Color(0xFFECE5DD),
      appBar: AppBar(
        title: Row(
          children: [
            GestureDetector(
              onTap: isAdmin ? _updateTharavaduProfilePicture : null,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    decoration: _isTrending
                        ? BoxDecoration(
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.amberAccent.withValues(alpha: 0.8),
                                blurRadius: 10,
                                spreadRadius: 2,
                              ),
                            ],
                          )
                        : null,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 500),
                      child: CircleAvatar(
                        key: ValueKey(activeTharavaduPhoto),
                        radius: 20,
                        backgroundColor: Colors.amber.shade100,
                        backgroundImage:
                            activeTharavaduPhoto != null &&
                                activeTharavaduPhoto.isNotEmpty
                            ? NetworkImage(activeTharavaduPhoto)
                            : null,
                        child:
                            (activeTharavaduPhoto == null ||
                                activeTharavaduPhoto.isEmpty)
                            ? Text(
                                displayName.isNotEmpty ? displayName[0] : 'ത',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: Colors.brown,
                                  fontSize: 16,
                                ),
                              )
                            : null,
                      ),
                    ),
                  ),
                  if (isAdmin)
                    Positioned(
                      right: -3,
                      bottom: -3,
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: const Color(0xFF000080),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: const Icon(
                          Icons.camera_alt,
                          color: Colors.white,
                          size: 10,
                        ),
                      ),
                    )
                  else if (_isTrending)
                    Positioned(
                      right: -2,
                      bottom: -2,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: const BoxDecoration(
                          color: Colors.amber,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.star,
                          color: Colors.white,
                          size: 11,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    displayName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    _activeAdminName != null && _activeAdminName!.isNotEmpty
                        ? 'അഡ്മിൻ: $_activeAdminName • ${widget.clan.groupName}'
                        : '${widget.clan.groupName} Moiety • Tharavadu Feed',
                    style: const TextStyle(fontSize: 10, color: Colors.white70),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          if (isAdmin) ...[
            IconButton(
              icon: const Icon(Icons.add_a_photo_outlined, size: 22),
              tooltip: 'തറവാട് പ്രൊഫൈൽ ചിത്രം മാറ്റുക (Change DP)',
              onPressed: _updateTharavaduProfilePicture,
            ),
            IconButton(
              icon: const Icon(Icons.edit_note_rounded, size: 24),
              tooltip: 'Edit Tharavadu Info',
              onPressed: () => _showEditClanDialog(context),
            ),
          ],
        ],
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
      ),
      body: TharavaduChatFeed(
        clan: widget.clan,
        currentUser: widget.currentUser ?? MockData().currentUser,
        onUploadSuccess: widget.onUploadSuccess,
        onClanImageUpdate: (url) {
          setState(() {
            winningPhotoUrl = url;
          });
        },
      ),
    );
  }
}
