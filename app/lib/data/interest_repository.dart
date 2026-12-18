import 'package:app/domain/interest.dart';
import 'package:app/domain/interestCategory.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'interest_repository.g.dart';

class InterestRepository {
  const InterestRepository(this._firestore);
  final FirebaseFirestore _firestore;

  static String interestCategoryPath(String id) => 'interestsCategories/$id';
  static String interestCategoriesPath() => 'interestsCategories';
  static String interestPath(String id) => 'interests/$id';
  static String interestsPath() => 'interests';

  Future<List<InterestCategory>> fetchInterestsCategories() async {
    try {
      final query = _firestore.collection(interestCategoriesPath())
          .orderBy('name', descending: false)
          .withConverter<InterestCategory>(
        fromFirestore: (snapshot, _) {
          final data = snapshot.data();
          if (data == null || data['id'] == null) {
            throw Exception('Documento con datos inválidos detectado: ${snapshot.id}');
          }
          return InterestCategory.fromMap(data, snapshot.id);
        },
        toFirestore: (category, _) => category.toMap(),
      );

      final querySnapshot = await query.get();

      return querySnapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      print('Error fetching interestsCategory: $e');
      throw Exception('Failed to fetch interestsCategory');
    }
  }

  Future<List<Interest>> fetchInterests() async {
    try {
      final query = _firestore.collection(interestsPath())
          .orderBy('name', descending: false)
          .withConverter<Interest>(
        fromFirestore: (snapshot, _) {
          final data = snapshot.data();
          if (data == null || data['id'] == null) {
            throw Exception('Documento con datos inválidos detectado: ${snapshot.id}');
          }
          return Interest.fromMap(data, snapshot.id);
        },
        toFirestore: (interest, _) => interest.toMap(),
      );

      final querySnapshot = await query.get();

      return querySnapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      print('Error fetching interestsCategory: $e');
      throw Exception('Failed to fetch interest');
    }
  }
}


@Riverpod(keepAlive: true)
InterestRepository interestRepository(InterestRepositoryRef ref) {
  return InterestRepository(FirebaseFirestore.instance);
}
