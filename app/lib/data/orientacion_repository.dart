import 'dart:async';

import 'package:app/data/auth_repository.dart';
import 'package:app/domain/orientacion.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Lo que el equipo de orientación lee y escribe (Figma OS01–OS13). Las
/// vinculaciones y los envíos los crean las funciones; desde aquí solo se
/// cambia el estado de una vinculación, se quita un envío propio y se
/// escriben las notas privadas.
class OrientacionRepository {
  OrientacionRepository(this._firestore);

  final FirebaseFirestore _firestore;
  final _functions = FirebaseFunctions.instanceFor(region: 'us-central1');

  Stream<AmbitoOrientador?> watchAmbito(String uid) => _firestore
      .collection('users')
      .doc(uid)
      .snapshots()
      .map((doc) => doc.data() == null
          ? null
          : AmbitoOrientador.deUsuario(uid, doc.data()!));

  /// Todos los participantes de sus ámbitos (una consulta por centro o
  /// municipio); el filtrado y el orden van en memoria.
  // shortcut: sin límite ni paginación en Firestore (decenas por equipo); con cientos, paginar con orderBy e índice.
  Stream<List<Participante>> watchParticipantes(AmbitoOrientador yo) =>
      combinarListas([
        for (final ambito in yo.ambitos)
          _firestore
              .collection('${yo.ruta(ambito)}/participantes')
              .snapshots()
              .map((s) => [
                    for (final d in s.docs)
                      Participante.fromMap({...d.data(), 'uid': d.id}),
                  ]),
      ]);

  /// Validar, rechazar, desactivar o volver a activar (OS09, OS11–OS13).
  Future<void> cambiarEstado(
          Participante p, EstadoVinculacion estado, AmbitoOrientador yo) =>
      _firestore.doc(p.ruta).update({
        'estado': estado.key,
        'estadoEl': FieldValue.serverTimestamp(),
        'estadoPor': yo.uid,
        'estadoPorNombre': yo.nombre,
        if (estado == EstadoVinculacion.activa)
          'vinculadaDesde': FieldValue.serverTimestamp(),
      });

  /// Lo enviado por todo el equipo (OS01), del más reciente al más antiguo.
  // shortcut: carga todos los envíos del equipo y ordena en memoria; con miles, paginar por enviadaEl con índice.
  Stream<List<Envio>> watchEnvios(AmbitoOrientador yo) => combinarListas([
        for (final ambito in yo.ambitos)
          _firestore.collection('${yo.ruta(ambito)}/envios').snapshots().map(
              (s) => [for (final d in s.docs) (d.reference.path, d.data())]),
      ]).map(Envio.agrupar);

  /// «Quitar del registro»: solo lo que ha enviado una misma (las reglas lo
  /// impiden con el resto). Las copias de los jóvenes se quedan.
  Future<void> quitarEnvio(Envio envio) {
    final batch = _firestore.batch();
    for (final ruta in envio.rutas) {
      batch.delete(_firestore.doc(ruta));
    }
    return batch.commit();
  }

  /// OS06–OS08. La función comprueba que cada destinatario esté vinculado al
  /// equipo; con [grupo] amplía un envío propio («Compartir con más»).
  Future<({String grupo, int enviados, List<String> nombres})> compartir({
    required Map<String, dynamic> oportunidad,
    required List<String> destinatarios,
    String? grupo,
    String mensaje = '',
  }) async {
    final resultado =
        await _functions.httpsCallable('compartirOportunidad').call({
      'oportunidad': oportunidad,
      'destinatarios': destinatarios,
      if (grupo != null) 'grupo': grupo,
      if (mensaje.isNotEmpty) 'mensaje': mensaje,
    });
    final datos = Map<String, dynamic>.from(resultado.data as Map);
    return (
      grupo: datos['grupo'] as String? ?? '',
      enviados: (datos['enviados'] as num?)?.toInt() ?? 0,
      nombres: [...?(datos['nombres'] as List?)?.whereType<String>()],
    );
  }

  CollectionReference<Map<String, dynamic>> _notas(String uid) =>
      _firestore.collection('users').doc(uid).collection('notas');

  /// Notas privadas sobre un participante (OS10): solo las ve quien las
  /// escribe. Sin orderBy (no hace falta índice): se ordenan en la vista.
  Stream<List<NotaSeguimiento>> watchNotas(String uid, String participanteId) =>
      _notas(uid)
          .where('participanteId', isEqualTo: participanteId)
          .snapshots()
          .map((s) => [
                for (final d in s.docs) NotaSeguimiento.fromMap(d.id, d.data())
              ]);

  Future<void> crearNota(String uid, String participanteId, String texto) =>
      _notas(uid).add({
        'participanteId': participanteId,
        'texto': texto,
        'creadaEl': FieldValue.serverTimestamp(),
      });

  Future<void> editarNota(String uid, String id, String texto) =>
      _notas(uid).doc(id).update({
        'texto': texto,
        'editadaEl': FieldValue.serverTimestamp(),
      });

  Future<void> borrarNota(String uid, String id) =>
      _notas(uid).doc(id).delete();

  /// «Deshacer» tras eliminar (OS10c): vuelve con su id y sus fechas.
  Future<void> restaurarNota(String uid, NotaSeguimiento nota) =>
      _notas(uid).doc(nota.id).set({
        'participanteId': nota.participanteId,
        'texto': nota.texto,
        'creadaEl': Timestamp.fromDate(nota.creadaEl),
        if (nota.editadaEl != null)
          'editadaEl': Timestamp.fromDate(nota.editadaEl!),
      });

