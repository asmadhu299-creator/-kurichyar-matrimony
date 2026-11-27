import 'package:flutter/material.dart';

/// 💬 Chat Input Field Widget with Attachments, Voice Mic, and Emoji triggers
class ChatInputFieldWidget extends StatefulWidget {
  final ValueChanged<String>? onSendMessage;
  final Function(String mediaType)? onMediaSelect;
  final VoidCallback? onMicTap;
  final VoidCallback? onEmojiTap;
  final String hintText;
  final Color primaryColor;

  const ChatInputFieldWidget({
    super.key,
    this.onSendMessage,
    this.onMediaSelect,
    this.onMicTap,
    this.onEmojiTap,
    this.hintText = 'മെസ്സേജ് അല്ലെങ്കിൽ മീഡിയ അയക്കുക...',
    this.primaryColor = Colors.indigo,
  });

  @override
  State<ChatInputFieldWidget> createState() => _ChatInputFieldWidgetState();
}

class _ChatInputFieldWidgetState extends State<ChatInputFieldWidget> {
  final TextEditingController _messageController = TextEditingController();

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  // ഫോട്ടോ, വീഡിയോ അല്ലെങ്കിൽ അറ്റാച്ച്മെന്റ് ഓപ്ഷനുകൾ കാണിക്കാനുള്ള ഫങ്ഷൻ
  void _showAttachmentSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (BuildContext ctx) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'മീഡിയ തിരഞ്ഞെടുക്കുക (Select Media)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  // 1. ഫോട്ടോ (Photo)
                  _attachmentOption(
                    icon: Icons.photo,
                    label: 'Photo',
                    color: Colors.blue,
                    onTap: () {
                      Navigator.pop(ctx);
                      widget.onMediaSelect?.call('PHOTO');
                    },
                  ),
                  // 2. വീഡിയോ (Video - 3-4 mins)
                  _attachmentOption(
                    icon: Icons.videocam,
                    label: 'Video (3-4 mins)',
                    color: Colors.red,
                    onTap: () {
                      Navigator.pop(ctx);
                      widget.onMediaSelect?.call('VIDEO');
                    },
                  ),
                  // 3. ഡോക്യുമെന്റ് / ഫയൽ
                  _attachmentOption(
                    icon: Icons.insert_drive_file,
                    label: 'Document',
                    color: Colors.orange,
                    onTap: () {
                      Navigator.pop(ctx);
                      widget.onMediaSelect?.call('DOCUMENT');
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  Widget _attachmentOption({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 26,
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }

  void _handleSend() {
    final text = _messageController.text.trim();
    if (text.isNotEmpty) {
      widget.onSendMessage?.call(text);
      _messageController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 4,
            offset: const Offset(0, -1),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            // 1. ഇമോജി & സ്റ്റിക്കർ ബട്ടൺ
            IconButton(
              icon: const Icon(Icons.emoji_emotions_outlined, color: Colors.grey),
              onPressed: () {
                widget.onEmojiTap?.call();
              },
            ),

            // 2. അറ്റാച്ച്മെന്റ് ബട്ടൺ (ഫോട്ടോ, വീഡിയോ എന്നിവയ്ക്ക്)
            IconButton(
              icon: const Icon(Icons.attach_file, color: Colors.grey),
              onPressed: () => _showAttachmentSheet(context),
            ),

            // 3. ടെക്സ്റ്റ് മെസ്സേജ് ടൈപ്പ് ചെയ്യുന്ന ബോക്സ്
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(24),
                ),
                child: TextField(
                  controller: _messageController,
                  textCapitalization: TextCapitalization.sentences,
                  onSubmitted: (_) => _handleSend(),
                  decoration: InputDecoration(
                    hintText: widget.hintText,
                    hintStyle: TextStyle(fontSize: 14, color: Colors.grey.shade500),
                    border: InputBorder.none,
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                  ),
                ),
              ),
            ),

            // 4. വോയ്സ് നോട്ട് / മൈക്ക് ബട്ടൺ
            IconButton(
              icon: Icon(Icons.mic, color: widget.primaryColor),
              onPressed: () {
                widget.onMicTap?.call();
              },
            ),

            // 5. സെൻഡ് (Send) ബട്ടൺ
            IconButton(
              icon: Icon(Icons.send_rounded, color: widget.primaryColor),
              onPressed: _handleSend,
            ),
          ],
        ),
      ),
    );
  }
}
