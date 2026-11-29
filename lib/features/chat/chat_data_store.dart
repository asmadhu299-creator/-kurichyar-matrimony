/// In-memory session message store for simple chat fallback (starts empty).
class ChatDataStore {
  static final List<Map<String, dynamic>> messages = [];

  static void clear() {
    messages.clear();
  }
}

List<Map<String, dynamic>> get globalMessages => ChatDataStore.messages;
