import 'dart:io';
import 'package:flutter/material.dart';
import 'package:video_trimmer/video_trimmer.dart';
import 'package:audioplayers/audioplayers.dart' hide Source;

/// വീഡിയോ എഡിറ്റിംഗും ട്രിമ്മിംഗും ബാക്ക്ഗ്രൗണ്ട് മ്യൂസിക്കും നൽകുന്ന പ്രധാന സ്ക്രീൻ
class VideoEditingScreen extends StatefulWidget {
  final File? videoFile;
  final File? file;
  final Function(File editedFile)? onSave; // സേവ് ചെയ്യുമ്പോൾ ഡാറ്റ പാസ് ചെയ്യാൻ
  final Function(File editedFile)? onSend; // സെൻഡ് ചെയ്യുമ്പോൾ ഡാറ്റ പാസ് ചെയ്യാൻ
  final Duration maxDuration;

  const VideoEditingScreen({
    super.key,
    this.videoFile,
    this.file,
    this.onSave,
    this.onSend,
    this.maxDuration = const Duration(seconds: 30),
  }) : assert(videoFile != null || file != null, 'Either videoFile or file must be provided');

  File get resolvedFile => (videoFile ?? file)!;

  @override
  State<VideoEditingScreen> createState() => _VideoEditingScreenState();
}

// ബാക്ക്‌വേർഡ് കോംപാറ്റിബിലിറ്റിക്കായി TrimmerView, VideoTrimmerScreen അപരനാമങ്ങൾ
typedef TrimmerView = VideoEditingScreen;
typedef VideoTrimmerScreen = VideoEditingScreen;

class _VideoEditingScreenState extends State<VideoEditingScreen> {
  final Trimmer _trimmer = Trimmer();
  final AudioPlayer _audioPlayer = AudioPlayer();

  double _startValue = 0.0;
  double _endValue = 0.0;
  bool _isPlaying = false;
  bool _progressVisibility = false;
  bool _showTrimmer = true;

  // തിരഞ്ഞെടുത്ത ബാക്ക്ഗ്രൗണ്ട് മ്യൂസിക് വിവരങ്ങൾ
  Map<String, String>? _selectedSong;
  bool _isAudioPlaying = false;
  String? _previewingSongId;

