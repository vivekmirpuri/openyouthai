import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

import 'message.dart';

typedef ChatID = String;

@immutable
class Chat extends Equatable {
  const Chat({required this.id, required this.userId, required this.studentId,
    required this.studentName, required this.studentSurnames, required this.title,
    required this.createdate, required this.lastupdate,
    required this.messages, required this.avatar});

  final ChatID id;
  final String userId;
  final String studentId;
  final String studentName;
  final String studentSurnames;
  final String title;
  final DateTime createdate;
  final DateTime lastupdate;
  final List<Message> messages;
  final String avatar;

  @override
  List<Object> get props => [studentId, studentName, studentSurnames, title, createdate, lastupdate, messages, avatar];

  @override
  bool get stringify => true;

  factory Chat.fromMap(Map<String, dynamic> data, String id) {
    final userId = data['userId'] as String? ?? '';
    final studentId = data['studentId'] as String? ?? '';
    final studentName = data['studentName'] as String? ?? '';
    final studentSurnames = data['studentSurnames'] as String? ?? '';
    final title = data['title'] as String? ?? '';

    final createdate = (data['createdate'] as Timestamp?)?.toDate() ?? DateTime.now();
    final lastupdate = (data['lastupdate'] as Timestamp?)?.toDate() ?? DateTime.now();

    final messagesRaw = data['messages'] as List<dynamic>? ?? [];

    final messages = messagesRaw.map((messageData) {
      final map = messageData as Map<String, dynamic>;
      return Message.fromMap(map, map['date'].toString());
    }).toList().reversed.toList();

    final avatar = data['avatar'] as String? ?? '';

    return Chat(
      id: id,
      studentId: studentId,
      studentName: studentName,
      studentSurnames: studentSurnames,
      userId: userId,
      title: title,
      createdate: createdate,
      lastupdate: lastupdate,
      messages: messages,
      avatar: avatar,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'studentId': studentId,
      'studentName': studentName,
      'studentSurnames': studentSurnames,
      'title': title,
      'createdate': Timestamp.fromDate(createdate),
      'lastupdate': Timestamp.fromDate(lastupdate),
      'messages': messages.map((message) => message.toMap()).toList(),
      'avatar': avatar,
    };
  }

  Chat copyWith({
    String? id,
    String? userId,
    String? studentId,
    String? studentName,
    String? studentSurnames,
    String? title,
    DateTime? createDate,
    DateTime? lastupdate,
    List<Message>? messages,
    String? avatar,
  }) {
    return Chat(
      id: id ?? this.id,
      studentId: studentId ?? this.studentId,
      userId: userId ?? this.userId,
      studentName: studentName ?? this.studentName,
      studentSurnames: studentSurnames ?? this.studentSurnames,
      title: title ?? this.title,
      createdate: createDate ?? this.createdate,
      lastupdate: lastupdate ?? this.lastupdate,
      messages: messages ?? this.messages,
      avatar: avatar ?? this.avatar,
    );
  }
}
