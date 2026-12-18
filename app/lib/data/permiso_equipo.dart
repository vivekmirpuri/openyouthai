import 'package:app/constants/proyectos.dart';
import 'package:app/data/auth_repository.dart';
import 'package:app/data/saved_opportunity_repository.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// «Permitir que vean mis oportunidades» (Figma 14): el equipo de orientación
/// siempre ve lo que envía; con el permiso, también lo que añade el joven.
final permisoEquipoProvider =
    StreamProvider<({bool tieneEquipo, bool permitido})>((ref) {
  // La sesión, no currentUser: en un ordenador compartido cambia sin recargar.
  final uid = ref.watch(authStateChangesProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value((tieneEquipo: false, permitido: false));
  return ref.watch(savedOpportunityRepositoryProvider).watchPermisoEquipo(uid);
});

/// proyectos/{p}/ambitos/{centro o municipio}/participantes/{uid}: la
/// vinculación de un/a joven con su equipo (ambitoDelJoven en functions);
/// null sin equipo.
String? rutaVinculacion(String uid, Map<String, dynamic> d) {
  final id = switch (d['proyecto']) {
    impulsaCentros => (d['centroIds'] as List?)?.firstOrNull,
    impulsaEmpleoJoven => d['municipioId'],
    _ => null,
  };
  if (d['role'] != 'Joven' || d['removed'] == true || id is! String) return null;
  return 'proyectos/${d['proyecto']}/ambitos/$id/participantes/$uid';
}

final _rutaVinculacionProvider = StreamProvider.autoDispose<String?>((ref) {
  final uid = ref.watch(authStateChangesProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(null);
  return FirebaseFirestore.instance
      .doc('users/$uid')
      .snapshots()
      .map((u) => rutaVinculacion(uid, u.data() ?? const {}))
      .distinct();
});

/// La solicitud del/de la joven a su equipo (Figma 15–15c y Mi perfil
/// P-J11/P-J12/P-J16): su vinculación; null sin equipo. Al cambiar de centro
/// cambia la ruta y Riverpod pasa a escuchar la nueva.
final vinculacionJovenProvider =
    StreamProvider.autoDispose<Map<String, dynamic>?>((ref) {
  final ruta = ref.watch(_rutaVinculacionProvider).valueOrNull;
  if (ruta == null) return Stream.value(null);
  return FirebaseFirestore.instance.doc(ruta).snapshots().map((v) => v.data());
});
