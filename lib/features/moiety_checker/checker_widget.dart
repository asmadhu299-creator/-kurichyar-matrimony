import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:audioplayers/audioplayers.dart' hide Source;
import 'package:flutter_tts/flutter_tts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import '../../core/models/models.dart';
import '../../core/services/clan_matching_engine.dart';
import '../../core/services/kinship_service.dart';
import '../../core/widgets/voiceover_player.dart';
import '../../core/services/admin_moiety_prompt_service.dart';
import '../../core/services/admin_moiety_audio_cache_service.dart';
import '../../core/services/web_audio_tts_helper.dart';
import 'checker_form_widget.dart';
import 'checker_action_buttons.dart';
import 'moiety_checker_cashfree_paywall_sheet.dart';
import 'moiety_checker_payment_history_sheet.dart';
import '../registration/public_hub_cashfree_paywall_sheet.dart';
import '../../core/services/profile_email_lookup_helper.dart';
import '../../core/services/in_app_plan_sync_service.dart';
import '../../core/utils/app_toast.dart';
import 'widgets/traditional_match_celebration_card.dart';

class CheckerWidget extends StatefulWidget {
  final bool isGuest;
  const CheckerWidget({super.key, this.isGuest = false});

  @override
  State<CheckerWidget> createState() => _CheckerWidgetState();
}

class _CheckerWidgetState extends State<CheckerWidget> {
  bool? _isCompatible;
  MoietyMatchResult? _matchResult;
  bool _isLoading = false;
  String? _dialogue;
  AdminMoietyPrompt? _selectedPrompt;
  bool _isPlayingAudio = false;
  final AudioPlayer _audioPlayer = AudioPlayer();
  final AudioPlayer _bgmPlayer = AudioPlayer();
  final FlutterTts _flutterTts = FlutterTts();

