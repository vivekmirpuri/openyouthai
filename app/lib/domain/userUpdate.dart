import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

@immutable
class UserUpdate extends Equatable {
  const UserUpdate({
    required this.id,
    required this.userId,
    required this.createDate,
    required this.field,
    required this.from,
    required this.to,
  });

  final String id;
  final String userId;
  final DateTime? createDate;
  final String field;
  final String from;
  final String to;

  @override
  List<Object?> get props => [
    userId,
    createDate,
    field,
    from,
    to
  ];

  @override
  bool get stringify => true;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is UserUpdate && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  @override
  String toString() => 'UserUpdate(id: $id, userId: $userId)';

  factory UserUpdate.fromMap(Map<String, dynamic> data, String id) {
    return UserUpdate(
      id: id,
      userId: data['userId'] as String? ?? '',
      createDate: _timestampToDateTime(data['createDate']),
      field: data['field'] as String? ?? '',
      from: data['from'] as String? ?? '',
      to: data['to'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'createDate': _dateTimeToTimestamp(createDate),
      'field': field,
      'from': from,
      'to': to,
    };
  }

  static DateTime? _timestampToDateTime(dynamic timestamp) {
    if (timestamp == null) return null;
    if (timestamp is Timestamp) return timestamp.toDate();
    if (timestamp is String) return DateTime.tryParse(timestamp);
    return null;
  }

  static dynamic _dateTimeToTimestamp(DateTime? dateTime) {
    if (dateTime == null) return null;
    return Timestamp.fromDate(dateTime);
  }

  UserUpdate copyWith({
    String? id,
    String? userId,
    DateTime? createDate,
    String? field,
    String? from,
    String? to,
  }) {
    return UserUpdate(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      createDate: createDate ?? this.createDate,
      field: field ?? this.field,
      from: from ?? this.from,
      to: to ?? this.to,
    );
  }
}

