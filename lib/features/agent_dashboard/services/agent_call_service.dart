import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:record/record.dart';
import 'package:path_provider/path_provider.dart';

class AgentCallService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final AudioPlayer _audioPlayer = AudioPlayer();
  final AudioRecorder _audioRecorder = AudioRecorder();
  String? _currentRecordingPath;

  // 1. കോൾ തുടങ്ങുമ്പോൾ IVR പ്ലേ ചെയ്ത്, തിരക്കില്ലാത്ത ഏജന്റിനെ കണ്ടെത്തുന്നു
  Future<String?> initiateCallToAvailableAgent({
    required String clientId,
    required String clientPinCode,
  }) async {
    try {
      await _audioPlayer.stop();
      // സ്വാഗത സന്ദേശം പ്ലേ ചെയ്യുന്നു
      await _audioPlayer.play(AssetSource('audio/matrimony_welcome.mp3'));
      await Future.delayed(const Duration(seconds: 3));
    } catch (_) {}

    try {
      // തിരക്കില്ലാത്തതും (is_busy: false) ഓൺലൈൻ ഉള്ളതുമായ ഏജന്റിനെ മാത്രം ഫിൽറ്റർ ചെയ്യുന്നു
      QuerySnapshot agentSnapshot = await _firestore
          .collection('agents')
          .where('is_online', isEqualTo: true)
          .where('is_busy', isEqualTo: false)
          .where('target_pincodes', arrayContains: clientPinCode)
          .limit(1)
          .get();

      if (agentSnapshot.docs.isEmpty) return null; // തിരക്കില്ലാത്ത ഏജന്റുകൾ ഇല്ലെങ്കിൽ

      String agentId = agentSnapshot.docs.first.id;

      // യൂസറിനും ഏജന്റിനും നേരിട്ടുള്ള നമ്പറുകൾ കാണിക്കാതെ, 
      // സിസ്റ്റം ജനറേറ്റ് ചെയ്യുന്ന ഒരു യൂണിക് കോൾ ഐഡി (Unique Call ID) വഴി കോൾ ക്രിയേറ്റ് ചെയ്യുന്നു
      DocumentReference callRef = await _firestore.collection('calls').add({
        'client_id': clientId,
        'agent_id': agentId,
        'status': 'RINGING',
        'created_at': FieldValue.serverTimestamp(),
        'recording_url': '',
        'call_notes': '',
      });

      // കോൾ എടുത്ത ഏജന്റിനെ 'Busy' ആയി മാറ്റുക, അതുവഴി മറ്റാരെങ്കിലും വിളിക്കുമ്പോൾ ഇയാൾക്ക് കോൾ പോവില്ല
      await _firestore.collection('agents').doc(agentId).update({'is_busy': true});

      // ഇവിടെ റിട്ടേൺ ചെയ്യുന്നത് യൂണിക് കോൾ ഐഡി ആണ് (യഥാർത്ഥ ഫോൺ നമ്പറല്ല)
      return callRef.id;
    } catch (_) {
      return null;
    }
  }

  /// Backward compatible alias
  Future<String?> initiateCall({
    required String clientId,
    required String clientPinCode,
  }) => initiateCallToAvailableAgent(
    clientId: clientId,
    clientPinCode: clientPinCode,
  );

  // 2. കോൾ റെക്കോർഡിംഗ് ആരംഭിക്കുന്നു
  Future<void> startCallRecording(String callId) async {
    try {
      if (await _audioRecorder.hasPermission()) {
        final Directory tempDir = await getTemporaryDirectory();
        _currentRecordingPath = '${tempDir.path}/call_$callId.m4a';

        await _audioRecorder.start(
          const RecordConfig(encoder: AudioEncoder.aacLc),
          path: _currentRecordingPath!,
        );

        await _firestore.collection('calls').doc(callId).update({
          'status': 'IN_PROGRESS',
        });
      }
    } catch (_) {}
  }

  // 3. കോൾ അവസാനിപ്പിക്കുകയും ഏജന്റിനെ വീണ്ടും ഫ്രീ (Available) ആക്കുകയും ചെയ്യുന്നു
  Future<void> endCallAndUploadRecording({
    required String callId,
    required String agentId,
    String? callNotes,
  }) async {
    String downloadUrl = '';

    try {
      if (await _audioRecorder.isRecording()) {
        final path = await _audioRecorder.stop();
        if (path != null) {
          File audioFile = File(path);
          UploadTask uploadTask = FirebaseStorage.instance
              .ref('call_recordings/$callId.m4a')
              .putFile(audioFile);

          TaskSnapshot snapshot = await uploadTask;
          downloadUrl = await snapshot.ref.getDownloadURL();
        }
      }
    } catch (_) {}

    // കോൾ സ്റ്റാറ്റസ് 'ENDED' എന്ന് മാറ്റുന്നു
    await _firestore.collection('calls').doc(callId).update({
      'status': 'ENDED',
      'recording_url': downloadUrl,
      'call_notes': callNotes ?? '',
      'ended_at': FieldValue.serverTimestamp(),
    });

    // കോൾ കഴിഞ്ഞ ഉടൻ ഏജന്റിനെ വീണ്ടും 'is_busy: false' ആക്കി മാറ്റുക
    await _firestore.collection('agents').doc(agentId).update({
      'is_busy': false,
      'last_call_at': FieldValue.serverTimestamp(),
    });
  }

  void dispose() {
    _audioPlayer.dispose();
    _audioRecorder.dispose();
  }
}
