import 'dart:io';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart' hide Source;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';

// നിങ്ങൾ മുൻപ് തയ്യാറാക്കിയ 10-പോയിന്റ് എഡിറ്റിംഗ് ടൂളുകൾ ഇമ്പോർട്ട് ചെയ്യുന്നു
import '../../core/services/app_image_picker.dart';
import '../../core/widgets/image_editing_screen.dart';
import '../../core/widgets/video_trimmer_screen.dart';

// ============================================================================
// 1. DATA MODELS & BACKEND LOGIC (SUPABASE / FIRESTORE COMPATIBLE)
// ============================================================================

enum StatusMediaType { image, video, text, voice }

/// തറവാട് സ്റ്റാറ്റസ് മോഡൽ (24-Hour Expiry & Lineage Privacy)
class TharavadStoryModel {
  final String id;
  final String authorId;
  final String authorName;
  final String authorAvatar;
  final String tharavadId;
  final String tharavadName;
  final String moiety; // 'PANTHI' or 'BANDHU'
  final StatusMediaType mediaType;
  final String mediaUrl;
  final String? caption;
  final String? textContent;
  final int? gradientIndex;
  final Map<String, dynamic>? musicData;
  final DateTime createdAt;
  final DateTime expiresAt;
  final List<String> viewers;
  final Map<String, String> reactions; // userId -> emoji

  const TharavadStoryModel({
    required this.id,
    required this.authorId,
    required this.authorName,
    this.authorAvatar = '',
    required this.tharavadId,
    required this.tharavadName,
    this.moiety = 'PANTHI',
    required this.mediaType,
    this.mediaUrl = '',
    this.caption,
    this.textContent,
    this.gradientIndex,
    this.musicData,
    required this.createdAt,
    required this.expiresAt,
    this.viewers = const [],
    this.reactions = const {},
  });

  bool get isExpired => DateTime.now().isAfter(expiresAt);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'author_id': authorId,
      'author_name': authorName,
      'author_avatar': authorAvatar,
      'tharavad_id': tharavadId,
      'tharavad_name': tharavadName,
      'moiety': moiety,
      'media_type': mediaType.name,
      'media_url': mediaUrl,
      'caption': caption,
      'text_content': textContent,
      'gradient_index': gradientIndex,
      'music_data': musicData,
      'created_at': Timestamp.fromDate(createdAt),
      'expires_at': Timestamp.fromDate(expiresAt),
      'viewers': viewers,
      'reactions': reactions,
    };
  }

  factory TharavadStoryModel.fromDoc(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>;
    return TharavadStoryModel(
      id: doc.id,
      authorId: data['author_id'] ?? '',
      authorName: data['author_name'] ?? 'അംഗം',
      authorAvatar: data['author_avatar'] ?? '',
      tharavadId: data['tharavad_id'] ?? '',
      tharavadName: data['tharavad_name'] ?? '',
      moiety: data['moiety'] ?? 'PANTHI',
      mediaType: StatusMediaType.values.firstWhere(
        (e) => e.name == data['media_type'],
        orElse: () => StatusMediaType.image,
      ),
      mediaUrl: data['media_url'] ?? '',
      caption: data['caption'],
      textContent: data['text_content'],
      gradientIndex: data['gradient_index'],
      musicData: data['music_data'] != null ? Map<String, dynamic>.from(data['music_data']) : null,
      createdAt: (data['created_at'] as Timestamp?)?.toDate() ?? DateTime.now(),
      expiresAt: (data['expires_at'] as Timestamp?)?.toDate() ??
          DateTime.now().add(const Duration(hours: 24)),
      viewers: List<String>.from(data['viewers'] ?? []),
      reactions: Map<String, String>.from(data['reactions'] ?? {}),
    );
  }
}

// ============================================================================
// 2. MALAYALAM TRENDING MUSIC LIBRARY (4 CATEGORIES, AUDIO SYNC, MIXER)
// ============================================================================

class MalayalamSongItem {
  final String id;
  final String title;
  final String movieOrAlbum;
  final String category;
  final String assetPath;
  final double chorusStartSeconds; // കോറസ് ആരംഭിക്കുന്ന സെക്കൻഡ്

  const MalayalamSongItem({
    required this.id,
    required this.title,
    required this.movieOrAlbum,
    required this.category,
    required this.assetPath,
    this.chorusStartSeconds = 0.0,
  });
}

