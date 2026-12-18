import 'package:app/constants/proyectos.dart';
import 'package:app/data/auth_repository.dart';
import 'package:app/domain/job_offer.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'saved_opportunity_repository.g.dart';

/// "Mis oportunidades" de una persona joven: users/{uid}/opportunities/{id}.
///
/// El id del documento es el id de la oferta de InfoJobs, así que guardar dos
/// veces la misma oferta no duplica nada y saber si ya está guardada es leer
/// los ids de la colección.
class SavedOpportunityRepository {
  const SavedOpportunityRepository(this._firestore);
  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> _collection(String uid) =>
      _firestore.collection('users').doc(uid).collection('opportunities');

  Stream<Set<String>> watchSavedIds(String uid) {
    return _collection(uid).snapshots().map(
          (snapshot) => snapshot.docs.map((doc) => doc.id).toSet(),
        );
  }

  /// Todas las oportunidades, ya ordenadas por el orden personalizado. El
  /// filtrado por pestaña y por tipo se hace en memoria: son pocas y así no
  /// hacen falta índices compuestos ni una consulta por combinación de filtros.
  Stream<List<SavedOpportunity>> watchOpportunities(String uid) {
    return _collection(uid).snapshots().map((snapshot) {
      final items = snapshot.docs
          .map((doc) => SavedOpportunity.fromMap(doc.data(), doc.id))
          .toList();
      items.sort((a, b) => a.order.compareTo(b.order));
      return items;
    });
  }

  Future<void> saveJobOffer(String uid, JobOffer offer) =>
      _guardarAlFinal(uid, offer.id, offer.toSavedOpportunity());

  /// Completa una oferta ya guardada con su detalle (JobOffer.detalleGuardado).
  Future<void> addJobOfferDetail(
          String uid, String id, Map<String, dynamic> data) =>
      _collection(uid).doc(id).set(data, SetOptions(merge: true));

  /// Una formación del buscador (04). Su id (titulo@centro@modalidad) hace de
  /// id del documento, como el de InfoJobs en las ofertas: no se duplica.
  Future<void> saveTraining(String uid, String id, Map<String, dynamic> data) =>
      _guardarAlFinal(uid, id, data);

