const fs = require('fs');

const path = 'lib/features/support/user_support_chat_screen.dart';
let code = fs.readFileSync(path, 'utf8');

// 1. Add LiveVoiceState enum
const enumDef = `enum LiveVoiceState {
  off,
  listening,
  transcribing,
  thinking,
  speaking,
}

`;

if (!code.includes('enum LiveVoiceState')) {
  code = code.replace(
    'class UserSupportChatScreen extends StatefulWidget {',
    enumDef + 'class UserSupportChatScreen extends StatefulWidget {'
  );
}

// 2. Add Live Voice Mode state variables
const stateDef = `  // Voice Recording & Speech-to-Text state
  final AudioRecorder _audioRecorder = AudioRecorder();
  bool _isRecording = false;
  String? _recordedAudioPath;
  bool _isTranscribing = false;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;

  // Two-Way Live Conversational Voice Mode (Interactive Voice Chat)
  bool _isLiveVoiceMode = false;
  LiveVoiceState _liveVoiceState = LiveVoiceState.off;`;

code = code.replace(
  `  // Voice Recording & Speech-to-Text state
  final AudioRecorder _audioRecorder = AudioRecorder();
  bool _isRecording = false;
  String? _recordedAudioPath;
  bool _isTranscribing = false;
  int _recordingSeconds = 0;
  Timer? _recordingTimer;`,
  stateDef
);

// 3. Update dispose
code = code.replace(
  `  @override
  void dispose() {
    _recordingTimer?.cancel();
    _audioRecorder.dispose();`,
  `  @override
  void dispose() {
    _recordingTimer?.cancel();
    _audioRecorder.dispose();`
);

// 4. Add Live Voice helper methods before _toggleVoiceRecording
const liveVoiceMethods = `  // ── Two-Way Live Conversational Voice Mode (Gemini Live Style) ───────────────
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
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('തത്സമയ സംഭാഷണത്തിന് മൈക്രോഫോൺ അനുമതി നൽകുക.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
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
      ScaffoldMessenger.of(context).showSnackBar(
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
      String? filePath;
      if (kIsWeb) {
        await _audioRecorder.start(
          const RecordConfig(
            encoder: AudioEncoder.opus,
            numChannels: 1,
            noiseSuppress: true,
            echoCancel: true,
            autoGain: true,
          ),
          path: '',
        );
      } else {
        final tempDir = await getTemporaryDirectory();
        filePath =
            '\${tempDir.path}/live_voice_\${DateTime.now().millisecondsSinceEpoch}.m4a';
        await _audioRecorder.start(
          const RecordConfig(
            encoder: AudioEncoder.aacLc,
            bitRate: 96000,
            sampleRate: 44100,
            numChannels: 1, // Mono channel to filter out ambient room sound
            noiseSuppress: true, // Hardware DSP noise suppression filter
            echoCancel: true, // Acoustic echo cancellation
            autoGain: true, // Automatic voice leveling
          ),
          path: filePath,
        );
      }

      setState(() {
        _isRecording = true;
        _liveVoiceState = LiveVoiceState.listening;
        _recordedAudioPath = filePath;
        _recordingSeconds = 0;
      });

      _recordingTimer?.cancel();
      _recordingTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted || !_isLiveVoiceMode) {
          timer.cancel();
          return;
        }
        setState(() {
          _recordingSeconds++;
        });

        // Hands-free turn-taking: After 7 seconds of speech, auto-send turn
        if (_recordingSeconds >= 7) {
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

      if (audioBytes != null && audioBytes.isNotEmpty && audioBytes.length > 500) {
        setState(() {
          _liveVoiceState = LiveVoiceState.thinking;
        });

        final transcribed = await GeminiHelper.transcribeMalayalamAudio(
          audioBytes,
          mimeType: mimeType,
        );

        if (transcribed != null && transcribed.trim().isNotEmpty) {
          await _sendMessage(transcribed.trim());
        } else {
          if (_isLiveVoiceMode && mounted) {
            setState(() {
              _liveVoiceState = LiveVoiceState.speaking;
            });
            await MalayalamTtsService.instance.speakWithCompletion(
              'ശബ്ദം വ്യക്തമായില്ല, ദയവായി ചോദ്യം ഒന്നുകൂടി പറയൂ.',
              onComplete: () {
                if (_isLiveVoiceMode && mounted) {
                  _startLiveVoiceTurn();
                }
              },
            );
          }
        }
      } else {
        if (_isLiveVoiceMode && mounted) {
          _startLiveVoiceTurn();
        }
      }
    } catch (e) {
      debugPrint('Error in live voice turn: $e');
      if (_isLiveVoiceMode && mounted) {
        _startLiveVoiceTurn();
      }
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
        return 'സംസാരിക്കുക (\$_recordingSeconds സെക്കൻഡ്) • സംസാരിച്ച് കഴിയുമ്പോൾ ഓട്ടോമാറ്റിക് ആയി മറുപടി നൽകും';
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

`;

