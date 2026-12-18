import 'package:cloud_firestore/cloud_firestore.dart';

class ContactModel {
  final String email;
  final String name;
  final String surname;
  final String message;
  final String? category;
  final String? originPage;
  final DateTime? createdAt;

  ContactModel({
    required this.email,
    required this.name,
    required this.surname,
    required this.message,
    this.category,
    this.originPage,
    this.createdAt,
  });

  factory ContactModel.fromJson(Map<String, dynamic> json) => ContactModel(
    email: json["email"] ?? '',
    name: json["name"] ?? '',
    surname: json["surname"] ?? '',
    message: json["message"] ?? '',
    category: json["category"],
    originPage: json["originPage"],
    createdAt: (json["createdAt"] as Timestamp?)?.toDate(),
  );

  Map<String, dynamic> toJson() => {
    "email": email,
    "name": name,
    if (surname.isNotEmpty) "surname": surname,
    "message": message,
    if (category != null) "category": category,
    if (originPage != null) "originPage": originPage,
    // No incluimos createdAt aquí,lo añade el repositorio con FieldValue.serverTimestamp()
  };
}
