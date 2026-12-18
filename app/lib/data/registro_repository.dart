import 'package:app/constants/infojobs_filters.dart';
import 'package:app/constants/proyectos.dart';
import 'package:app/data/ccas.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Una fila de los selectores del alta: centro (con su municipio de detalle)
/// o municipio.
typedef OpcionLista = ({String id, String texto, String? detalle});

/// Datos de referencia del alta, gestionados desde el panel de administración
/// (las comunidades de un proyecto salen de ellos):
/// - `centros` {nombre, municipioId, municipio, provincia, ccaa}
/// - `municipios` {nombre, provincia, ccaa, proyectos: [...]}
/// Las consultas filtran solo por `ccaa` y ordenan aquí: sin índices compuestos.
class RegistroRepository {
  const RegistroRepository(this._db);
  final FirebaseFirestore _db;

  /// Centros de Impulsa Centros en la comunidad; el detalle es «Municipio
  /// (Provincia)», o solo la provincia si el municipio se llama igual.
  Future<List<OpcionLista>> centros(String comunidad) async {
    final query =
        await _db.collection('centros').where('ccaa', isEqualTo: comunidad).get();
    return _ordenadas([
      for (final doc in query.docs)
        (
          id: doc.id,
          texto: doc['nombre'] as String,
          detalle: doc['municipio'] == doc['provincia']
              ? doc['provincia'] as String
              : '${doc['municipio']} (${doc['provincia']})',
        ),
    ]);
  }

  /// Municipios dados de alta para el proyecto en la comunidad.
  Future<List<OpcionLista>> municipios(String proyecto, String comunidad) async {
    final query = await _db
        .collection('municipios')
        .where('ccaa', isEqualTo: comunidad)
        .get();
    return _ordenadas([
      for (final doc in query.docs)
        if ((doc.data()['proyectos'] as List? ?? const []).contains(proyecto))
          (id: doc.id, texto: doc['nombre'] as String, detalle: null),
    ]);
  }

  /// Comunidades donde el proyecto tiene centros (Impulsa Centros) o
  /// municipios (el resto), en el orden de `ccaas`.
  Future<List<String>> comunidades(String proyecto) async {
    final query = proyecto == impulsaCentros
        ? await _db.collection('centros').get()
        : await _db
            .collection('municipios')
            .where('proyectos', arrayContains: proyecto)
            .get();
    final activas = {for (final doc in query.docs) doc.data()['ccaa']};
    return [for (final c in ccaas) if (activas.contains(c)) c];
  }

  /// Nombre de cada centro (Impulsa Centros) o municipio por id (Mi perfil).
  Future<Map<String, String>> nombres(String proyecto, Iterable<String> ids) async {
    final coleccion = proyecto == impulsaCentros ? 'centros' : 'municipios';
    final docs = await Future.wait(
        [for (final id in ids) _db.collection(coleccion).doc(id).get()]);
    return {for (final d in docs) d.id: d.data()?['nombre'] as String? ?? d.id};
  }

  static List<OpcionLista> _ordenadas(List<OpcionLista> opciones) => opciones
    ..sort((a, b) => sinTildes(a.texto).compareTo(sinTildes(b.texto)));
}

final registroRepositoryProvider =
    Provider((ref) => RegistroRepository(FirebaseFirestore.instance));