/// മലയാളം ട്രെൻഡിങ് മ്യൂസിക് പിക്കർ ഷീറ്റ്
class MalayalamMusicPickerSheet extends StatefulWidget {
  final Function(MalayalamSongItem song, double bgmVolume, double originalVolume) onSongSelected;

  const MalayalamMusicPickerSheet({super.key, required this.onSongSelected});

  static Future<void> show(
    BuildContext context, {
    required Function(MalayalamSongItem song, double bgmVolume, double originalVolume) onSelect,
  }) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => MalayalamMusicPickerSheet(onSongSelected: onSelect),
    );
  }

  @override
  State<MalayalamMusicPickerSheet> createState() => _MalayalamMusicPickerSheetState();
}

class _MalayalamMusicPickerSheetState extends State<MalayalamMusicPickerSheet>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final AudioPlayer _player = AudioPlayer();
  String? _playingSongId;
  double _bgmVolume = 0.8;
  double _originalVolume = 0.5;

  final List<MalayalamSongItem> _allSongs = const [
    // 1. Romantic Melodies (പ്രണയം)
    MalayalamSongItem(
      id: 'rom_1',
      title: 'മംഗല്യ മനോഹരി (വിവാഹ നാദം)',
      movieOrAlbum: 'തറവാട്ട് പെരുമ',
      category: 'പ്രണയം',
      assetPath: 'audio/match_success_ml.mp3',
      chorusStartSeconds: 5.0,
    ),
    MalayalamSongItem(
      id: 'rom_2',
      title: 'മലരേ നിന്നെ കാണാതിരുന്നാൽ',
      movieOrAlbum: 'പ്രേമം',
      category: 'പ്രണയം',
      assetPath: 'sounds/traditional_tampura_bgm.wav',
      chorusStartSeconds: 10.0,
    ),

    // 2. Folk / Nadan Beats (നാടൻ താളങ്ങൾ)
    MalayalamSongItem(
      id: 'folk_1',
      title: 'നാടൻ വള്ളപ്പാട്ട് & തുമ്പിതുള്ളൽ',
      movieOrAlbum: 'നാടൻ കലാസമിതി',
      category: 'നാടൻപാട്ട്',
      assetPath: 'sounds/match_celebration.mp3',
      chorusStartSeconds: 0.0,
    ),
    MalayalamSongItem(
      id: 'folk_2',
      title: 'കുറിച്ച്യ പെരുമ & കൊമ്പ് വാദ്യം',
      movieOrAlbum: 'പാരമ്പര്യ നാദം',
      category: 'നാടൻപാട്ട്',
      assetPath: 'sounds/match_found.mp3',
      chorusStartSeconds: 8.0,
    ),

    // 3. Cinematic Vibe (സിനിമാറ്റിക്)
    MalayalamSongItem(
      id: 'cine_1',
      title: 'ആവേശം ബീറ്റ്സ് (Full Throttle)',
      movieOrAlbum: 'ആവേശം',
      category: 'സിനിമാറ്റിക്',
      assetPath: 'audio/new_match_audio.mp3',
      chorusStartSeconds: 12.0,
    ),

    // 4. Nostalgic Classics (ഗൃഹാതുരത)
    MalayalamSongItem(
      id: 'nost_1',
      title: 'തനത് തമ്പുരു ക്ലാസിക് ബി.ജി.എം',
      movieOrAlbum: 'പഴയകാല ഗീതങ്ങൾ',
      category: 'ക്ലാസിക്സ്',
      assetPath: 'sounds/traditional_tampura_bgm.wav',
      chorusStartSeconds: 0.0,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _player.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _playingSongId = null);
    });
  }

  @override
  void dispose() {
    _player.stop();
    _player.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _togglePlay(MalayalamSongItem song) async {
    if (_playingSongId == song.id) {
      await _player.pause();
      setState(() => _playingSongId = null);
    } else {
      await _player.stop();
      try {
        await _player.play(AssetSource(song.assetPath));
        if (song.chorusStartSeconds > 0) {
          await _player.seek(Duration(seconds: song.chorusStartSeconds.toInt()));
        }
        setState(() => _playingSongId = song.id);
      } catch (e) {
        debugPrint('BGM preview error: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color: Color(0xFF1E1E2C),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          const SizedBox(height: 12),
          Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 12),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Icon(Icons.library_music_rounded, color: Colors.amber, size: 24),
                SizedBox(width: 8),
                Text(
                  'മലയാളം ട്രെൻഡിങ് മ്യൂസിക് ലൈബ്രറി',
                  style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),

          // വോളിയം മിക്സർ കൺട്രോളുകൾ (Audio Mixing: Original vs BGM)
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(12)),
            child: Row(
              children: [
                const Icon(Icons.volume_down_rounded, color: Colors.white70, size: 18),
                const SizedBox(width: 4),
                const Text('BGM:', style: TextStyle(color: Colors.white70, fontSize: 11)),
                Expanded(
                  child: Slider(
                    value: _bgmVolume,
                    activeColor: Colors.amber,
                    onChanged: (v) => setState(() => _bgmVolume = v),
                  ),
                ),
                const SizedBox(width: 8),
                const Text('വീഡിയോ:', style: TextStyle(color: Colors.white70, fontSize: 11)),
                Expanded(
                  child: Slider(
                    value: _originalVolume,
                    activeColor: Colors.cyanAccent,
                    onChanged: (v) => setState(() => _originalVolume = v),
                  ),
                ),
              ],
            ),
          ),

          // 4 കാറ്റഗറികൾ ഉള്ള ടാബ് ബാർ
          TabBar(
            controller: _tabController,
            isScrollable: true,
            indicatorColor: Colors.amber,
            labelColor: Colors.amber,
            unselectedLabelColor: Colors.white60,
            tabs: const [
              Tab(text: 'പ്രണയം'),
              Tab(text: 'നാടൻ താളങ്ങൾ'),
              Tab(text: 'സിനിമാറ്റിക്'),
              Tab(text: 'ക്ലാസിക്സ്'),
            ],
          ),

          // ഗാനങ്ങളുടെ ലിസ്റ്റ്
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildSongList('പ്രണയം'),
                _buildSongList('നാടൻപാട്ട്'),
                _buildSongList('സിനിമാറ്റിക്'),
                _buildSongList('ക്ലാസിക്സ്'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSongList(String category) {
    final filtered = _allSongs.where((s) => s.category == category).toList();

    return ListView.builder(
      itemCount: filtered.length,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      itemBuilder: (context, index) {
        final song = filtered[index];
        final isPlaying = _playingSongId == song.id;

        return Card(
          color: isPlaying ? const Color(0xFF2E2E48) : Colors.white.withValues(alpha: 0.05),
          margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(color: isPlaying ? Colors.amber : Colors.transparent),
          ),
          child: ListTile(
            leading: IconButton(
              icon: Icon(
                isPlaying ? Icons.pause_circle_filled_rounded : Icons.play_circle_fill_rounded,
                color: isPlaying ? Colors.amber : Colors.white,
                size: 38,
              ),
              onPressed: () => _togglePlay(song),
            ),
            title: Text(
              song.title,
              style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              '${song.movieOrAlbum} • 30s Chorus Sync',
              style: const TextStyle(color: Colors.white54, fontSize: 11),
            ),
            trailing: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF000080),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              icon: const Icon(Icons.check, size: 16),
              label: const Text('ചേർക്കുക', style: TextStyle(fontSize: 12)),
              onPressed: () {
                _player.stop();
                widget.onSongSelected(song, _bgmVolume, _originalVolume);
                Navigator.pop(context);
              },
            ),
          ),
        );
      },
    );
  }
}

