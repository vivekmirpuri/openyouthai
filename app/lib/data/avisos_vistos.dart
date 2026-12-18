import 'package:app/data/auth_repository.dart';
import 'package:app/data/saved_opportunity_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Avisos informativos de Mis oportunidades que, una vez cerrados, ya no
/// vuelven a salir para esta persona (users/{uid}.avisosVistos).
const avisoOrdenOportunidades = 'ordenOportunidades';
const avisoEtiquetasInfojobs = 'etiquetasInfojobs';
const avisoInactivas = 'inactivas';

final avisosVistosProvider = StreamProvider<Set<String>>((ref) {
  final uid = ref.watch(authRepositoryProvider).currentUser?.uid;
  if (uid == null) return Stream.value(const <String>{});
  return ref.watch(savedOpportunityRepositoryProvider).watchAvisosVistos(uid);
});

/// Mientras carga se da por visto: mejor no enseñarlo que hacerlo parpadear.
bool avisoVisto(WidgetRef ref, String aviso) =>
    ref.watch(avisosVistosProvider).valueOrNull?.contains(aviso) ?? true;

/// Si Firestore falla, el aviso vuelve la próxima vez: no se pierde nada.
void marcarAvisoVisto(WidgetRef ref, String aviso) {
  final uid = ref.read(authRepositoryProvider).currentUser?.uid;
  if (uid == null) return;
  ref
      .read(savedOpportunityRepositoryProvider)
      .marcarAvisoVisto(uid, aviso)
      .catchError((Object _) {});
}
