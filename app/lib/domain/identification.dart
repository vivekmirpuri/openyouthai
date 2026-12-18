import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

class Identification extends Equatable {
  Identification({
    required this.id,
    required this.name,
    this.isSelected = false,
  });

  final String id, name;
  bool isSelected;

  @override
  List<Object?> get props => [
    id,
    name,
  ];

  @override
  bool get stringify => true;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is Identification &&
        other.id == id &&
        other.name == name;
  }

  @override
  int get hashCode => id.hashCode ^ name.hashCode;

  @override
  String toString() =>
      'Identification(id: $id, name: $name)';

  factory Identification.fromMap(Map<String, dynamic> data, String id) {
    return Identification(
      id: id,
      name: data['name'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
    };
  }

  Identification copyWith({
    String? id,
    String? categoryId,
    String? name,
    bool? isSelected,
  }) {
    return Identification(
      id: id ?? this.id,
      name: name ?? this.name,
      isSelected: isSelected?? this.isSelected,
    );
  }
}