import 'package:app/domain/educationalLevel.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'educational_level_repository.g.dart';

class EducationalLevelRepository {
  const EducationalLevelRepository(this._firestore);
  final FirebaseFirestore _firestore;

  static String educationLevelPath(String id) => 'educationLevel/$id';
  static String educationLevelsPath() => 'educationLevel';

  Future<List<EducationalLevel>> fetchEducationalLevels() async {
    try {
      final query = _firestore.collection(educationLevelsPath())
          .orderBy('order', descending: false)
          .withConverter<EducationalLevel>(
        fromFirestore: (snapshot, _) {
          final data = snapshot.data();
          if (data == null || data['id'] == null) {
            throw Exception('Documento con datos inválidos detectado: ${snapshot.id}');
          }
          return EducationalLevel.fromMap(data, snapshot.id);
        },
        toFirestore: (educationLevel, _) => educationLevel.toMap(),
      );

      final querySnapshot = await query.get();

      return querySnapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      print('Error fetching educationLevel: $e');
      throw Exception('Failed to fetch educationLevel');
    }
  }
}


@Riverpod(keepAlive: true)
EducationalLevelRepository educationalLevelRepository(EducationalLevelRepositoryRef ref) {
  return EducationalLevelRepository(FirebaseFirestore.instance);
}
