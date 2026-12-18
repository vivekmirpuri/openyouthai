import 'package:app/domain/identification.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'identification_repository.g.dart';

class IdentificationRepository {
  const IdentificationRepository(this._firestore);
  final FirebaseFirestore _firestore;

  static String identificationPath(String id) => 'identifications/$id';
  static String identificationsPath() => 'identifications';


  Future<List<Identification>> fetchIdentifications() async {
    try {
      final query = _firestore.collection(identificationsPath())
          .orderBy('name', descending: false)
          .withConverter<Identification>(
        fromFirestore: (snapshot, _) {
          final data = snapshot.data();
          if (data == null || data['id'] == null) {
            throw Exception('Documento con datos inválidos detectado: ${snapshot.id}');
          }
          return Identification.fromMap(data, snapshot.id);
        },
        toFirestore: (identification, _) => identification.toMap(),
      );

      final querySnapshot = await query.get();

      return querySnapshot.docs.map((doc) => doc.data()).toList();
    } catch (e) {
      print('Error fetching identifications: $e');
      throw Exception('Failed to fetch identification');
    }
  }
}


@Riverpod(keepAlive: true)
IdentificationRepository identificationRepository(IdentificationRepositoryRef ref) {
  return IdentificationRepository(FirebaseFirestore.instance);
}