  Future<void> _guardarAlFinal(
      String uid, String id, Map<String, dynamic> data) async {
    // Se guarda al final de la lista para no alterar el orden que ya tenga.
    final existing = await _collection(uid).count().get();
    final position = existing.count ?? 0;

    await _collection(uid).doc(id).set({
      ...data,
      'order': position,
      'savedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Alta de una oportunidad creada a mano (frame 06). El id lo pone Firestore
  /// porque, a diferencia de las de InfoJobs, no hay un id de oferta del que
  /// tirar para evitar duplicados.
  Future<String> createCustom(String uid, Map<String, dynamic> data) async {
    final existing = await _collection(uid).count().get();
    final doc = _collection(uid).doc();
    await doc.set({
      ...data,
      'order': existing.count ?? 0,
      'savedAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  /// Edición de una oportunidad ya guardada. Se respetan `order`, `status`
  /// y `savedAt`: son del documento, no del formulario.
  Future<void> updateCustom(String uid, String id, Map<String, dynamic> data) {
    return _collection(uid).doc(id).set(data, SetOptions(merge: true));
  }

  /// Cambia el estado (14b). Al volver a activa se borra la fecha y la
  /// tarjeta recupera su "Guardado el …" original.
  Future<void> setStatus(String uid, String id, OpportunityStatus status) {
    return _collection(uid).doc(id).update({
      'status': status.key,
      'statusAt': status.activa ? '' : DateTime.now().toIso8601String(),
    });
  }

  /// Intercambia la posición de dos oportunidades (flechas ↑ y ↓ del diseño).
  Future<void> swapOrder(String uid, SavedOpportunity a, SavedOpportunity b) {
    final batch = _firestore.batch();
    batch.update(_collection(uid).doc(a.id), {'order': b.order});
    batch.update(_collection(uid).doc(b.id), {'order': a.order});
    return batch.commit();
  }

  /// Orden nuevo tras arrastrar una tarjeta: solo se escriben las que cambian.
  Future<void> setOrders(String uid, Map<String, int> orders) {
    final batch = _firestore.batch();
    orders.forEach((id, order) =>
        batch.update(_collection(uid).doc(id), {'order': order}));
    return batch.commit();
  }

  /// "08 · COMPARTIR con orientador/a". El correo solo sirve para encontrar a
  /// la persona orientadora: la función envía a la dirección que tiene en
  /// YoüthAI y marca la oportunidad como compartida. Devuelve su nombre.
  Future<String> shareWithOrientator({
    required String opportunityId,
    required String email,
    String message = '',
  }) async {
    final result = await FirebaseFunctions.instanceFor(region: 'us-central1')
        .httpsCallable('shareOpportunityWithOrientator')
        .call({
      'opportunityId': opportunityId,
      'email': email.trim(),
      'message': message.trim(),
    });
    return (result.data as Map?)?['orientatorName'] as String? ?? '';
  }

  /// Quitar de «Guardadas» (orientador/a, OS03). El/la joven no borra:
  /// cambia el estado.
  Future<void> delete(String uid, String id) => _collection(uid).doc(id).delete();

  /// «Deshacer» tras [delete].
  Future<void> restore(String uid, String id, Map<String, dynamic> data) =>
      _collection(uid).doc(id).set(data);

  Future<void> markAsSeen(String uid, String id) {
    return _collection(uid).doc(id).update({'isNew': false});
  }

  /// Avisos informativos cerrados con "Entendido" (users/{uid}.avisosVistos):
  /// se recuerdan por persona, no por dispositivo.
  Stream<Set<String>> watchAvisosVistos(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((doc) =>
        <String>{
          ...?(doc.data()?['avisosVistos'] as List?)?.whereType<String>()
        });
  }

  Future<void> marcarAvisoVisto(String uid, String aviso) {
    return _firestore.collection('users').doc(uid).set({
      'avisosVistos': FieldValue.arrayUnion([aviso]),
    }, SetOptions(merge: true));
  }

  /// «Tu equipo de orientación» (14, 14d): lo tiene quien participa en un
  /// proyecto; el permiso de ver sus oportunidades está apagado hasta que el
  /// joven lo activa.
  Stream<({bool tieneEquipo, bool permitido})> watchPermisoEquipo(String uid) {
    return _firestore.collection('users').doc(uid).snapshots().map((doc) {
      final datos = doc.data() ?? const <String, dynamic>{};
      return (
        tieneEquipo: nombreProyecto.containsKey(datos['proyecto']),
        permitido: datos['equipoVeOportunidades'] == true,
      );
    });
  }

  Future<void> setPermisoEquipo(String uid, bool permitido) {
    return _firestore.collection('users').doc(uid).set(
        {'equipoVeOportunidades': permitido}, SetOptions(merge: true));
  }

  /// Cierra el aviso de plazo (01c) de estas oportunidades.
  Future<void> dismissDeadlineReminder(String uid, Iterable<String> ids) {
    final batch = _firestore.batch();
    for (final id in ids) {
      batch.update(
          _collection(uid).doc(id), {'deadlineReminderDismissed': true});
    }
    return batch.commit();
  }
}

@Riverpod(keepAlive: true)
SavedOpportunityRepository savedOpportunityRepository(
    SavedOpportunityRepositoryRef ref) {
  return SavedOpportunityRepository(FirebaseFirestore.instance);
}

/// Ids de oferta ya guardadas. Al venir de un snapshot, la tarjeta pasa a
/// "Añadido" sola, sin recargar la búsqueda.
@riverpod
Stream<Set<String>> savedOpportunityIds(SavedOpportunityIdsRef ref) {
  // Se observa el estado de sesión para que al iniciar sesión (o cerrarla) la
  // lista de guardadas se reenganche sola.
  final uid = ref.watch(authStateChangesProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(const <String>{});
  return ref.watch(savedOpportunityRepositoryProvider).watchSavedIds(uid);
}

/// La lista completa de Mis oportunidades, en tiempo real.
@riverpod
Stream<List<SavedOpportunity>> savedOpportunities(SavedOpportunitiesRef ref) {
  final uid = ref.watch(authStateChangesProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(const <SavedOpportunity>[]);
  return ref.watch(savedOpportunityRepositoryProvider).watchOpportunities(uid);
}
