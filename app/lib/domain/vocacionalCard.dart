import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

@immutable
class VocacionalCard extends Equatable {
  const VocacionalCard({
    required this.id,
    required this.tagName,
    required this.vocacionalCategory,
    required this.emoji,
    required this.image,
    required this.unicode,
    required this.selected,
    required this.swipeDirection,
  });

  final String id;
  final String tagName;
  final String vocacionalCategory;
  final String emoji;
  final String image;
  final String unicode;
  final bool selected;
  final String swipeDirection;

  @override
  List<Object?> get props => [
    id,
    tagName,
    vocacionalCategory,
    emoji,
    image,
    unicode,
    selected,
    swipeDirection,
  ];

  @override
  bool get stringify => true;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is VocacionalCard &&
        other.id == id &&
        other.tagName == tagName;
  }

  @override
  int get hashCode => id.hashCode ^ tagName.hashCode;

  @override
  String toString() =>
      'VocacionalCard(id: $id, tagName: $tagName, category: $vocacionalCategory)';

  factory VocacionalCard.fromMap(Map<String, dynamic> data, String id) {
    return VocacionalCard(
      id: id,
      tagName: data['tagName'] as String? ?? '',
      vocacionalCategory: data['vocacionalCategory'] as String? ?? '',
      image: data['image'] as String? ?? '',
      emoji: data['Emoji'] as String? ?? '',
      unicode: data['Unicode'] as String? ?? '',
      selected: data['selected'] as bool? ?? false,
      swipeDirection: data['swipeDirection'] as String? ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tagName': tagName,
      'vocacionalCategory': vocacionalCategory,
      'Emoji': emoji,
      'image': image,
      'Unicode': unicode,
      'selected': selected,
      'swipeDirection': swipeDirection,
    };
  }

  VocacionalCard copyWith({
    String? id,
    String? tagName,
    String? vocacionalCategory,
    String? emoji,
    String? image,
    String? unicode,
    bool? selected,
    String? swipeDirection,
  }) {
    return VocacionalCard(
      id: id ?? this.id,
      tagName: tagName ?? this.tagName,
      vocacionalCategory: vocacionalCategory ?? this.vocacionalCategory,
      emoji: emoji ?? this.emoji,
      image: image ?? this.image,
      unicode: unicode ?? this.unicode,
      selected: selected ?? this.selected,
      swipeDirection: swipeDirection ?? this.swipeDirection,
    );
  }

  VocacionalCard toggleSelected() {
    return copyWith(selected: !selected);
  }
}