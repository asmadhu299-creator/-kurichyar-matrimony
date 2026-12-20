import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/services/support_contact_service.dart';
import '../../../core/utils/youtube_url_helper.dart';

/// Responsive, overflow-free YouTube video preview card shown on the
/// Verification / Waiting Screen when configured by Admin in app config.
/// Collapses cleanly (`SizedBox.shrink()`) when no valid YouTube link is set.
class WaitingYoutubeVideoCard extends StatefulWidget {
  final String? explicitYoutubeUrl;
  final EdgeInsetsGeometry padding;
  final Future<bool> Function(Uri uri)? onLaunchOverride;

  const WaitingYoutubeVideoCard({
    super.key,
    this.explicitYoutubeUrl,
    this.padding = const EdgeInsets.only(top: 16),
    this.onLaunchOverride,
  });

  @override
  State<WaitingYoutubeVideoCard> createState() =>
      _WaitingYoutubeVideoCardState();
}

class _WaitingYoutubeVideoCardState extends State<WaitingYoutubeVideoCard> {
  @override
  void initState() {
    super.initState();
    if (widget.explicitYoutubeUrl == null && Firebase.apps.isNotEmpty) {
      SupportContactService.instance.startListening();
      if (SupportContactService.instance.waitingYoutubeUrl.isEmpty) {
        unawaited(
          SupportContactService.instance.fetchLatest(serverFirst: false),
        );
      }
    }
  }

  Future<void> _openVideo(BuildContext context, String watchUrl) async {
    final uri = Uri.tryParse(watchUrl);
    if (uri == null) return;
    try {
      if (widget.onLaunchOverride != null) {
        await widget.onLaunchOverride!(uri);
        return;
      }
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('YouTube വീഡിയോ തുറക്കാൻ സാധിച്ചില്ല.'),
          ),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('YouTube വീഡിയോ തുറക്കാൻ സാധിച്ചില്ല.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SupportContactService.instance,
      builder: (context, _) {
        final rawUrl = widget.explicitYoutubeUrl ??
            SupportContactService.instance.waitingYoutubeUrl;
        final videoId = YouTubeUrlHelper.extractVideoId(rawUrl);
        final watchUrl = YouTubeUrlHelper.normalizeWatchUrl(rawUrl);
        final thumbUrl = YouTubeUrlHelper.thumbnailUrl(rawUrl);

        if (videoId == null || watchUrl == null || thumbUrl == null) {
          return const SizedBox.shrink();
        }

        return Padding(
          key: const ValueKey('waiting_youtube_video_card'),
          padding: widget.padding,
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.04),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.play_circle_filled_rounded,
                          color: Color(0xFFDC2626),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'അക്കൗണ്ട് പരിശോധന ഗൈഡ് (Video Guide)',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              'അഡ്മിൻ നൽകിയ വീഡിയോ വിവരങ്ങൾ കാണുക',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                InkWell(
                  key: const ValueKey('waiting_youtube_thumbnail_tap'),
                  onTap: () => _openVideo(context, watchUrl),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.network(
                              thumbUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                decoration: const BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      Color(0xFF1E293B),
                                      Color(0xFF0F172A),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                ),
                                child: const Center(
                                  child: Icon(
                                    Icons.ondemand_video_rounded,
                                    size: 40,
                                    color: Colors.white70,
                                  ),
                                ),
                              ),
                            ),
                            Container(
                              color: Colors.black.withValues(alpha: 0.25),
                            ),
                            Center(
                              child: Container(
                                width: 52,
                                height: 38,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDC2626),
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(
                                        alpha: 0.35,
                                      ),
                                      blurRadius: 8,
                                    ),
                                  ],
                                ),
                                child: const Icon(
                                  Icons.play_arrow_rounded,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.videocam_outlined,
                            size: 15,
                            color: Color(0xFF475569),
                          ),
                          SizedBox(width: 4),
                          Text(
                            'YouTube Video',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF475569),
                            ),
                          ),
                        ],
                      ),
                      ElevatedButton.icon(
                        key: const ValueKey('waiting_youtube_watch_button'),
                        onPressed: () => _openVideo(context, watchUrl),
                        icon: const Icon(Icons.open_in_new_rounded, size: 15),
                        label: const Text('വീഡിയോ കാണുക'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFDC2626),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          textStyle: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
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
      },
    );
  }
}