code = code.replace(
  '  Future<void> _toggleVoiceRecording() async {',
  liveVoiceMethods + '  Future<void> _toggleVoiceRecording() async {'
);

// 5. Update _sendMessage to handle _isLiveVoiceMode completion and automatic turn-taking loop
const oldSendTts = `        if (_isSpeakerOn) {
          _speakMessage(botResponseText);
        }`;

const newSendTts = `        if (_isLiveVoiceMode) {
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
        }`;

code = code.replace(oldSendTts, newSendTts);

// 6. Add Live Voice button in AppBar actions
const oldAppBarVoiceBtn = `          IconButton(
            tooltip: _isSpeakerOn
                ? 'ശബ്ദം ഓഫ് ചെയ്യുക (Mute Voice)'
                : 'ശബ്ദം ഓൺ ചെയ്യുക (വനിതാ ശബ്ദം - Female Voice)',
            icon: Icon(
              _isSpeakerOn ? Icons.volume_up : Icons.volume_off,
              color: _isSpeakerOn ? Colors.greenAccent : Colors.white70,
            ),
            onPressed: () {
              setState(() {
                _isSpeakerOn = !_isSpeakerOn;
                if (!_isSpeakerOn) {
                  MalayalamTtsService.instance.stop();
                }
              });
            },
          ),`;

const newAppBarVoiceBtn = `          // Two-Way Live Conversational Voice Mode (Interactive Voice Chat)
          IconButton(
            tooltip: _isLiveVoiceMode
                ? 'ലൈവ് വോയ്‌സ് മോഡ് നിർത്തുക (Exit Live Voice)'
                : 'തത്സമയ സംഭാഷണം (Two-Way Live Voice Mode)',
            icon: Icon(
              _isLiveVoiceMode ? Icons.record_voice_over : Icons.record_voice_over_outlined,
              color: _isLiveVoiceMode ? Colors.amberAccent : Colors.white,
              size: 22,
            ),
            onPressed: _toggleLiveVoiceMode,
          ),
          IconButton(
            tooltip: _isSpeakerOn
                ? 'ശബ്ദം ഓഫ് ചെയ്യുക (Mute Voice)'
                : 'ശബ്ദം ഓൺ ചെയ്യുക (വനിതാ ശബ്ദം - Female Voice)',
            icon: Icon(
              _isSpeakerOn ? Icons.volume_up : Icons.volume_off,
              color: _isSpeakerOn ? Colors.greenAccent : Colors.white70,
            ),
            onPressed: () {
              setState(() {
                _isSpeakerOn = !_isSpeakerOn;
                if (!_isSpeakerOn) {
                  MalayalamTtsService.instance.stop();
                }
              });
            },
          ),`;

code = code.replace(oldAppBarVoiceBtn, newAppBarVoiceBtn);

