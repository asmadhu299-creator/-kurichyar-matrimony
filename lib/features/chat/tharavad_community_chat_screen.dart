import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/utils/mock_data.dart';
import 'tharavad_chat_helpers.dart';

class TharavadCommunityChatScreen extends StatefulWidget {
  final String tharavadId; // ഏത് തറവാട്/ഗ്രൂപ്പ് ആണെന്ന് തിരിച്ചറിയാൻ
  final String tharavadName;
  final String moiety;

  const TharavadCommunityChatScreen({
    super.key,
    this.tharavadId = 'puchiyeri',
    this.tharavadName = 'പുച്ചിയേരി',
    this.moiety = 'PANTHI',
  });

  @override
  State<TharavadCommunityChatScreen> createState() => _TharavadCommunityChatScreenState();
}

class _TharavadCommunityChatScreenState extends State<TharavadCommunityChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  Stream<QuerySnapshot>? _chatStream;

  @override
  void initState() {
    super.initState();
    try {
      if (Firebase.apps.isNotEmpty) {
        _chatStream = FirebaseFirestore.instance
            .collection('tharavadu_chats')
            .doc(widget.tharavadId)
            .collection('messages')
            .orderBy('timestamp', descending: true)
            .limit(100)
            .snapshots();
      }
    } catch (_) {}
  }

  @override
  void didUpdateWidget(covariant TharavadCommunityChatScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tharavadId != widget.tharavadId) {
      try {
        if (Firebase.apps.isNotEmpty) {
          _chatStream = FirebaseFirestore.instance
              .collection('tharavadu_chats')
              .doc(widget.tharavadId)
              .collection('messages')
              .orderBy('timestamp', descending: true)
              .limit(100)
              .snapshots();
        }
      } catch (_) {}
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  bool _computeIsOwnTharavad() {
    return TharavadChatHelpers.isMemberOfTharavad(
      MockData().currentUser,
      tharavadId: widget.tharavadId,
      tharavadName: widget.tharavadName,
    );
  }

  // മെസ്സേജ് ഫയർസ്റ്റോറിലേക്ക് അയക്കുന്ന ഫംഗ്ഷൻ
  Future<void> _sendMessage() async {
    if (!_computeIsOwnTharavad()) return;

    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    _messageController.clear(); // ഇൻപുട്ട് ഫീൽഡ് ഉടൻ ക്ലിയർ ചെയ്യും

    try {
      final user = FirebaseAuth.instance.currentUser;
      final senderName = (user?.displayName != null && user!.displayName!.trim().isNotEmpty)
          ? user.displayName!
          : (MockData().currentUser?.name.isNotEmpty == true
              ? MockData().currentUser!.name
              : 'അംഗം');

      // ഫയർസ്റ്റോറിലെ ഡാറ്റാബേസ് പാത്ത്
      await FirebaseFirestore.instance
          .collection('tharavadu_chats')
          .doc(widget.tharavadId)
          .collection('messages')
          .add({
        'message': text,
        'sender_id': user?.uid ?? MockData().currentUser?.id ?? 'guest',
        'sender_name': senderName,
        'timestamp': FieldValue.serverTimestamp(), // തത്സമയ സമയക്രമത്തിനായി
      });
    } catch (e) {
      debugPrint('Error sending message: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser?.uid ?? MockData().currentUser?.id;
    final bool isOwnTharavad = _computeIsOwnTharavad();

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('${widget.tharavadName} തറവാട് ചാറ്റ്', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            Text('ശാഖ: ${widget.moiety} | ലൈവ് കൂട്ടായ്മ', style: const TextStyle(fontSize: 11, color: Colors.white70)),
          ],
        ),
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // മെസ്സേജുകൾ ലൈവായി ഫെച്ച് ചെയ്ത് കാണിക്കുന്ന ഭാഗം
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _chatStream,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(child: Text('പിശക്: ${snapshot.error}'));
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return const Center(
                    child: Text(
                      'മെസ്സേജുകൾ ഒന്നുമില്ല.\nആദ്യത്തെ സന്ദേശം അയക്കൂ!',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  );
                }

                final docs = snapshot.data!.docs;

                return ListView.builder(
                  reverse: true, // പുതിയ മെസ്സേജുകൾ താഴെ കാണിക്കാൻ
                  padding: const EdgeInsets.all(12),
                  itemCount: docs.length,
                  itemBuilder: (context, index) {
                    final data = docs[index].data() as Map<String, dynamic>;
                    final isMe = data['sender_id'] == myUid;
                    
                    return Align(
                      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 4),
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        constraints: BoxConstraints(
                          maxWidth: MediaQuery.of(context).size.width * 0.75,
                        ),
                        decoration: BoxDecoration(
                          color: isMe ? const Color(0xFFDCF8C6) : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: const [
                            BoxShadow(color: Colors.black12, blurRadius: 2, offset: Offset(0, 1)),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                          children: [
                            if (!isMe)
                              Text(
                                data['sender_name'] ?? 'അംഗം',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF000080),
                                ),
                              ),
                            const SizedBox(height: 2),
                            Text(
                              data['message'] ?? '',
                              style: const TextStyle(fontSize: 15),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),

          // മെസ്സേജ് ടൈപ്പ് ചെയ്ത് അയക്കാനുള്ള ബോക്സ് (സ്വന്തം തറവാട്ടിൽ മാത്രം)
          if (isOwnTharavad)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              color: Colors.white,
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      decoration: const InputDecoration(
                        hintText: 'മെസ്സേജ് ടൈപ്പ് ചെയ്യുക...',
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(horizontal: 12),
                      ),
                      onSubmitted: (_) => _sendMessage(),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.send, color: Color(0xFF000080)),
                    onPressed: _sendMessage,
                  ),
                ],
              ),
            )
          else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                border: Border(top: BorderSide(color: Colors.amber.shade300)),
              ),
              child: const SafeArea(
                top: false,
                child: Row(
                  children: [
                    Icon(Icons.lock_outline, size: 18, color: Color(0xFF854D0E)),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'സ്വന്തം തറവാട്ടിൽ മാത്രമേ മെസ്സേജ് അയക്കാൻ സാധിക്കൂ (വായന മാത്രം)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF854D0E),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