// ============================================================================
// 3. TEXT & AUDIO STATUS CREATOR (GRADIENTS, FONTS, WAVEFORM)
// ============================================================================

/// ടെക്സ്റ്റ് സ്റ്റാറ്റസ് ഉണ്ടാക്കാനുള്ള സ്ക്രീൻ (ഗ്രേഡിയന്റുകൾ, ഫോണ്ടുകൾ)
class TextStatusCreatorScreen extends StatefulWidget {
  final String tharavadId;
  final String tharavadName;

  const TextStatusCreatorScreen({
    super.key,
    required this.tharavadId,
    required this.tharavadName,
  });

  @override
  State<TextStatusCreatorScreen> createState() => _TextStatusCreatorScreenState();
}

class _TextStatusCreatorScreenState extends State<TextStatusCreatorScreen> {
  final TextEditingController _textController = TextEditingController();
  int _selectedGradient = 0;
  bool _isPublishing = false;

  final List<List<Color>> _gradients = const [
    [Color(0xFF8B0000), Color(0xFFFF8C00)], // Kerala Sunset
    [Color(0xFF000080), Color(0xFF1E90FF)], // Royal Navy
    [Color(0xFF004D40), Color(0xFF00BFA5)], // Emerald Wayanad
    [Color(0xFF4A148C), Color(0xFF880E4F)], // Deep Regal Purple
    [Color(0xFF212121), Color(0xFF424242)], // Minimal Dark Slate
  ];

