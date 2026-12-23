import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import '../services/kurichiyar_ai_controller.dart';
import '../services/kurichiyar_stt_helper.dart';

/// Floating microphone trigger button for Kurichiyar AI Voice Assistant
class KurichiyarAiVoiceButton extends StatelessWidget {
  final VoidCallback? onPressed;

  const KurichiyarAiVoiceButton({super.key, this.onPressed});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          colors: [Color(0xFF00154F), Color(0xFF1E3A8A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF00154F).withValues(alpha: 0.35),
            blurRadius: 10,
            spreadRadius: 2,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: FloatingActionButton(
        heroTag: 'kurichiyar_ai_voice_fab',
        onPressed: () {
          if (onPressed != null) {
            onPressed!();
          } else {
            showKurichiyarAiVoiceSheet(context);
          }
        },
        backgroundColor: Colors.transparent,
        elevation: 0,
        child: const Icon(
          Icons.graphic_eq_rounded,
          color: Colors.amber,
          size: 28,
        ),
      ),
    );
  }
}

/// Displays the interactive Kurichiyar AI Voice Assistant Modal Sheet
void showKurichiyarAiVoiceSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => const KurichiyarAiVoiceSheet(),
  );
}

class KurichiyarAiVoiceSheet extends StatefulWidget {
  const KurichiyarAiVoiceSheet({super.key});

  @override
  State<KurichiyarAiVoiceSheet> createState() => _KurichiyarAiVoiceSheetState();
}

