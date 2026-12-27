import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:audioplayers/audioplayers.dart';
import 'kurichiyar_matrimony_app.dart';

class GlobalPopupInterceptor extends StatefulWidget {
  final Widget child;

  const GlobalPopupInterceptor({super.key, required this.child});

  @override
  State<GlobalPopupInterceptor> createState() => _GlobalPopupInterceptorState();
}

class _GlobalPopupInterceptorState extends State<GlobalPopupInterceptor> {
  StreamSubscription? _announcementSubscription;
  final Set<String> _presentedIds = <String>{};

  @override
  void initState() {
    super.initState();
    _checkActiveAnnouncements();
    _listenToRealtimeAnnouncements();
  }

  @override
  void dispose() {
    _announcementSubscription?.cancel();
    super.dispose();
  }

  DateTime _parseDateTime(dynamic val) {
    if (val is Timestamp) return val.toDate();
    if (val is DateTime) return val;
    if (val != null) {
      final parsed = DateTime.tryParse(val.toString());
      if (parsed != null) return parsed;
    }
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  Future<void> _checkActiveAnnouncements() async {
    try {
      final snap = await FirebaseFirestore.instance
          .collection('admin_popups')
          .limit(20)
          .get();

      final activeDocs = snap.docs
          .map((d) {
            final data = Map<String, dynamic>.from(d.data());
            data['id'] = d.id;
            return data;
          })
          .where((d) => d['is_active'] == true || d['is_active']?.toString().toLowerCase() == 'true')
          .toList();

      activeDocs.sort((a, b) => _parseDateTime(b['created_at']).compareTo(_parseDateTime(a['created_at'])));

      if (activeDocs.isNotEmpty) {
        _processAnnouncement(activeDocs.first);
      }
    } catch (e) {
      debugPrint('Error fetching announcements: $e');
    }
  }

  void _listenToRealtimeAnnouncements() {
    try {
      _announcementSubscription?.cancel();
      _announcementSubscription = FirebaseFirestore.instance
          .collection('admin_popups')
          .limit(20)
          .snapshots()
          .listen((snapshot) {
        final activeDocs = snapshot.docs
            .map((d) {
              final data = Map<String, dynamic>.from(d.data());
              data['id'] = d.id;
              return data;
            })
            .where((d) => d['is_active'] == true || d['is_active']?.toString().toLowerCase() == 'true')
            .toList();

        activeDocs.sort((a, b) => _parseDateTime(b['created_at']).compareTo(_parseDateTime(a['created_at'])));

        if (activeDocs.isNotEmpty) {
          _processAnnouncement(activeDocs.first);
        }
      }, onError: (err) {
        debugPrint('[GlobalPopupInterceptor] Announcement stream error: $err');
      });
    } catch (_) {}
  }

  Future<void> _processAnnouncement(Map<String, dynamic> record) async {
    final prefs = await SharedPreferences.getInstance();
    final dismissedIds = prefs.getStringList('dismissed_popups') ?? [];

    final id = record['id'].toString();
    if (dismissedIds.contains(id) || _presentedIds.contains(id)) return;
    _presentedIds.add(id);

    final targetAudience = record['target_audience']?.toString() ?? 'all';
    final user = FirebaseAuth.instance.currentUser;
    final isLoggedIn = user != null;

    if (targetAudience == 'registered' && !isLoggedIn) return;
    if (targetAudience == 'guest' && isLoggedIn) return;

    if (!mounted) return;
    _showAnnouncementPopup(record, id, prefs, dismissedIds);
  }

  void _showAnnouncementPopup(
    Map<String, dynamic> record,
    String id,
    SharedPreferences prefs,
    List<String> dismissedIds,
  ) {
    final navContext = appNavigatorKey.currentContext ??
        (Navigator.maybeOf(context) != null ? context : null);

    if (navContext == null || Navigator.maybeOf(navContext) == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final retryContext = appNavigatorKey.currentContext ??
            (Navigator.maybeOf(context) != null ? context : null);
        if (retryContext != null && Navigator.maybeOf(retryContext) != null) {
          _showAnnouncementPopup(record, id, prefs, dismissedIds);
        }
      });
      return;
    }

