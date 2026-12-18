import 'package:app/domain/vocacionalCard.dart';
import 'package:app/domain/vocacionalCategory.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'dart:math';

part 'vocacional_repository.g.dart';

class VocacionalRepository {
  const VocacionalRepository(this._firestore);
  final FirebaseFirestore _firestore;

  static String vocacionalCategoryPath(String categoryId) => 'vocacionalCategories/$categoryId';
  static String vocacionalsCategoryPath() => 'vocacionalCategories';
  static String vocacionalsCardPath() => 'vocacionalCards';

  Future<VocacionalCategory?> fetchVocacionalCategory({required String vocacionalCategoryId}) async {
    final doc = await _firestore.doc(vocacionalCategoryPath(vocacionalCategoryId)).withConverter<VocacionalCategory>(
      fromFirestore: (snapshot, _) =>
          VocacionalCategory.fromMap(snapshot.data()!, snapshot.id),
      toFirestore: (vocacionalCategory, _) => vocacionalCategory.toMap(),
    ).get();
    return doc.data();
  }

  Stream<VocacionalCategory?> queryVocacionalCategoryById({required String vocacionalCategoryId}) {
    return _firestore.doc(vocacionalCategoryPath(vocacionalCategoryId)).withConverter<VocacionalCategory>(
      fromFirestore: (snapshot, _) =>
          VocacionalCategory.fromMap(snapshot.data()!, snapshot.id),
      toFirestore: (vocacionalCategory, _) => vocacionalCategory.toMap(),
    )
        .snapshots()
        .map((snapshot) => snapshot.data());
  }

  Future<List<VocacionalCategory>> fetchVocacionalCategories() async {
    try {
      final query = _firestore.collection(vocacionalsCategoryPath())
          .orderBy('category', descending: true)
          .withConverter<VocacionalCategory>(
        fromFirestore: (snapshot, _) {
          final data = snapshot.data();
          if (data == null || data['id'] == null) {
            throw Exception('Documento con datos inválidos detectado: ${snapshot.id}');
          }
          return VocacionalCategory.fromMap(data, snapshot.id);
        },
        toFirestore: (vocacionalCategory, _) => vocacionalCategory.toMap(),
      );

      final querySnapshot = await query.get();

      return querySnapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      print('Error fetching vocacionalCategories: $e');
      throw Exception('Failed to fetch vocacionalCategories');
    }
  }

  Future<List<VocacionalCard>> fetchVocacionalCards() async {
    try {
      final query = _firestore.collection(vocacionalsCardPath())
          .withConverter<VocacionalCard>(
        fromFirestore: (snapshot, _) {
          final data = snapshot.data();
          if (data == null || data['tagName'] == null) {
            throw Exception('Documento con datos inválidos detectado: ${snapshot.id}');
          }
          return VocacionalCard.fromMap(data, snapshot.id);
        },
        toFirestore: (vocacionalCard, _) => vocacionalCard.toMap(),
      );

      final querySnapshot = await query.get();

      final vocacionalCards = querySnapshot.docs.map((doc) => doc.data()).toList();
      vocacionalCards.shuffle(Random());

      return vocacionalCards;
    } catch (e) {
      print('Error fetching vocacionalCards: $e');
      throw Exception('Failed to fetch vocacionalCards');
    }
  }

}


@Riverpod(keepAlive: false)
VocacionalRepository vocacionalRepository(VocacionalRepositoryRef ref) {
  return VocacionalRepository(FirebaseFirestore.instance);
}