  /// Las oportunidades de un participante tal como las ve él/ella (OS10). Sin
  /// su permiso, solo las que le ha enviado el equipo.
  // shortcut: todas de una vez, como su propia lista (Mis oportunidades); si un joven guarda cientos, paginar.
  Stream<List<OportunidadDeParticipante>> watchOportunidadesDe(String uid,
      {required bool todas}) {
    Query<Map<String, dynamic>> consulta =
        _firestore.collection('users').doc(uid).collection('opportunities');
    if (!todas) {
      consulta = consulta.where('enviadaPorEquipo', isEqualTo: true);
    }
    return consulta.snapshots().map((s) {
      final lista = [
        for (final d in s.docs)
          OportunidadDeParticipante.fromMap(d.id, d.data())
      ]..sort((a, b) => a.oportunidad.order.compareTo(b.oportunidad.order));
      return lista;
    });
  }
}

/// Junta varias consultas (una por ámbito) en una sola lista. Emite cuando
/// todas han dado su primer resultado y después con cada cambio.
Stream<List<T>> combinarListas<T>(List<Stream<List<T>>> fuentes) {
  if (fuentes.isEmpty) return Stream.value(<T>[]);
  if (fuentes.length == 1) return fuentes.single;
  final ultimos = List<List<T>?>.filled(fuentes.length, null);
  late final StreamController<List<T>> salida;
  final subs = <StreamSubscription<List<T>>>[];
  salida = StreamController<List<T>>(
    onListen: () {
      for (var i = 0; i < fuentes.length; i++) {
        subs.add(fuentes[i].listen(
          (lista) {
            ultimos[i] = lista;
            if (ultimos.every((l) => l != null)) {
              salida.add([for (final l in ultimos) ...l!]);
            }
          },
          onError: salida.addError,
        ));
      }
    },
    onCancel: () async {
      for (final s in subs) {
        await s.cancel();
      }
    },
  );
  return salida.stream;
}

final orientacionRepositoryProvider = Provider<OrientacionRepository>(
    (ref) => OrientacionRepository(FirebaseFirestore.instance));

/// El/la orientador/a con sesión y sus ámbitos; null si no tiene equipo.
final ambitoOrientadorProvider = StreamProvider<AmbitoOrientador?>((ref) {
  final uid = ref.watch(authStateChangesProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(null);
  return ref.watch(orientacionRepositoryProvider).watchAmbito(uid);
});

final participantesProvider = StreamProvider<List<Participante>>((ref) async* {
  final yo = await ref.watch(ambitoOrientadorProvider.future);
  if (yo == null) {
    yield const [];
    return;
  }
  yield* ref.watch(orientacionRepositoryProvider).watchParticipantes(yo);
});

/// Vinculaciones pendientes de validar: el número junto a «Participantes» en
/// el menú, en todas las pantallas.
final pendientesProvider = Provider<int>((ref) =>
    ref
        .watch(participantesProvider)
        .valueOrNull
        ?.where((p) => p.estado == EstadoVinculacion.pendiente)
        .length ??
    0);

final enviosProvider = StreamProvider<List<Envio>>((ref) async* {
  final yo = await ref.watch(ambitoOrientadorProvider.future);
  if (yo == null) {
    yield const [];
    return;
  }
  yield* ref.watch(orientacionRepositoryProvider).watchEnvios(yo);
});

final notasProvider =
    StreamProvider.family<List<NotaSeguimiento>, String>((ref, participante) {
  final uid = ref.watch(authStateChangesProvider).valueOrNull?.uid;
  if (uid == null) return Stream.value(const []);
  return ref.watch(orientacionRepositoryProvider).watchNotas(uid, participante);
});

/// (uid del participante, ¿deja ver todas?). Las reglas la deniegan justo al
/// retirar el permiso o desactivar: autoDispose y atada al estado de la
/// vinculación, se vuelve a abrir en vez de quedarse con el error.
final oportunidadesDeParticipanteProvider = StreamProvider.autoDispose
    .family<List<OportunidadDeParticipante>, (String, bool)>((ref, clave) {
  ref.watch(participantesProvider.select((lista) => lista.valueOrNull
      ?.where((p) => p.uid == clave.$1)
      .firstOrNull
      ?.estado));
  return ref
      .watch(orientacionRepositoryProvider)
      .watchOportunidadesDe(clave.$1, todas: clave.$2);
});

/// Una oportunidad del participante y de dónde salió: enviada por el equipo
/// («Enviada por ti · 3 sep») o añadida por él/ella («Creada por Lucía»).
class OportunidadDeParticipante {
  const OportunidadDeParticipante({
    required this.oportunidad,
    this.enviadaPorEquipo = false,
    this.enviadaPor = '',
    this.enviadaPorNombre = '',
    this.enviadaEl,
    this.guardadaEl,
  });

  final SavedOpportunity oportunidad;
  final bool enviadaPorEquipo;
  final String enviadaPor;
  final String enviadaPorNombre;
  final DateTime? enviadaEl;
  final DateTime? guardadaEl;

  factory OportunidadDeParticipante.fromMap(String id, Map<String, dynamic> d) {
    DateTime? fecha(Object? v) => switch (v) {
          Timestamp t => t.toDate(),
          String s => DateTime.tryParse(s),
          _ => null,
        };
    return OportunidadDeParticipante(
      oportunidad: SavedOpportunity.fromMap(d, id),
      enviadaPorEquipo: d['enviadaPorEquipo'] == true,
      enviadaPor: d['enviadaPor'] as String? ?? '',
      enviadaPorNombre: d['enviadaPorNombre'] as String? ?? '',
      enviadaEl: fecha(d['enviadaEl']),
      guardadaEl: fecha(d['savedAt']),
    );
  }
}
