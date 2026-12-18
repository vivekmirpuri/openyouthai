
import 'package:app/models/contact_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'contact_repository.g.dart';

class ContactRepository {
  final FirebaseFirestore _firestore;

  ContactRepository(this._firestore);

  static String contactsPath() => 'contacts';

  Future<void> submitContact(ContactModel contact) async {
    await _firestore.collection(ContactRepository.contactsPath()).add({
      ...contact.toJson(),
      'createdAt': FieldValue.serverTimestamp(),
    });
  }
}

@riverpod
ContactRepository contactRepository(Ref ref) {
  return ContactRepository(FirebaseFirestore.instance);
}