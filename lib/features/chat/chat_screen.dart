import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

// ചാറ്റ് മെസ്സേജുകൾ ഒരിക്കലും വാനിഷ് ആയി പോകാതിരിക്കാൻ സ്റ്റാറ്റിക് ഗ്ലോബൽ സ്റ്റോറേജ്
class ChatDataStore {
  static final List<Map<String, dynamic>> messages = [
    {
      'type': 'text',
      'content': 'സ്വാഗതം! ഇത് നിങ്ങളുടെ ഔദ്യോഗിക പുച്ചിയേരി തറവാട് കൂട്ടായ്മയാണ്.',
      'sender': 'System',
      'time': '03:09 PM',
    },
  ];
}

// ബാക്ക്‌വേർഡ് കോംപാറ്റിബിലിറ്റിക്കായി globalMessages റെഫറൻസ്
List<Map<String, dynamic>> get globalMessages => ChatDataStore.messages;

class ChatRoomScreen extends StatefulWidget {
  final String tharavadName;
  const ChatRoomScreen({super.key, this.tharavadName = 'പുച്ചിയേരി'});

  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

// ബാക്ക്‌വേർഡ് കോംപാറ്റിബിലിറ്റിക്കായി ChatScreen അപരനാമം നൽകുന്നു
typedef ChatScreen = ChatRoomScreen;

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  // ടെക്സ്റ്റ് മെസ്സേജ് അയക്കാൻ
  void _sendTextMessage(String text) {
    if (text.trim().isEmpty) return;
    setState(() {
      globalMessages.add({
        'type': 'text',
        'content': text.trim(),
        'sender': 'You',
        'time': TimeOfDay.now().format(context),
      });
    });
    _controller.clear();
    _scrollToBottom();
  }

  // മീഡിയ / ഫോട്ടോ / വീഡിയോ അയക്കാൻ
  void _sendMediaMessage(String path, String type) {
    setState(() {
      globalMessages.add({
        'type': type, // 'image', 'video', 'audio'
        'content': path,
        'sender': 'You',
        'time': TimeOfDay.now().format(context),
      });
    });
    _scrollToBottom();
  }

  // അറ്റാച്ച്മെന്റ് ബോക്സ് (ഫോട്ടോ, വീഡിയോ, ഓഡിയോ)
  void _showAttachmentSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (BuildContext context) {
        return Container(
          padding: const EdgeInsets.all(16),
          height: 180,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _mediaOption(Icons.photo, 'ഫോട്ടോ', Colors.blue, () async {
                Navigator.pop(context);
                final XFile? image = await _imagePicker.pickImage(source: ImageSource.gallery);
                if (image != null) _sendMediaMessage(image.path, 'image');
              }),
              _mediaOption(Icons.videocam, 'വീഡിയോ (4 മിനിറ്റ്)', Colors.red, () async {
                Navigator.pop(context);
                final XFile? video = await _imagePicker.pickVideo(source: ImageSource.gallery);
                if (video != null) _sendMediaMessage(video.path, 'video');
              }),
              _mediaOption(Icons.mic, 'ഓഡിയോ / വോയ്സ്', Colors.green, () {
                Navigator.pop(context);
                // വോയ്സ് നോട്ട് കോഡ് ഇവിടെ ചേർക്കാം
                _sendMediaMessage('Sample Voice Note', 'audio');
              }),
            ],
          ),
        );
      },
    );
  }

  Widget _mediaOption(IconData icon, String label, Color color, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: color.withValues(alpha: 0.1),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: 8),
          Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('${widget.tharavadName} തറവാട് ഫീഡ് & ചാറ്റ്'),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              itemCount: globalMessages.length,
              padding: const EdgeInsets.all(12),
              itemBuilder: (context, index) {
                final msg = globalMessages[index];
                bool isMe = msg['sender'] == 'You';
                bool isSystem = msg['sender'] == 'System';

                if (isSystem) {
                  return Center(
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 8),
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF3CD),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFFFEEBA)),
                      ),
                      child: Text(
                        msg['content'] ?? '',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF856404),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                }

                return Align(
                  alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    padding: const EdgeInsets.all(10),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                    decoration: BoxDecoration(
                      color: isMe ? Colors.indigo.shade100 : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (msg['type'] == 'text')
                          Text(msg['content'], style: const TextStyle(fontSize: 16))
                        else if (msg['type'] == 'image')
                          const Text('📷 Photo Attached', style: TextStyle(fontWeight: FontWeight.bold))
                        else if (msg['type'] == 'video')
                          const Text('🎥 Video Attached (Up to 4 mins)', style: TextStyle(fontWeight: FontWeight.bold))
                        else
                          const Text('🎤 Audio Note Attached', style: TextStyle(fontWeight: FontWeight.bold)),
                        const SizedBox(height: 4),
                        Text(msg['time'], style: const TextStyle(fontSize: 10, color: Colors.black54)),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          // താഴെയുള്ള ഇൻപുട്ട് ബോക്സും അറ്റാച്ച്മെന്റ് ബട്ടണുകളും
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            color: Colors.white,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.attach_file, color: Colors.indigo),
                  onPressed: () => _showAttachmentSheet(context),
                ),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    onSubmitted: (v) => _sendTextMessage(v),
                    decoration: const InputDecoration(
                      hintText: 'മെസ്സേജ് അല്ലെങ്കിൽ മീഡിയ അയക്കുക...',
                      border: InputBorder.none,
                      isDense: true,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.send, color: Colors.indigo),
                  onPressed: () => _sendTextMessage(_controller.text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
