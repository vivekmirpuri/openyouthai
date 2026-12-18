import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

class Opportunity extends Equatable {
  Opportunity({
    required this.id,
    required this.name,
    this.isSelected = false,
  });

  final String id;
  final String name;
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

    return other is Opportunity &&
        other.id == id &&
        other.name == name;
  }

  @override
  int get hashCode => id.hashCode ^ name.hashCode;

  @override
  String toString() =>
      'Opportunity(id: $id, name: $name)';

  factory Opportunity.fromMap(Map<String, dynamic> data, String id) {
    return Opportunity(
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

  Opportunity copyWith({
    String? id,
    String? name,
    bool? isSelected,
  }) {
    return Opportunity(
      id: id ?? this.id,
      name: name ?? this.name,
      isSelected: isSelected?? this.isSelected,
    );
  }
}