  // മലയാളം ട്രെൻഡിങ് മ്യൂസിക് ലിസ്റ്റ്
  final List<Map<String, String>> _trendingSongs = [
    {
      'id': '1',
      'title': 'തനത് തമ്പുരു ബി.ജി.എം',
      'category': 'പരമ്പര്യം',
      'asset': 'sounds/traditional_tampura_bgm.wav',
      'duration': '0:30',
    },
    {
      'id': '2',
      'title': 'മംഗല്യ മനോഹരി (വിവാഹ നാദം)',
      'category': 'വിവാഹം',
      'asset': 'audio/match_success_ml.mp3',
      'duration': '0:25',
    },
    {
      'id': '3',
      'title': 'നാടൻ വള്ളപ്പാട്ട് & കൈകൊട്ടിക്കളി',
      'category': 'നാടൻപാട്ട്',
      'asset': 'sounds/match_celebration.mp3',
      'duration': '0:28',
    },
    {
      'id': '4',
      'title': 'കുറിച്ച്യ തറവാട് ഉത്സവാഘോഷം',
      'category': 'ആഘോഷം',
      'asset': 'sounds/match_found.mp3',
      'duration': '0:30',
    },
    {
      'id': '5',
      'title': 'മണിമുഴക്കം & ശുഭനാദം',
      'category': 'ക്ഷേത്രവാദ്യം',
      'asset': 'audio/new_match_audio.mp3',
      'duration': '0:22',
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadVideo();

    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _isAudioPlaying = false;
          _previewingSongId = null;
        });
      }
    });
  }

  void _loadVideo() {
    _trimmer.loadVideo(videoFile: widget.resolvedFile);
  }

  // കട്ട് ചെയ്ത വീഡിയോ സേവ് ചെയ്ത് ചാറ്റിലേക്ക് അയക്കുന്നു
  Future<void> _saveVideo() async {
    if (_progressVisibility) return;

    setState(() {
      _progressVisibility = true;
    });

    try {
      await _trimmer.saveTrimmedVideo(
        startValue: _startValue,
        endValue: _endValue,
        onSave: (outputPath) {
          if (!mounted) return;
          setState(() {
            _progressVisibility = false;
          });

          if (outputPath != null && outputPath.isNotEmpty) {
            final editedFile = File(outputPath);

            // 1. എഡിറ്റ് ചെയ്ത വീഡിയോ കോൾബാക്ക് വഴി തിരികെ അയക്കുന്നു
            (widget.onSend ?? widget.onSave)?.call(editedFile);

            // 2. എഡിറ്റിംഗ് പേജ് ക്ലോസ് ചെയ്ത് ചാറ്റ് സ്ക്രീനിലേക്ക് തിരികെ പോകുന്നു
            Navigator.pop(context, editedFile);
          } else {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('വീഡിയോ കട്ട് ചെയ്യുന്നതിൽ പരാജയപ്പെട്ടു.'),
                backgroundColor: Colors.red,
              ),
            );
          }
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _progressVisibility = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('എറർ സംഭവിച്ചു: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  // പാട്ട് പ്ലേ ചെയ്തു കേൾപ്പിക്കാനുള്ള പ്രിവ്യൂ ഫംഗ്ഷൻ
  Future<void> _togglePlaySongPreview(Map<String, String> song) async {
    if (_previewingSongId == song['id'] && _isAudioPlaying) {
      await _audioPlayer.pause();
      setState(() {
        _isAudioPlaying = false;
      });
    } else {
      await _audioPlayer.stop();
      try {
        await _audioPlayer.play(AssetSource(song['asset']!));
        setState(() {
          _previewingSongId = song['id'];
          _isAudioPlaying = true;
        });
      } catch (e) {
        debugPrint('Error playing preview audio: $e');
      }
    }
  }

  // മലയാളം ട്രെൻഡിങ് മ്യൂസിക് ലൈബ്രറി ബോട്ടം ഷീറ്റ്
  void _showTrendingMusicSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.music_note_rounded, color: Color(0xFF000080), size: 24),
                          SizedBox(width: 8),
                          Text(
                            'മലയാളം ട്രെൻഡിങ് പാട്ടുകൾ',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF000080),
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _audioPlayer.stop();
                          Navigator.pop(ctx);
                        },
                      ),
                    ],
                  ),
                  const Divider(),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _trendingSongs.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final song = _trendingSongs[index];
                        final isPreviewing =
                            _previewingSongId == song['id'] && _isAudioPlaying;
                        final isSelected = _selectedSong?['id'] == song['id'];

                        return ListTile(
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          leading: IconButton(
                            icon: Icon(
                              isPreviewing
                                  ? Icons.pause_circle_filled_rounded
                                  : Icons.play_circle_fill_rounded,
                              size: 38,
                              color: const Color(0xFF000080),
                            ),
                            onPressed: () async {
                              await _togglePlaySongPreview(song);
                              setSheetState(() {});
                              setState(() {});
                            },
                          ),
                          title: Text(
                            song['title']!,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 14,
                            ),
                          ),
                          subtitle: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.amber.shade100,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  song['category']!,
                                  style: TextStyle(fontSize: 11, color: Colors.brown.shade800),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(song['duration']!, style: const TextStyle(fontSize: 12, color: Colors.grey)),
                            ],
                          ),
                          trailing: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: isSelected ? Colors.green : const Color(0xFF000080),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                            onPressed: () {
                              _audioPlayer.stop();
                              setState(() {
                                _selectedSong = song;
                                _isAudioPlaying = false;
                                _previewingSongId = null;
                              });
                              Navigator.pop(ctx);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('\'${song['title']}\' പശ്ചാത്തല സംഗീതമായി തിരഞ്ഞെടുത്തു.'),
                                  backgroundColor: const Color(0xFF000080),
                                  duration: const Duration(seconds: 2),
                                ),
                              );
                            },
                            child: Text(isSelected ? 'തിരഞ്ഞെടുത്തു' : 'ചേർക്കുക'),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  void dispose() {
    _audioPlayer.stop();
    _audioPlayer.dispose();
    _trimmer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('വീഡിയോ എഡിറ്റിംഗ് & മ്യൂസിക്'),
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
        actions: [
          // സേവ് / ഡൺ (✓) ബട്ടൺ
          if (_progressVisibility)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.0),
              child: Center(
                child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                ),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.check, size: 28),
              tooltip: 'സേവ് & സെൻഡ് ചെയ്യുക',
              onPressed: _saveVideo,
            ),
        ],
      ),
      body: Column(
        children: [
          // പ്രോസസ്സിംഗ് ഇൻഡിക്കേറ്റർ
          if (_progressVisibility) ...[
            const LinearProgressIndicator(
              backgroundColor: Colors.white24,
              valueColor: AlwaysStoppedAnimation<Color>(Colors.amber),
            ),
            const Padding(
              padding: EdgeInsets.all(8.0),
              child: Text(
                'വീഡിയോ പ്രോസസ്സ് ചെയ്യുന്നു... ദയവായി കാത്തിരിക്കുക',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ),
          ],

          // തിരഞ്ഞെടുത്ത പശ്ചാത്തല സംഗീത ബാഡ്ജ് (Selected song chip)
          if (_selectedSong != null)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFF000080),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.amber, width: 1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.music_note, color: Colors.amber, size: 18),
                  const SizedBox(width: 6),
                  Text(
                    '🎵 ${_selectedSong!['title']}',
                    style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedSong = null;
                      });
                    },
                    child: const Icon(Icons.close, color: Colors.white70, size: 16),
                  ),
                ],
              ),
            ),

          // വീഡിയോ പ്രിവ്യൂ കാണിക്കുന്ന സ്ഥലം
          Expanded(
            child: Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: VideoViewer(trimmer: _trimmer),
              ),
            ),
          ),

          // വീഡിയോ പ്ലേ / പോസ് ബട്ടൺ
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: IconButton(
              icon: Icon(
                _isPlaying ? Icons.pause_circle_filled : Icons.play_circle_filled,
                size: 52.0,
                color: Colors.white,
              ),
              onPressed: () async {
                bool playbackState = await _trimmer.videoPlaybackControl(
                  startValue: _startValue,
                  endValue: _endValue,
                );
                setState(() => _isPlaying = playbackState);
              },
            ),
          ),

          // വീഡിയോ കട്ട് ചെയ്യാനുള്ള ടൈംലൈൻ ട്രിമ്മർ (ടോഗിൾ ചെയ്യാം)
          if (_showTrimmer)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              child: Column(
                children: [
                  TrimViewer(
                    trimmer: _trimmer,
                    viewerHeight: 50.0,
                    viewerWidth: MediaQuery.of(context).size.width * 0.92,
                    maxVideoLength: widget.maxDuration,
                    onChangeStart: (value) => _startValue = value,
                    onChangeEnd: (value) => _endValue = value,
                    onChangePlaybackState: (value) =>
                        setState(() => _isPlaying = value),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'തുടക്കം: ${(_startValue / 1000).toStringAsFixed(1)}s',
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                      const Text(
                        '(പരമാവധി 30 സെക്കൻഡ്)',
                        style: TextStyle(color: Colors.amber, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        'ഒടുക്കം: ${(_endValue / 1000).toStringAsFixed(1)}s',
                        style: const TextStyle(color: Colors.white70, fontSize: 11),
                      ),
                    ],
                  ),
                ],
              ),
            ),

          // താഴെ മലയാളം ട്രെൻഡിങ് മ്യൂസിക് ലൈബ്രറി / ട്രിമ്മിംഗ് ടൂളുകൾ
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            color: Colors.white,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                // മലയാളം ട്രെൻഡിങ് സോങ്സ് ലിസ്റ്റ് ഓപ്പൺ ചെയ്യാൻ
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF000080),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: _showTrendingMusicSheet,
                  icon: const Icon(Icons.music_note),
                  label: const Text('ട്രെൻഡിങ് പാട്ടുകൾ'),
                ),

                // വീഡിയോ കട്ട് ചെയ്യാനുള്ള ട്രിമ്മർ ഓപ്പൺ / ക്ലോസ് ചെയ്യാൻ
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF000080),
                    side: const BorderSide(color: Color(0xFF000080)),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  onPressed: () {
                    setState(() {
                      _showTrimmer = !_showTrimmer;
                    });
                  },
                  icon: Icon(_showTrimmer ? Icons.visibility_off : Icons.cut),
                  label: Text(_showTrimmer ? 'ഹൈഡ് ട്രിമ്മർ' : 'ട്രിം ചെയ്യുക'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
