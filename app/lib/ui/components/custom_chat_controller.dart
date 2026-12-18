import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:flutter_chat_core/flutter_chat_core.dart';

class CustomChatController extends ChatController {
  final List<Message> _messages;
  final _controller = StreamController<ChatOperation>.broadcast();

  CustomChatController({List<Message>? messages}) : _messages = messages ?? [] {
    _formatMessages();
  }

  @override
  List<Message> get messages => List.unmodifiable(_messages);

  @override
  Stream<ChatOperation> get operationsStream => _controller.stream;

  void _notify(ChatOperation operation) {
    _controller.add(operation);
  }

  void _formatMessages() {
    final uniqueMessages = <String>{};
    final deduplicated = _messages.where((message) {
      final textMessage = message as TextMessage;
      final key = '${textMessage.authorId}-${textMessage.text}-${textMessage.createdAt}';
      return uniqueMessages.add(key);
    }).toList();

    deduplicated.sort((a, b) {
      final aDate = a.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = b.createdAt ?? DateTime.fromMillisecondsSinceEpoch(0);
      return aDate.compareTo(bDate);
    });

    _messages
      ..clear()
      ..addAll(deduplicated);
  }

  @override
  Future<void> insertAllMessages(List<Message> messages, {int? index}) async {
    final insertIndex = index ?? 0;
    _messages.insertAll(insertIndex, messages);
    _formatMessages();
    _notify(ChatOperation.insertAll(messages, insertIndex));
  }

  @override
  Future<void> insertMessage(Message message, {int? index}) async {
    if (!_existSameMessage(message)) {
      _messages.add(message);
      _formatMessages();

      final insertIndex = _messages.length - 1;
      _notify(ChatOperation.insert(message, insertIndex));
    }
  }

  bool _existSameMessage(Message message) {
    if (_messages.isEmpty || _messages.length == 1) return false;
    final last = _messages.last;
    return last.authorId == message.authorId && last is TextMessage && message is TextMessage && last.text == message.text;
  }

  @override
  Future<void> removeMessage(Message message) async {
    final index = _messages.indexWhere((m) => m.id == message.id);
    if (index != -1) {
      _messages.removeAt(index);
      _notify(ChatOperation.remove(message, index));
    }
  }

  Future<void> removeMessageAt(int index) async {
    final message = _messages[index];
    _messages.removeAt(index);
    _notify(ChatOperation.remove(message, index));
  }

  @override
  Future<void> setMessages(List<Message> messages) async {
    _messages
      ..clear()
      ..addAll(messages);
    _formatMessages();
    _notify(ChatOperation.set(messages));
  }

  @override
  Future<void> updateMessage(Message oldMessage, Message newMessage) async {
    final index = _messages.indexWhere((m) => m.id == oldMessage.id);
    if (index != -1) {
      _messages[index] = newMessage;
      _formatMessages();
      _notify(ChatOperation.update(oldMessage, newMessage, index));
    }
  }

  @override
  void dispose() {
    _controller.close();
  }
}
