import 'package:app/domain/community.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'community_repository.g.dart';

class CommunityRepository {
  const CommunityRepository(this._firestore);
  final FirebaseFirestore _firestore;

  static String communityPath(String id) => 'communities/$id';
  static String communitiesPath() => 'communities';

  Future<List<Community>> fetchCommunities() async {
    try {
      final query = _firestore.collection(communitiesPath())
          .orderBy('name', descending: true)
          .withConverter<Community>(
        fromFirestore: (snapshot, _) {
          final data = snapshot.data();
          if (data == null || data['id'] == null) {
            throw Exception('Documento con datos inválidos detectado: ${snapshot.id}');
          }
          return Community.fromMap(data, snapshot.id);
        },
        toFirestore: (community, _) => community.toMap(),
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
CommunityRepository communityRepository(CommunityRepositoryRef ref) {
  return CommunityRepository(FirebaseFirestore.instance);
}
