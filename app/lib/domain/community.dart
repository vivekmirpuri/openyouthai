import 'package:equatable/equatable.dart';

class Community extends Equatable {
  Community({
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

    return other is Community &&
        other.id == id &&
        other.name == name;
  }

  @override
  int get hashCode => id.hashCode ^ name.hashCode;

  @override
  String toString() =>
      'Community(id: $id, name: $name)';

  factory Community.fromMap(Map<String, dynamic> data, String id) {
    return Community(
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

  Community copyWith({
    String? id,
    String? name,
    bool? isSelected,
  }) {
    return Community(
      id: id ?? this.id,
      name: name ?? this.name,
      isSelected: isSelected?? this.isSelected,
    );
  }
}