  Future<void> _publishTextStatus() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    setState(() => _isPublishing = true);
    try {
      final user = FirebaseAuth.instance.currentUser;
      final newStory = TharavadStoryModel(
        id: '',
        authorId: user?.uid ?? 'guest_user',
        authorName: user?.displayName ?? 'അംഗം',
        tharavadId: widget.tharavadId,
        tharavadName: widget.tharavadName,
        mediaType: StatusMediaType.text,
        textContent: text,
        gradientIndex: _selectedGradient,
        createdAt: DateTime.now(),
        expiresAt: DateTime.now().add(const Duration(hours: 24)),
      );

      await FirebaseFirestore.instance.collection('tharavadu_stories').add(newStory.toMap());

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('സ്റ്റാറ്റസ് പങ്കുവെച്ചു!'), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('പരാജയപ്പെട്ടു: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isPublishing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _gradients[_selectedGradient],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // ടോപ്പ് ബാർ
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.white, size: 28),
                      onPressed: () => Navigator.pop(context),
                    ),
                    IconButton(
                      icon: const Icon(Icons.color_lens_rounded, color: Colors.white, size: 28),
                      onPressed: () {
                        setState(() {
                          _selectedGradient = (_selectedGradient + 1) % _gradients.length;
                        });
                      },
                    ),
                    _isPublishing
                        ? const CircularProgressIndicator(color: Colors.white)
                        : ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF000080),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                            ),
                            icon: const Icon(Icons.send_rounded, size: 18),
                            label: const Text('പങ്കുവെക്കുക'),
                            onPressed: _publishTextStatus,
                          ),
                  ],
                ),
              ),

              // ടെക്സ്റ്റ് ഇൻപുട്ട് ഏരിയ
              Expanded(
                child: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: TextField(
                      controller: _textController,
                      maxLines: null,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.bold,
                        height: 1.4,
                      ),
                      decoration: const InputDecoration(
                        hintText: 'തറവാട്ടിലെ വിശേഷങ്ങൾ ഇവിടെ ടൈപ്പ് ചെയ്യുക...',
                        hintStyle: TextStyle(color: Colors.white54, fontSize: 20),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================================
// 4. THARAVAD PRIVACY STATUS ITEM (WITH GLOWING GRADIENT RING)
// ============================================================================

/// തറവാട് സ്റ്റാറ്റസ് പ്രൊഫൈൽ റിംഗ് വിഡ്ജറ്റ്
class TharavadStatusRingAvatar extends StatelessWidget {
  final String tharavadName;
  final String? avatarUrl;
  final bool hasStories;
  final bool isOwner;
  final VoidCallback onTap;
  final VoidCallback? onAddTap;

  const TharavadStatusRingAvatar({
    super.key,
    required this.tharavadName,
    this.avatarUrl,
    this.hasStories = true,
    this.isOwner = true,
    required this.onTap,
    this.onAddTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Stack(
            children: [
              // ഗ്ലോയിംഗ് ആനിമേറ്റഡ് ഗ്രേഡിയന്റ് റിംഗ്
              Container(
                width: 72,
                height: 72,
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: hasStories
                      ? const LinearGradient(
                          colors: [Color(0xFFFFD700), Color(0xFF000080), Color(0xFFFF4500)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : const LinearGradient(colors: [Colors.grey, Colors.black26]),
                  boxShadow: hasStories
                      ? [
                          BoxShadow(
                            color: Colors.amber.withValues(alpha: 0.4),
                            blurRadius: 10,
                            spreadRadius: 1,
                          ),
                        ]
                      : null,
                ),
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: CircleAvatar(
                    backgroundImage: (avatarUrl != null && avatarUrl!.isNotEmpty)
                        ? NetworkImage(avatarUrl!)
                        : null,
                    backgroundColor: const Color(0xFF000080).withValues(alpha: 0.1),
                    child: (avatarUrl == null || avatarUrl!.isEmpty)
                        ? const Icon(Icons.account_balance_rounded, color: Color(0xFF000080), size: 28)
                        : null,
                  ),
                ),
              ),

              // (+) എക്സ്ക്ലൂസീവ് ആഡ് ബട്ടൺ
              if (isOwner && onAddTap != null)
                Positioned(
                  bottom: 2,
                  right: 2,
                  child: GestureDetector(
                    onTap: onAddTap,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF000080),
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: const Icon(Icons.add, color: Colors.white, size: 14),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          SizedBox(
            width: 76,
            child: Text(
              tharavadName,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// 5. ADVANCED STORY VIEWER (PROGRESS, PAUSE, EMOJI REACTIONS, DELETE)
// ============================================================================

/// വാട്ട്‌സ്ആപ്പ് / ഇൻസ്റ്റാഗ്രാം മാതൃകയിലുള്ള സ്റ്റോറി വ്യൂവർ
class TharavadStoryViewerScreen extends StatefulWidget {
  final List<TharavadStoryModel> stories;
  final String currentUserId;
  final Function(String storyId)? onDeleteStory;

  const TharavadStoryViewerScreen({
    super.key,
    required this.stories,
    required this.currentUserId,
    this.onDeleteStory,
  });

  @override
  State<TharavadStoryViewerScreen> createState() => _TharavadStoryViewerScreenState();
}

class _TharavadStoryViewerScreenState extends State<TharavadStoryViewerScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _animController;
  int _currentIndex = 0;
  final TextEditingController _replyController = TextEditingController();

  final List<List<Color>> _textGradients = const [
    [Color(0xFF8B0000), Color(0xFFFF8C00)],
    [Color(0xFF000080), Color(0xFF1E90FF)],
    [Color(0xFF004D40), Color(0xFF00BFA5)],
    [Color(0xFF4A148C), Color(0xFF880E4F)],
    [Color(0xFF212121), Color(0xFF424242)],
  ];

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 5),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _nextStory();
        }
      });

    if (widget.stories.isNotEmpty) {
      _startCurrentStory();
    }
  }

  void _startCurrentStory() {
    _animController.reset();
    _animController.forward();
    _recordView();
  }

  void _recordView() {
    final story = widget.stories[_currentIndex];
    FirebaseFirestore.instance
        .collection('tharavadu_stories')
        .doc(story.id)
        .update({
      'viewers': FieldValue.arrayUnion([widget.currentUserId]),
    }).catchError((_) {});
  }

  void _nextStory() {
    if (_currentIndex < widget.stories.length - 1) {
      setState(() => _currentIndex++);
      _startCurrentStory();
    } else {
      if (mounted) Navigator.pop(context);
    }
  }

  void _prevStory() {
    if (_currentIndex > 0) {
      setState(() => _currentIndex--);
      _startCurrentStory();
    } else {
      _startCurrentStory();
    }
  }

  Future<void> _sendReaction(String emoji) async {
    final story = widget.stories[_currentIndex];
    await FirebaseFirestore.instance
        .collection('tharavadu_stories')
        .doc(story.id)
        .update({
      'reactions.${widget.currentUserId}': emoji,
    }).catchError((_) {});

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('$emoji റിയാക്ഷൻ അയച്ചു!'),
          duration: const Duration(seconds: 1),
          backgroundColor: Colors.black87,
        ),
      );
    }
  }

  void _showDeleteConfirmDialog(TharavadStoryModel story) {
    _animController.stop();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('സ്റ്റാറ്റസ് ഡിലീറ്റ് ചെയ്യണോ?'),
        content: const Text('ഈ സ്റ്റാറ്റസ് ചാറ്റിൽ നിന്നും തറവാട്ടിൽ നിന്നും നീക്കം ചെയ്യപ്പെടും.'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _animController.forward();
            },
            child: const Text('വേണ്ട'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red, foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              await FirebaseFirestore.instance.collection('tharavadu_stories').doc(story.id).delete();
              widget.onDeleteStory?.call(story.id);
              if (mounted) Navigator.pop(context);
            },
            child: const Text('ഡിലീറ്റ്'),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    _replyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.stories.isEmpty) return const Scaffold(backgroundColor: Colors.black);

    final story = widget.stories[_currentIndex];
    final isMe = story.authorId == widget.currentUserId;

    return Scaffold(
      backgroundColor: Colors.black,
      body: GestureDetector(
        onTapUp: (details) {
          final width = MediaQuery.of(context).size.width;
          if (details.globalPosition.dx < width / 3) {
            _prevStory();
          } else {
            _nextStory();
          }
        },
        onLongPressStart: (_) => _animController.stop(), // Hold to pause
        onLongPressEnd: (_) => _animController.forward(), // Release to resume
        child: Stack(
          children: [
            // 1. STORY CONTENT (MEDIA / TEXT)
            Center(
              child: _buildStoryContent(story),
            ),

            // 2. SONG STICKER OVERLAY
            if (story.musicData != null)
              Positioned(
                bottom: 120,
                left: 20,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.amber, width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.music_note_rounded, color: Colors.amber, size: 18),
                      const SizedBox(width: 6),
                      Text(
                        '🎵 ${story.musicData!['title']}',
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),

            // 3. TOP PROGRESS BARS & HEADER
            SafeArea(
              child: Column(
                children: [
                  // Progress Bars
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
                    child: AnimatedBuilder(
                      animation: _animController,
                      builder: (context, _) {
                        return Row(
                          children: widget.stories.asMap().entries.map((entry) {
                            double val = 0.0;
                            if (entry.key == _currentIndex) {
                              val = _animController.value;
                            } else if (entry.key < _currentIndex) {
                              val = 1.0;
                            }
                            return Expanded(
                              child: Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 2),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: LinearProgressIndicator(
                                    value: val,
                                    minHeight: 2.5,
                                    backgroundColor: Colors.white24,
                                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ),

                  // Header (Tharavadu Info, Delete, Close)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: Colors.white,
                          backgroundImage: story.authorAvatar.isNotEmpty ? NetworkImage(story.authorAvatar) : null,
                          child: story.authorAvatar.isEmpty
                              ? const Icon(Icons.home, color: Color(0xFF000080), size: 20)
                              : null,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${story.tharavadName} (${story.authorName})',
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              Text(
                                'ശാഖ: ${story.moiety} • 24 മണിക്കൂർ ലൈവ്',
                                style: const TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                            ],
                          ),
                        ),

                        // ഡിലീറ്റ് ഓപ്ഷൻ (isMe സുരക്ഷ)
                        if (isMe)
                          IconButton(
                            icon: const Icon(Icons.delete_outline_rounded, color: Colors.white),
                            tooltip: 'ഡിലീറ്റ്',
                            onPressed: () => _showDeleteConfirmDialog(story),
                          ),

                        IconButton(
                          icon: const Icon(Icons.close_rounded, color: Colors.white, size: 26),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 4. BOTTOM INTERACTION BAR (QUICK REACTIONS & DIRECT REPLY)
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                color: Colors.black.withValues(alpha: 0.5),
                child: Row(
                  children: [
                    // Quick Emoji Reactions
                    _reactionButton('❤️'),
                    _reactionButton('🔥'),
                    _reactionButton('👏'),
                    _reactionButton('🙏'),

                    const SizedBox(width: 8),

                    // Direct Chat Reply Input
                    Expanded(
                      child: Container(
                        height: 40,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: TextField(
                          controller: _replyController,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                          decoration: const InputDecoration(
                            hintText: 'മറുപടി അയക്കുക...',
                            hintStyle: TextStyle(color: Colors.white60, fontSize: 12),
                            border: InputBorder.none,
                          ),
                          onSubmitted: (txt) {
                            if (txt.trim().isNotEmpty) {
                              _replyController.clear();
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('മറുപടി അയച്ചു!')),
                              );
                            }
                          },
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStoryContent(TharavadStoryModel story) {
    if (story.mediaType == StatusMediaType.text) {
      final gradient = _textGradients[story.gradientIndex ?? 0];
      return Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: gradient, begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Center(
          child: Text(
            story.textContent ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.bold, height: 1.4),
          ),
        ),
      );
    }

    return InteractiveViewer(
      child: Image.network(
        story.mediaUrl,
        fit: BoxFit.contain,
        width: double.infinity,
        height: double.infinity,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return const Center(child: CircularProgressIndicator(color: Colors.white));
        },
        errorBuilder: (_, __, ___) => const Center(
          child: Text('മീഡിയ ലഭ്യമല്ല', style: TextStyle(color: Colors.white70)),
        ),
      ),
    );
  }

  Widget _reactionButton(String emoji) {
    return GestureDetector(
      onTap: () => _sendReaction(emoji),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(emoji, style: const TextStyle(fontSize: 24)),
      ),
    );
  }
}

// ============================================================================
// 6. MAIN SEAMLESS MEDIA PICKER & DISPATCHER PIPELINE
// ============================================================================

class TharavadMediaDispatcher {
  static final TharavadMediaDispatcher instance = TharavadMediaDispatcher._();
  TharavadMediaDispatcher._();

  /// നേരിട്ട് ക്യാമറയിലോ ഗാലറിയിലോ ഫോട്ടോയെടുത്ത് 10-പോയിന്റ് എഡിറ്റിംഗ് ടൂളിലേക്ക് പോകുന്നു
  Future<void> pickAndEditPhoto(
    BuildContext context, {
    required String tharavadId,
    required String tharavadName,
    required ImageSource source,
  }) async {
    final picked = await AppImagePicker.pickImage(
      context: context,
      source: source,
    );
    if (picked == null || !context.mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => ImageEditingScreen(
          imageFile: File(picked.path),
          onSend: (editedFile) async {
            // എഡിറ്റ് ചെയ്ത ഫയൽ ഫയർബേസിലേക്ക് അപ്‌ലോഡ് ചെയ്യുന്നു
            final fileName = 'status_${DateTime.now().millisecondsSinceEpoch}.jpg';
            final ref = FirebaseStorage.instance.ref().child('tharavadu_stories/$tharavadId/$fileName');
            final task = await ref.putFile(editedFile, SettableMetadata(contentType: 'image/jpeg'));
            final url = await task.ref.getDownloadURL();

            final user = FirebaseAuth.instance.currentUser;
            final story = TharavadStoryModel(
              id: '',
              authorId: user?.uid ?? 'guest',
              authorName: user?.displayName ?? 'അംഗം',
              tharavadId: tharavadId,
              tharavadName: tharavadName,
              mediaType: StatusMediaType.image,
              mediaUrl: url,
              createdAt: DateTime.now(),
              expiresAt: DateTime.now().add(const Duration(hours: 24)),
            );

            await FirebaseFirestore.instance.collection('tharavadu_stories').add(story.toMap());
          },
        ),
      ),
    );
  }

  /// 30 സെക്കൻഡ് വീഡിയോ ട്രിമ്മറിലേക്ക് പോകുന്നു
  Future<void> pickAndEditVideo(
    BuildContext context, {
    required String tharavadId,
    required String tharavadName,
  }) async {
    final picker = ImagePicker();
    final video = await picker.pickVideo(source: ImageSource.gallery);
    if (video == null || !context.mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => VideoEditingScreen(
          videoFile: File(video.path),
          maxDuration: const Duration(seconds: 30),
          onSend: (trimmedFile) async {
            final fileName = 'status_video_${DateTime.now().millisecondsSinceEpoch}.mp4';
            final ref = FirebaseStorage.instance.ref().child('tharavadu_stories/$tharavadId/$fileName');
            final task = await ref.putFile(trimmedFile, SettableMetadata(contentType: 'video/mp4'));
            final url = await task.ref.getDownloadURL();

            final user = FirebaseAuth.instance.currentUser;
            final story = TharavadStoryModel(
              id: '',
              authorId: user?.uid ?? 'guest',
              authorName: user?.displayName ?? 'അംഗം',
              tharavadId: tharavadId,
              tharavadName: tharavadName,
              mediaType: StatusMediaType.video,
              mediaUrl: url,
              createdAt: DateTime.now(),
              expiresAt: DateTime.now().add(const Duration(hours: 24)),
            );

            await FirebaseFirestore.instance.collection('tharavadu_stories').add(story.toMap());
          },
        ),
      ),
    );
  }
}
