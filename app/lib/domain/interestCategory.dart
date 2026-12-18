import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

class InterestCategory extends Equatable {
  InterestCategory({
    required this.id,
    required this.name,
    required this.emoji,
  });

  final String id, name, emoji;

  @override
  List<Object?> get props => [
    id,
    name,
    emoji
  ];

  @override
  bool get stringify => true;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is InterestCategory &&
        other.id == id &&
        other.name == name
    ;
  }

  @override
  int get hashCode => id.hashCode ^ name.hashCode;

  @override
  String toString() =>
      'InterestCategory(id: $id, name: $name)';

  factory InterestCategory.fromMap(Map<String, dynamic> data, String id) {
    return InterestCategory(
      id: id,
      name: data['name'] as String? ?? '',
      emoji: data['emoji'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'emoji': emoji,
    };
  }

  InterestCategory copyWith({
    String? id,
    String? name,
    String? emoji,
  }) {
    return InterestCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      emoji: emoji ?? this.emoji,
    );
  }
}