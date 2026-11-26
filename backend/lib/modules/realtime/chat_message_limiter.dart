import 'dart:collection';

class ChatMessageLimiter {
  ChatMessageLimiter({
    this.maxMessages = 8,
    this.window = const Duration(seconds: 10),
  });

  final int maxMessages;
  final Duration window;
  final Map<String, Queue<DateTime>> _messagesByUser = {};
  int _checks = 0;

  bool allows(String userId, {DateTime? now}) {
    final current = now ?? DateTime.now().toUtc();
    final recent = _messagesByUser.putIfAbsent(userId, Queue<DateTime>.new);
    while (recent.isNotEmpty && current.difference(recent.first) >= window) {
      recent.removeFirst();
    }

    if (recent.length >= maxMessages) return false;
    recent.addLast(current);

    _checks++;
    if (_checks % 512 == 0) {
      _messagesByUser.removeWhere((_, messages) {
        while (messages.isNotEmpty &&
            current.difference(messages.first) >= window) {
          messages.removeFirst();
        }
        return messages.isEmpty;
      });
    }
    return true;
  }
}