  @override
  void initState() {
    super.initState();
    _audioPlayer.onLog.listen((msg) {
      debugPrint('[CheckerWidget AudioPlayer LOG] $msg');
    });
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() {
          _isPlayingAudio = (state == PlayerState.playing);
        });
      }
    });
    _audioPlayer.onPlayerComplete.listen((_) {
      if (mounted) {
        setState(() {
          _isPlayingAudio = false;
        });
      }
    });
    _flutterTts.setStartHandler(() {
      if (mounted) setState(() => _isPlayingAudio = true);
    });
    _flutterTts.setCompletionHandler(() {
      if (mounted) setState(() => _isPlayingAudio = false);
    });
    _flutterTts.setErrorHandler((_) {
      if (mounted) setState(() => _isPlayingAudio = false);
    });
  }

  @override
  void dispose() {
    _killAllAudio();
    _audioPlayer.dispose();
    _bgmPlayer.dispose();
    super.dispose();
  }

  Future<void> _killAllAudio() async {
    stopWebAudioAndSpeech();
    try { await _audioPlayer.stop(); } catch (_) {}
    try { await _bgmPlayer.stop(); } catch (_) {}
    try { await _flutterTts.stop(); } catch (_) {}
    try { await VoiceoverPlayer.instance.stop(); } catch (_) {}
    if (mounted) {
      setState(() {
        _isPlayingAudio = false;
      });
    }
  }

  void _toggleSpeakerAudio() {
    if (_isPlayingAudio) {
      _killAllAudio();
    } else {
      unlockWebAudio();
      if (_selectedPrompt != null) {
        _handlePromptAudioPlayback(
          prompt: _selectedPrompt!,
          speakerOn: true,
        );
      }
    }
  }

  Future<void> _checkCompatibility(
    Clan groomClan,
    Clan brideClan,
    bool speakerOn,
  ) async {
    unlockWebAudio();
    _isLoading = false;
    await _killAllAudio();
    return _executeMatchingLogic(groomClan, brideClan, speakerOn);
  }

  Future<void> _executeMatchingLogic(
    Clan groomClan,
    Clan brideClan,
    bool speakerOn,
  ) async {
    await _killAllAudio();

    setState(() {
      _isLoading = true;
      _isCompatible = null;
      _matchResult = null;
      _dialogue = null;
      _selectedPrompt = null;
      _isPlayingAudio = false;
    });

    try {
      final kinshipResult = KinshipService.instance.checkMoietyCompatibility(
        groomClan,
        brideClan,
      );

      final matchResult = ClanMatchingEngine.instance.checkCompatibility(
        groomClanInput: groomClan,
        brideClanInput: brideClan,
      );

      final bool isMatch = kinshipResult.isAllowed;

      AdminMoietyPrompt prompt;
      try {
        prompt = await AdminMoietyPromptService.instance.getPrompt(
          isMatch: isMatch,
        ).timeout(const Duration(seconds: 4));
      } catch (_) {
        prompt = AdminMoietyPrompt(
          id: 'fallback',
          isMatch: isMatch,
          text: isMatch
              ? 'ഈ തറവാടുകൾ തമ്മിൽ പരമ്പരാഗത ആചാരപ്രകാരം വിവാഹ പൊരുത്തമുണ്ട്.'
              : 'ഈ തറവാടുകൾ തമ്മിൽ ആചാരപ്രകാരം വിവാഹ പൊരുത്തം അനുവദനീയമല്ല.',
          audioUrl: null,
        );
      }

      if (mounted) {
        setState(() {
          _isCompatible = isMatch;
          _matchResult = matchResult;
          _selectedPrompt = prompt;
          _dialogue = prompt.text;
        });
      }

      if (speakerOn) {
        Future.delayed(const Duration(milliseconds: 120), () {
          if (mounted && _selectedPrompt == prompt) {
            _handlePromptAudioPlayback(
              prompt: prompt,
              speakerOn: true,
            );
          }
        });
      }
    } catch (e, stack) {
      debugPrint('[CheckerWidget] Evaluation error: $e\n$stack');
      if (mounted) {
        final errPrompt = AdminMoietyPrompt(
          id: 'error_fallback',
          isMatch: false,
          text: 'പരിശോധന പൂർത്തിയാക്കാനായില്ല. ദയവായി വീണ്ടും ശ്രമിക്കുക.',
          audioUrl: null,
        );
        setState(() {
          _isCompatible = false;
          _matchResult = null;
          _selectedPrompt = errPrompt;
          _dialogue = errPrompt.text;
        });
      }
    } finally {
      _isLoading = false;
      if (mounted) {
        setState(() {});
      }
    }
  }

  Future<void> _handlePromptAudioPlayback({
    required AdminMoietyPrompt prompt,
    required bool speakerOn,
  }) async {
    if (!speakerOn) return;

    try {
      await _killAllAudio();
      if (mounted) setState(() => _isPlayingAudio = true);

      if (kIsWeb) {
        playMoietyResultAudioWeb(
          isMatch: prompt.isMatch,
          promptText: prompt.text,
          audioUrl: prompt.audioUrl,
          onStart: () {
            if (mounted) setState(() => _isPlayingAudio = true);
          },
          onComplete: () {
            if (mounted) setState(() => _isPlayingAudio = false);
          },
        );
        return;
      }

      await _audioPlayer.setReleaseMode(ReleaseMode.stop);
      await _audioPlayer.setVolume(1.0);

      final cachedFilePath = await AdminMoietyAudioCacheService.instance.getOrFetchCachedAudio(
        prompt: prompt,
      );

      if (cachedFilePath != null) {
        try {
          await _audioPlayer.play(DeviceFileSource(cachedFilePath), volume: 1.0);
          return;
        } catch (_) {}
      }

      final audioUrl = prompt.audioUrl?.trim();
      if (audioUrl != null && audioUrl.isNotEmpty && audioUrl.startsWith('http')) {
        try {
          await _audioPlayer.play(UrlSource(audioUrl), volume: 1.0);
          return;
        } catch (_) {}
      }

      if (prompt.text.isNotEmpty) {
        await _flutterTts.setLanguage('ml-IN');
        await _flutterTts.setSpeechRate(0.5);
        await _flutterTts.setVolume(1.0);
        await _flutterTts.speak(prompt.text);
      } else {
        if (mounted) setState(() => _isPlayingAudio = false);
      }
    } catch (_) {
      if (mounted) setState(() => _isPlayingAudio = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckerFormWidget(
          onCheckCompatibility: _checkCompatibility,
          isCompatible: _isCompatible,
        ),
        if (_isLoading)
          const Padding(
            padding: EdgeInsets.all(24.0),
            child: Center(child: CircularProgressIndicator()),
          ),
        if (_isCompatible != null && !_isLoading) ...[
          const SizedBox(height: 24),
          _buildResultBox(),
        ],
        const SizedBox(height: 32),
        CheckerActionButtons(isGuest: widget.isGuest),
      ],
    );
  }

  Widget _buildResultBox() {
    return TraditionalMatchCelebrationCard(
      isMatch: _isCompatible!,
      matchResult: _matchResult,
      prompt: _selectedPrompt,
      dialogue: _dialogue ?? '',
      isPlayingAudio: _isPlayingAudio,
      onToggleSpeaker: _toggleSpeakerAudio,
      onReplay: _toggleSpeakerAudio,
    );
  }
}

Color getMoietyBadgeColor(String moietyGroup) {
  if (moietyGroup == 'ബന്ധു' || moietyGroup == 'Bandhu') {
    return Colors.green;
  } else if (moietyGroup == 'പന്തി' || moietyGroup == 'Panthi') {
    return Colors.red;
  }
  return Colors.grey;
}
