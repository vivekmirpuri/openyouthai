import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

@immutable
class EducationalLevel extends Equatable {
  const EducationalLevel({
    required this.id,
    required this.name,
    required this.order,
  });

  final String id;
  final String name;
  final int order;

  @override
  List<Object?> get props => [
    id,
    name,
    order,
  ];

  @override
  bool get stringify => true;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is EducationalLevel &&
        other.id == id &&
        other.name == name &&
        other.order == order;
  }

  @override
  int get hashCode => id.hashCode ^ name.hashCode;

  @override
  String toString() =>
      'EducationalLevel(id: $id, name: $name, order: $order)';

  factory EducationalLevel.fromMap(Map<String, dynamic> data, String id) {
    return EducationalLevel(
      id: id,
      name: data['name'] as String? ?? '',
      order: data['order'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'order': order,
    };
  }

  EducationalLevel copyWith({
    String? id,
    String? name,
    int? order,
  }) {
    return EducationalLevel(
      id: id ?? this.id,
      name: name ?? this.name,
      order: order ?? this.order,
    );
  }
}