    showGeneralDialog(
      context: navContext,
      barrierDismissible: true,
      barrierLabel: "Announcement",
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (dialogContext, anim1, anim2) {
        return AnnouncementModal(
          title: record['title']?.toString() ?? 'Announcement',
          message: record['message']?.toString(),
          imageUrl: record['image_url']?.toString(),
          audioUrl: record['audio_url']?.toString(),
          onDismiss: () {
            dismissedIds.add(id);
            prefs.setStringList('dismissed_popups', dismissedIds);
            Navigator.of(dialogContext).pop();
          },
        );
      },
      transitionBuilder: (dialogContext, anim1, anim2, child) {
        return Transform.scale(
          scale: anim1.value,
          child: Opacity(opacity: anim1.value, child: child),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return widget.child;
  }
}

class AnnouncementModal extends StatefulWidget {
  final String title;
  final String? message;
  final String? imageUrl;
  final String? audioUrl;
  final VoidCallback onDismiss;

  const AnnouncementModal({
    super.key,
    required this.title,
    this.message,
    this.imageUrl,
    this.audioUrl,
    required this.onDismiss,
  });

  @override
  State<AnnouncementModal> createState() => _AnnouncementModalState();
}

class _AnnouncementModalState extends State<AnnouncementModal> {
  AudioPlayer? _audioPlayer;
  bool _isPlaying = false;
  Duration _duration = Duration.zero;
  Duration _position = Duration.zero;
  StreamSubscription? _durationSub;
  StreamSubscription? _positionSub;
  StreamSubscription? _playerCompleteSub;

  @override
  void initState() {
    super.initState();
    if (widget.audioUrl != null && widget.audioUrl!.isNotEmpty) {
      _audioPlayer = AudioPlayer();
      _audioPlayer!.setSourceUrl(widget.audioUrl!);

      _durationSub = _audioPlayer!.onDurationChanged.listen((d) {
        if (mounted) setState(() => _duration = d);
      });
      _positionSub = _audioPlayer!.onPositionChanged.listen((p) {
        if (mounted) setState(() => _position = p);
      });
      _playerCompleteSub = _audioPlayer!.onPlayerComplete.listen((_) {
        if (mounted) {
          setState(() {
            _isPlaying = false;
            _position = Duration.zero;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _durationSub?.cancel();
    _positionSub?.cancel();
    _playerCompleteSub?.cancel();
    _audioPlayer?.dispose();
    super.dispose();
  }

  void _togglePlayPause() async {
    if (_audioPlayer == null) return;
    if (_isPlaying) {
      await _audioPlayer!.pause();
    } else {
      await _audioPlayer!.resume();
    }
    if (mounted) {
      setState(() => _isPlaying = !_isPlaying);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (widget.imageUrl != null && widget.imageUrl!.isNotEmpty)
              Image.network(
                widget.imageUrl!,
                width: double.infinity,
                height: 200,
                fit: BoxFit.cover,
                errorBuilder: (context, error, stackTrace) =>
                    const SizedBox.shrink(),
              )
            else
              Container(
                width: double.infinity,
                height: 80,
                color: const Color(0xFF000080),
                child: const Icon(
                  Icons.campaign,
                  color: Colors.white,
                  size: 40,
                ),
              ),

            Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                children: [
                  Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF000080),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),

                  if (widget.message != null && widget.message!.isNotEmpty)
                    Text(
                      widget.message!,
                      style: const TextStyle(
                        fontSize: 16,
                        color: Colors.black87,
                      ),
                      textAlign: TextAlign.center,
                    ),

                  if (widget.audioUrl != null &&
                      widget.audioUrl!.isNotEmpty) ...[
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            icon: Icon(
                              _isPlaying
                                  ? Icons.pause_circle_filled
                                  : Icons.play_circle_filled,
                            ),
                            color: const Color(0xFF000080),
                            iconSize: 36,
                            onPressed: _togglePlayPause,
                          ),
                          Expanded(
                            child: Slider(
                              value: _position.inSeconds.toDouble(),
                              max: _duration.inSeconds.toDouble() > 0
                                  ? _duration.inSeconds.toDouble()
                                  : 1.0,
                              onChanged: (val) {
                                _audioPlayer?.seek(
                                  Duration(seconds: val.toInt()),
                                );
                              },
                              activeColor: const Color(0xFF000080),
                              inactiveColor: Colors.grey.shade300,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: widget.onDismiss,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF000080),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                      child: const Text(
                        'Got it!',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
