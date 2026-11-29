import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'chat_data_store.dart';
import 'widgets/chat_attachment_sheet.dart';
import 'widgets/chat_message_bubble.dart';

class ChatRoomScreen extends StatefulWidget {
  final String tharavadName;
  const ChatRoomScreen({super.key, this.tharavadName = 'തറവാട്'});
  @override
  State<ChatRoomScreen> createState() => _ChatRoomScreenState();
}

typedef ChatScreen = ChatRoomScreen;

class _ChatRoomScreenState extends State<ChatRoomScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _imagePicker = ImagePicker();

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _sendMessage(String content, String type) {
    if (content.trim().isEmpty) return;
    setState(() {
      globalMessages.add({'type': type, 'content': content.trim(), 'sender': 'You', 'time': TimeOfDay.now().format(context)});
    });
    if (type == 'text') _controller.clear();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.tharavadName} ഫീഡ് & ചാറ്റ്'), backgroundColor: Colors.indigo, foregroundColor: Colors.white),
      body: Column(
        children: [
          Expanded(
            child: globalMessages.isEmpty
                ? const Center(child: Text('നിലവിൽ വിവരങ്ങൾ ലഭ്യമല്ല', style: TextStyle(color: Colors.grey, fontSize: 15)))
                : ListView.builder(
                    controller: _scrollController,
                    itemCount: globalMessages.length,
                    padding: const EdgeInsets.all(12),
                    itemBuilder: (_, i) => ChatMessageBubble(msg: globalMessages[i]),
                  ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            color: Colors.white,
            child: Row(
              children: [
                IconButton(
                  icon: const Icon(Icons.attach_file, color: Colors.indigo),
                  onPressed: () => ChatAttachmentSheet.show(
                    context,
                    imagePicker: _imagePicker,
                    onSendMedia: (path, type) => _sendMessage(path, type),
                  ),
                ),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    onSubmitted: (v) => _sendMessage(v, 'text'),
                    decoration: const InputDecoration(hintText: 'മെസ്സേജ് എഴുതുക...', border: InputBorder.none, isDense: true),
                  ),
                ),
                IconButton(icon: const Icon(Icons.send, color: Colors.indigo), onPressed: () => _sendMessage(_controller.text, 'text')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
