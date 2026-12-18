import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

class Interest extends Equatable {
  Interest({
    required this.id,
    required this.categoryId,
    required this.name,
    this.isSelected = false,
  });

  final String id, categoryId, name;
  bool isSelected;

  @override
  List<Object?> get props => [
    id,
    categoryId,
    name,
  ];

  @override
  bool get stringify => true;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is Interest &&
        other.id == id &&
        other.categoryId == categoryId &&
        other.name == name;
  }

  @override
  int get hashCode => id.hashCode ^ name.hashCode;

  @override
  String toString() =>
      'Interest(id: $id, name: $name)';

  factory Interest.fromMap(Map<String, dynamic> data, String id) {
    return Interest(
      id: id,
      categoryId: data['categoryId'] as String? ?? '',
      name: data['name'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'categoryId': categoryId,
      'name': name,
    };
  }

  Interest copyWith({
    String? id,
    String? categoryId,
    String? name,
    bool? isSelected,
  }) {
    return Interest(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      name: name ?? this.name,
      isSelected: isSelected?? this.isSelected,
    );
  }
}