// 7. Update bottom input area to render Live Voice Mode container when active
const oldInputArea = `                // Input Bar (Overflow-proof & Accessible Send/Record buttons)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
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
                        // Voice Recording / Speech-to-Text Button
                        Material(
                          color: _isRecording ? Colors.red.shade100 : Colors.transparent,
                          shape: const CircleBorder(),
                          child: IconButton(
                            tooltip: _isRecording
                                ? 'റെക്കോർഡിംഗ് നിർത്തുക (Stop & Transcribe)'
                                : 'വോയ്‌സ് റെക്കോർഡിംഗ് (Voice Record)',
                            padding: const EdgeInsets.all(8),
                            constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                            icon: Icon(
                              _isRecording ? Icons.stop_circle_rounded : Icons.mic_rounded,
                              color: _isRecording
                                  ? Colors.red.shade800
                                  : const Color(0xFF000080),
                              size: 26,
                            ),
                            onPressed: _toggleVoiceRecording,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: TextField(
                            controller: _msgController,
                            decoration: InputDecoration(
                              hintText: _isRecording
                                  ? 'സംസാരിക്കുക (മൈക്ക് ഓൺ)...'
                                  : 'ചോദ്യങ്ങൾ ചോദിക്കുക / സംസാരിക്കുക...',
                              hintStyle: TextStyle(
                                color: Colors.grey.shade500,
                                fontSize: 13,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(24),
                                borderSide: BorderSide.none,
                              ),
                              filled: true,
                              fillColor: Colors.grey.shade100,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 10,
                              ),
                              isDense: true,
                            ),
                            textCapitalization: TextCapitalization.sentences,
                            minLines: 1,
                            maxLines: 4,
                          ),
                        ),
                        const SizedBox(width: 8),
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
                                size: 20,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),`;

const newInputArea = `                // Two-Way Live Conversational Voice Mode Overlay / Floating Bar
                if (_isLiveVoiceMode)
                  Container(
                    margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF000080), Color(0xFF1E3A8A)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF000080).withValues(alpha: 0.35),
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
                                      ? Colors.tealAccent.withValues(alpha: 0.25)
                                      : Colors.amberAccent.withValues(alpha: 0.25)),
                            ),
                            child: Center(
                              child: Icon(
                                _liveVoiceState == LiveVoiceState.listening
                                    ? Icons.mic_rounded
                                    : (_liveVoiceState == LiveVoiceState.speaking
                                        ? Icons.volume_up_rounded
                                        : Icons.hourglass_top_rounded),
                                color: _liveVoiceState == LiveVoiceState.listening
                                    ? Colors.redAccent
                                    : (_liveVoiceState == LiveVoiceState.speaking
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
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: const Icon(Icons.send_rounded, size: 13),
                              label: const Text('അയക്കുക', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
                              onPressed: _finishLiveVoiceTurnAndSend,
                            ),
                            const SizedBox(width: 4),
                          ] else if (_liveVoiceState == LiveVoiceState.speaking) ...[
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange.shade700,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                              ),
                              icon: const Icon(Icons.mic_rounded, size: 13),
                              label: const Text('ചോദിക്കുക', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold)),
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
                            constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                            icon: const Icon(Icons.close_rounded, color: Colors.white70, size: 20),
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
                              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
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
                            color: _isRecording ? Colors.red.shade100 : Colors.transparent,
                            shape: const CircleBorder(),
                            child: IconButton(
                              tooltip: _isRecording
                                  ? 'റെക്കോർഡിംഗ് നിർത്തുക (Stop & Transcribe)'
                                  : 'വോയ്‌സ് റെക്കോർഡിംഗ് (Voice Record)',
                              padding: const EdgeInsets.all(8),
                              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                              icon: Icon(
                                _isRecording ? Icons.stop_circle_rounded : Icons.mic_rounded,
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
                  ),`;

code = code.replace(oldInputArea, newInputArea);
fs.writeFileSync(path, code, 'utf8');
console.log('Updated user_support_chat_screen.dart with Two-Way Live Conversational Voice Mode');

