import 'package:app/domain/educationalLevel.dart';
import 'package:app/domain/opportunity.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'opportunity_repository.g.dart';

class OpportunityRepository {
  const OpportunityRepository(this._firestore);
  final FirebaseFirestore _firestore;

  static String opportunityPath(String id) => 'opportunities/$id';
  static String opportunitiesPath() => 'opportunities';

  Future<List<Opportunity>> fetchOpportunities() async {
    try {
      final query = _firestore.collection(opportunitiesPath())
          .orderBy('name', descending: true)
          .withConverter<Opportunity>(
        fromFirestore: (snapshot, _) {
          final data = snapshot.data();
          if (data == null || data['id'] == null) {
            throw Exception('Documento con datos inválidos detectado: ${snapshot.id}');
          }
          return Opportunity.fromMap(data, snapshot.id);
        },
        toFirestore: (opportunity, _) => opportunity.toMap(),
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
OpportunityRepository opportunityRepository(OpportunityRepositoryRef ref) {
  return OpportunityRepository(FirebaseFirestore.instance);
}
