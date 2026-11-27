const fs = require('fs');

const path = 'lib/features/support/user_support_chat_screen.dart';
let code = fs.readFileSync(path, 'utf8');

// 1. Update _startVoiceRecording with noise suppression & mono channel
const oldStartConfig = `      if (kIsWeb) {
        await _audioRecorder.start(
          const RecordConfig(encoder: AudioEncoder.opus),
          path: '',
        );
      } else {
        final tempDir = await getTemporaryDirectory();
        filePath =
            '\${tempDir.path}/chat_voice_\${DateTime.now().millisecondsSinceEpoch}.m4a';
        await _audioRecorder.start(
          const RecordConfig(
            encoder: AudioEncoder.aacLc,
            bitRate: 128000,
            sampleRate: 44100,
          ),
          path: filePath,
        );
      }`;

const newStartConfig = `      if (kIsWeb) {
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
            '\${tempDir.path}/chat_voice_\${DateTime.now().millisecondsSinceEpoch}.m4a';
        await _audioRecorder.start(
          const RecordConfig(
            encoder: AudioEncoder.aacLc,
            bitRate: 96000,
            sampleRate: 44100,
            numChannels: 1, // Mono channel suppresses background ambient noise
            noiseSuppress: true, // Hardware DSP noise suppression filter
            echoCancel: true, // Acoustic echo cancellation
            autoGain: true, // Automatic gain leveling
          ),
          path: filePath,
        );
      }`;

code = code.replace(oldStartConfig, newStartConfig);

// 2. Update banners and input bar to prevent RenderFlex overflow and improve accessibility
const oldBannerAndInput = `                // Active Recording Banner
                if (_isRecording)
                  Container(
                    width: double.infinity,
                    color: Colors.red.shade50,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.fiber_manual_record,
                          color: Colors.red,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'ശബ്ദം റെക്കോർഡ് ചെയ്യുന്നു... ($_recordingSeconds സെക്കൻഡ്)',
                          style: TextStyle(
                            color: Colors.red.shade800,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const Spacer(),
                        InkWell(
                          onTap: _cancelVoiceRecording,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'റദ്ദാക്കുക (Cancel)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Transcribing Progress Banner
                if (_isTranscribing)
                  Container(
                    width: double.infinity,
                    color: Colors.teal.shade50,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: const Row(
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF005F73),
                          ),
                        ),
                        SizedBox(width: 10),
                        Text(
                          'ശബ്ദം മലയാളത്തിലേക്ക് മാറ്റുന്നു (Transcribing voice)...',
                          style: TextStyle(
                            color: Color(0xFF005F73),
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Input Bar
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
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
                    child: Row(
                      children: [
                        // Voice Recording / Speech-to-Text Button
                        IconButton(
                          tooltip: _isRecording
                              ? 'റെക്കോർഡിംഗ് നിർത്തുക (Stop & Transcribe)'
                              : 'വോയ്‌സ് റെക്കോർഡിംഗ് (Voice Record)',
                          icon: Icon(
                            _isRecording ? Icons.stop_circle : Icons.mic,
                            color: _isRecording
                                ? Colors.red
                                : const Color(0xFF000080),
                            size: 26,
                          ),
                          onPressed: _toggleVoiceRecording,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: TextField(
                            controller: _msgController,
                            decoration: InputDecoration(
                              hintText: _isRecording
                                  ? 'സംസാരിക്കുക...'
                                  : 'ചോദ്യങ്ങൾ ചോദിക്കുക അല്ലെങ്കിൽ സംസാരിക്കുക...',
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
                                horizontal: 18,
                                vertical: 10,
                              ),
                            ),
                            textCapitalization: TextCapitalization.sentences,
                            minLines: 1,
                            maxLines: 4,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          decoration: const BoxDecoration(
                            color: Color(0xFF000080),
                            shape: BoxShape.circle,
                          ),
                          child: IconButton(
                            icon: const Icon(
                              Icons.send,
                              color: Colors.white,
                              size: 20,
                            ),
                            onPressed: () => _sendMessage(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),`;

const newBannerAndInput = `                // Active Recording Banner (Fixed overflow with Expanded & TextOverflow.ellipsis)
                if (_isRecording)
                  Container(
                    width: double.infinity,
                    color: Colors.red.shade50,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.fiber_manual_record,
                          color: Colors.red,
                          size: 16,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'ശബ്ദം റെക്കോർഡ് ചെയ്യുന്നു... ($_recordingSeconds സെക്കൻഡ്)',
                            style: TextStyle(
                              color: Colors.red.shade800,
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        const SizedBox(width: 8),
                        InkWell(
                          onTap: _cancelVoiceRecording,
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade200,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'റദ്ദാക്കുക (Cancel)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                // Transcribing Progress Banner (Fixed overflow with Expanded)
                if (_isTranscribing)
                  Container(
                    width: double.infinity,
                    color: Colors.teal.shade50,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    child: const Row(
                      children: [
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF005F73),
                          ),
                        ),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'ശബ്ദം മലയാളത്തിലേക്ക് മാറ്റുന്നു (Transcribing voice)...',
                            style: TextStyle(
                              color: Color(0xFF005F73),
                              fontWeight: FontWeight.w600,
                              fontSize: 12.5,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                      ],
                    ),
                  ),

                // Input Bar (Overflow-proof & Accessible Send/Record buttons)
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

code = code.replace(oldBannerAndInput, newBannerAndInput);
fs.writeFileSync(path, code, 'utf8');
console.log('Updated user_support_chat_screen.dart');

