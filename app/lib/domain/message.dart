import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

typedef MessageID = String;

enum MessageQuality { good, bad }

@immutable
class Message extends Equatable {
  Message({
    required this.role,
    required this.content,
    DateTime? date,
    this.quality,
  }) : date = date ?? DateTime.now();

  final String role;
  final String content;
  final DateTime date;
  final String? quality;

  @override
  List<Object?> get props => [role, content, date, quality];

  @override
  bool get stringify => true;

  factory Message.fromMap(Map<String, dynamic> data, String id) {
    final role = data['role'] as String;
    final content = data['content'] as String;
    final date = (data['date'] as Timestamp).toDate();
    final quality = data['quality'] as String?;
    return Message(
      role: role,
      content: content,
      date: date,
      quality: quality,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'role': role,
      'content': content,
      'date': Timestamp.fromDate(date),
      if (quality != null) 'quality': quality,
    };
  }
}
