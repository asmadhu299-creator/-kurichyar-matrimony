import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import '../../core/services/call_service.dart';
import 'webrtc_call_controls_row.dart';
import 'webrtc_callee_session.dart';

/// Active WebRTC In-App Audio screen for answering calls from the Admin Panel.
class WebRtcIncomingCallScreen extends StatefulWidget {
  final String callId;
  final String callerName;
  final String currentUserId;
  const WebRtcIncomingCallScreen({super.key, required this.callId, required this.callerName, required this.currentUserId});

  @override
  State<WebRtcIncomingCallScreen> createState() => _WebRtcIncomingCallScreenState();
}

class _WebRtcIncomingCallScreenState extends State<WebRtcIncomingCallScreen> {
  final WebRtcCalleeSession _session = WebRtcCalleeSession();
  final RTCVideoRenderer _remoteRenderer = RTCVideoRenderer();
  Timer? _timer;
  int _seconds = 0;
  String _status = 'connecting';
  bool _speakerOn = true;
  bool _ended = false;

  @override
  void initState() {
    super.initState();
    _initRenderer();
    _startCall();
  }

  Future<void> _initRenderer() async {
    try {
      await _remoteRenderer.initialize();
    } catch (_) {}
  }

  Future<void> _startCall() async {
    final ok = await _session.acceptCall(
      callId: widget.callId,
      onStateChange: (state) {
        if (!mounted) return;
        if (state == 'connected') {
          if (_session.remoteStream != null) {
            try { _remoteRenderer.srcObject = _session.remoteStream; } catch (_) {}
          }
          _timer ??= Timer.periodic(const Duration(seconds: 1), (_) { if (mounted) setState(() => _seconds++); });
          setState(() => _status = 'connected');
        } else if (state == 'ended') {
          _hangup(fromRemote: true);
        }
      },
    );
    if (!ok && mounted) setState(() => _status = 'failed');
  }

  Future<void> _hangup({bool fromRemote = false}) async {
    if (_ended) return;
    _ended = true;
    _timer?.cancel();
    try {
      _remoteRenderer.srcObject = null;
      await _remoteRenderer.dispose();
    } catch (_) {}
    await _session.dispose();
    if (!fromRemote) await CallService.instance.updateCallSessionStatus(widget.callId, 'ended', targetUserId: widget.currentUserId);
    if (mounted && Navigator.canPop(context)) Navigator.pop(context);
  }

  @override
  void dispose() {
    _timer?.cancel();
    try { _remoteRenderer.dispose(); } catch (_) {}
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fmt = '${(_seconds ~/ 60).toString().padLeft(2, '0')}:${(_seconds % 60).toString().padLeft(2, '0')}';
    final statusText = _status == 'connected' ? fmt : (_status == 'failed' ? 'കണക്ഷൻ പരാജയപ്പെട്ടു' : 'കണക്റ്റ് ചെയ്യുന്നു...');
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      body: SafeArea(
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircleAvatar(radius: 52, backgroundColor: Color(0xFF1E3A8A), child: Icon(Icons.support_agent, size: 52, color: Colors.amberAccent)),
              const SizedBox(height: 20),
              Text(widget.callerName, style: const TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(statusText, style: const TextStyle(color: Colors.greenAccent, fontSize: 16)),
              const SizedBox(height: 44),
              WebRtcCallControlsRow(
                isMuted: _session.isMuted,
                speakerOn: _speakerOn,
                onToggleMute: () => setState(() => _session.toggleMute()),
                onHangup: () => _hangup(),
                onToggleSpeaker: () async {
                  setState(() => _speakerOn = !_speakerOn);
                  if (!kIsWeb) { try { await Helper.setSpeakerphoneOn(_speakerOn); } catch (_) {} }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
