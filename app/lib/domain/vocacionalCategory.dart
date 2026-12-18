import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

@immutable
class VocacionalCategory extends Equatable {
  const VocacionalCategory({
    required this.id,
    required this.category,
    required this.color,
    required this.text1,
    required this.text2,
    required this.text3,
    required this.percentage,
    required this.totalSelected,
  });

  final String id;
  final String category;
  final String color;
  final String text1;
  final String text2;
  final String text3;
  final double percentage;
  final int totalSelected;

  @override
  List<Object?> get props => [
    category,
    color,
    text1,
    text2,
    text3,
    percentage,
    totalSelected
  ];

  @override
  bool get stringify => true;

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;

    return other is VocacionalCategory && other.id == id && other.category == category;
  }

  @override
  int get hashCode => id.hashCode ^ category.hashCode;

  @override
  String toString() => 'VocacionalCategory(id: $id, category: $category)';

  factory VocacionalCategory.fromMap(Map<String, dynamic> data, String id) {
    return VocacionalCategory(
      id: id,
      category: data['category'] as String? ?? '',
      color: data['color'] as String? ?? '',
      text1: data['text1'] as String? ?? '',
      text2: data['text2'] as String? ?? '',
      text3: data['text3'] as String? ?? '',
      percentage: data['percentage'] as double? ?? 0.0,
      totalSelected: data['totalSelected'] as int? ?? 0,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'category': category,
      'color': color,
      'text1': text1,
      'text2': text2,
      'text3': text3,
      'percentage': percentage,
      'totalSelected': totalSelected,
    };
  }

  VocacionalCategory copyWith({
    String? id,
    String? category,
    String? color,
    String? text1,
    String? text2,
    String? text3,
    double? percentage,
    int? totalSelected,
  }) {
    return VocacionalCategory(
      id: id ?? this.id,
      category: category ?? this.category,
      color: color ?? this.color,
      text1: text1 ?? this.text1,
      text2: text2 ?? this.text2,
      text3: text3 ?? this.text3,
      percentage: percentage ?? this.percentage,
      totalSelected: totalSelected ?? this.totalSelected,
    );
  }
}