class _KurichiyarAiVoiceSheetState extends State<KurichiyarAiVoiceSheet>
    with SingleTickerProviderStateMixin {
  late final KurichiyarAiController _controller;
  late final AnimationController _pulseController;
  final KurichiyarSttHelper _sttHelper = KurichiyarSttHelper();
  final TextEditingController _inputController = TextEditingController();

  bool _isListening = false;
  String? _sttError;
  bool _permissionDenied = false;

  @override
  void initState() {
    super.initState();
    _controller = KurichiyarAiController();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _inputController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _toggleListening() async {
    if (_isListening) {
      await _sttHelper.stopListening();
      if (mounted) {
        setState(() => _isListening = false);
      }
      return;
    }

    setState(() {
      _sttError = null;
      _permissionDenied = false;
    });

    await _sttHelper.startListening(
      onResult: (words, isFinal) {
        if (mounted) {
          setState(() {
            _isListening = !_sttHelper.isListening ? false : true;
            _inputController.text = words;
          });
        }
        if (isFinal && words.trim().isNotEmpty) {
          if (mounted) {
            setState(() => _isListening = false);
          }
          _handleQuickQuery(words.trim());
        }
      },
      onError: (err) {
        if (mounted) {
          setState(() {
            _isListening = false;
            _sttError = err;
            if (err.contains('മൈക്രോഫോൺ അനുമതി')) {
              _permissionDenied = true;
            }
          });
        }
      },
    );

    if (mounted) {
      setState(() {
        _isListening = _sttHelper.isListening;
      });
    }
  }

  Future<void> _stopActiveListening() async {
    try {
      if (_sttHelper.isListening) await _sttHelper.stopListening();
    } catch (error) {
      if (mounted) debugPrint('[KurichiyarAI] microphone stop failed: ${error.runtimeType}');
    }
    if (mounted && _isListening) setState(() => _isListening = false);
  }

  Future<void> _handleQuickQuery(String text) async {
    await _stopActiveListening();
    try {
      final result = await _controller.processTextQuery(text);
      if (mounted && result.targetRoute != null && result.targetRoute!.isNotEmpty) {
        final route = result.targetRoute!;
        Future.delayed(const Duration(milliseconds: 1200), () {
          if (!mounted) return;
          Navigator.pop(context);
          try { Navigator.pushNamed(context, route); } catch (_) {}
        });
      }
    } finally {
      await _stopActiveListening();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final state = _controller.state;
        final isProcessing = state == AiState.processing || state == AiState.listening;

        return Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom + 16,
            top: 20,
            left: 20,
            right: 20,
          ),
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.88,
          ),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: [
              BoxShadow(
                color: Colors.black26,
                blurRadius: 16,
                offset: Offset(0, -4),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
              // Sheet Handle
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 16),

              // Header Bar
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF00154F).withValues(alpha: 0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.graphic_eq_rounded,
                      color: Color(0xFF00154F),
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'കുറിച്ച്യർ AI വോയ്‌സ് അസിസ്റ്റന്റ്',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF00154F),
                          ),
                        ),
                        Text(
                          'മലയാളത്തിലും ഇംഗ്ലീഷിലും സംസാരിക്കാം',
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () {
                      _controller.stopSpeaking();
                      Navigator.pop(context);
                    },
                  ),
                ],
              ),

              const Divider(height: 24),

              // Animated Voice Visualizer / Mic Button
              GestureDetector(
                onTap: _toggleListening,
                child: ScaleTransition(
                  scale:
                      Tween<double>(begin: 0.92, end: 1.08).animate(_pulseController),
                  child: Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _isListening
                          ? Colors.red.shade700
                          : (isProcessing
                              ? const Color(0xFF1E3A8A)
                              : const Color(0xFF00154F)),
                      boxShadow: [
                        BoxShadow(
                          color: (_isListening
                                  ? Colors.red
                                  : (isProcessing
                                      ? Colors.blue
                                      : const Color(0xFF00154F)))
                              .withValues(alpha: 0.4),
                          blurRadius: 16,
                          spreadRadius: 4,
                        ),
                      ],
                    ),
                    child: Center(
                      child: isProcessing && !_isListening
                          ? const SizedBox(
                              width: 28,
                              height: 28,
                              child: CircularProgressIndicator(
                                strokeWidth: 3,
                                color: Colors.amber,
                              ),
                            )
                          : Icon(
                              _isListening
                                  ? Icons.mic_rounded
                                  : Icons.mic_none_rounded,
                              color: Colors.white,
                              size: 36,
                            ),
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 8),

              // Listening Status Badge
              if (_isListening)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'കേൾക്കുന്നു... സംസാരിക്കൂ',
                        style: TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                )
              else
                const Text(
                  'മൈക്കിൽ തൊട്ട് സംസാരിക്കുക',
                  style: TextStyle(color: Colors.grey, fontSize: 11),
                ),

              const SizedBox(height: 12),

              // STT Error / Permission Banner
              if (_sttError != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline_rounded,
                          color: Colors.red, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _sttError!,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.red.shade900,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      if (_permissionDenied)
                        TextButton(
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          onPressed: () => openAppSettings(),
                          child: const Text(
                            'സെറ്റിംഗ്സ് തുറക്കുക',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Colors.red,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),

              // Transcribed Query & AI Response Display
              if (_controller.currentQuery.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F5F9),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    'നിങ്ങൾ: "${_controller.currentQuery}"',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF334155),
                    ),
                  ),
                ),

              if (_controller.currentResponse.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFC7D2FE)),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.record_voice_over_rounded,
                        color: Color(0xFF1E3A8A),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _controller.currentResponse,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E1B4B),
                            height: 1.35,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

              // Quick Navigation Action Badge (if navigation pending)
              if (_controller.pendingNavigationRoute != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFDCFCE7),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF16A34A)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.near_me_rounded, color: Color(0xFF15803D), size: 16),
                      const SizedBox(width: 6),
                      Text(
                        'തുറക്കുന്നു: ${_controller.pendingRouteLabel ?? "Screen"}...',
                        style: const TextStyle(
                          color: Color(0xFF15803D),
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

              // Quick Suggestion Chips
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  _buildChip('എന്റെ പ്രൊഫൈൽ തുറക്കൂ'),
                  _buildChip('എന്റെ മാച്ചുകൾ കാണിക്കൂ'),
                  _buildChip('എന്റെ അപ്രൂവൽ സ്റ്റാറ്റസ് പറയൂ'),
                  _buildChip('എന്റെ ഗ്രൂപ്പ് ഏതാണ്?'),
                ],
              ),

              const SizedBox(height: 16),

              // Text Input Bar Fallback
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _inputController,
                      decoration: InputDecoration(
                        hintText: 'ചോദ്യം ടൈപ്പ് ചെയ്യുക അല്ലെങ്കിൽ പറയുക...',
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        filled: true,
                        fillColor: const Color(0xFFF8FAFC),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(24),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onSubmitted: (val) {
                        if (val.trim().isNotEmpty) {
                          _handleQuickQuery(val.trim());
                          _inputController.clear();
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF00154F),
                    ),
                    icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                    onPressed: () {
                      final val = _inputController.text.trim();
                      if (val.isNotEmpty) {
                        _handleQuickQuery(val);
                        _inputController.clear();
                      }
                    },
                  ),
                ],
              ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildChip(String text) {
    return ActionChip(
      label: Text(text, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
      backgroundColor: const Color(0xFFF1F5F9),
      side: BorderSide(color: Colors.grey.shade300),
      onPressed: () => _handleQuickQuery(text),
    );
  }
}
