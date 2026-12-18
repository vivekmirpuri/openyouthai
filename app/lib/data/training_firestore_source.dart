import 'package:app/domain/job_offer.dart';
import 'package:app/ui/screens/training_search.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Catálogo de formación en Firestore con la estructura pedida a Joaquín, una
/// colección por fichero: formacion_titulos, formacion_centros y
/// formacion_oferta (titulo_id + centro_id). Hoy solo existe en youthaidev,
/// con 200 ofertas de ejemplo (tool/formacion_a_firestore.py).
///
/// ponytail: la primera búsqueda carga las tres colecciones enteras y filtra
/// en memoria. Con el catálogo definitivo (~29.000 ofertas), consultar en
/// Firestore o en una función.
class FirestoreTrainingSource implements TrainingSearchSource {
  // FirebaseFirestore.instance se pide al buscar, no al crear el provider: en
  // los tests de pantalla no hay Firebase.
  FirestoreTrainingSource()
      : _leer = ((coleccion) async => [
              for (final doc in (await FirebaseFirestore.instance.collection(coleccion).get()).docs)
                doc.data(),
            ]);

  /// Los documentos de cada colección tal cual, sin Firestore (tests).
  FirestoreTrainingSource.desde(this._leer);

  final Future<List<Map<String, dynamic>>> Function(String coleccion) _leer;
  Future<List<_Entrada>>? _catalogo;

  /// La pantalla pinta todas las tarjetas que recibe: se corta aquí.
  static const maxResultados = 60;

  /// Sin filtros (al abrir el buscador) se enseña una formación por título,
  /// de la A a la Z: variedad en vez del mismo ciclo en 30 centros.
  static const iniciales = 50;

  Future<List<_Entrada>> _cargar() async {
    final [titulos, centros, oferta] = await Future.wait([
      _leer('formacion_titulos'),
      _leer('formacion_centros'),
      _leer('formacion_oferta'),
    ]);
    final titulo = {for (final t in titulos) t['id']: t};
    final centro = {for (final c in centros) c['id']: c};
    return [
      for (final o in oferta)
        if ((titulo[o['titulo_id']], centro[o['centro_id']]) case (final t?, final c?))
          (titulo: t, centro: c, oferta: o),
    ];
  }

  @override
  Future<List<Training>> search(TrainingQuery query) async {
    // Si falla la carga no se queda cacheado el error: se reintenta.
    final entradas = await (_catalogo ??= _cargar().catchError((Object e) {
      _catalogo = null;
      throw e;
    }));

    final palabras = _plano(query.q).split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final localidad = _plano(query.localidad);
    final codigoPostal = query.codigoPostal.trim();

    final sinFiltros = palabras.isEmpty && localidad.isEmpty && codigoPostal.isEmpty;
    final titulosVistos = <Object?>{};
    final resultados = <Training>[];
    for (final (:titulo, :centro, :oferta) in entradas) {
      if (palabras.isNotEmpty) {
        final texto = _plano([
          titulo['nombre'],
          titulo['familia_profesional'],
          ..._lista(titulo['salidas_profesionales']),
        ].join(' '));
        if (!palabras.every(texto.contains)) continue;
      }
      if (localidad.isNotEmpty &&
          ![centro['localidad'], centro['municipio'], centro['provincia']]
              .any((v) => _plano(v).contains(localidad))) {
        continue;
      }
      if (codigoPostal.isNotEmpty &&
          !(centro['codigo_postal'] as String? ?? '').startsWith(codigoPostal)) {
        continue;
      }

      if (sinFiltros && !titulosVistos.add(titulo['id'])) continue;
      resultados.add(_aTraining(titulo, centro, oferta));
      if (resultados.length == (sinFiltros ? iniciales : maxResultados)) break;
    }
    if (sinFiltros) resultados.sort((a, b) => a.title.compareTo(b.title));
    return resultados;
  }
}

typedef _Entrada = ({
  Map<String, dynamic> titulo,
  Map<String, dynamic> centro,
  Map<String, dynamic> oferta,
});

const _prefijos = {
  'ciclo_grado_basico': 'Grado Básico en',
  'ciclo_grado_medio': 'Grado Medio en',
  'ciclo_grado_superior': 'Grado Superior en',
  'curso_especializacion': 'Curso de especialización en',
};

const _modalidades = {
  'presencial': 'Presencial',
  'semipresencial': 'Semipresencial',
  'a_distancia': 'A distancia',
};

List<String> _lista(Object? valor) =>
    (valor as List?)?.whereType<String>().toList() ?? const <String>[];

/// Minúsculas y sin tildes, para buscar "coruna" y encontrar "Coruña".
String _plano(Object? valor) {
  const tildes = {'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u', 'ñ': 'n'};
  return (valor as String? ?? '')
      .toLowerCase()
      .split('')
      .map((c) => tildes[c] ?? c)
      .join();
}

/// Tarjeta del frame 04 según la hoja de datos del Figma: un dato que no
/// existe no se pinta, ni su etiqueta ni su fila.
Training _aTraining(
  Map<String, dynamic> titulo,
  Map<String, dynamic> centro,
  Map<String, dynamic> oferta,
) {
  final prefijo = _prefijos[titulo['tipo']];
  final nombre = titulo['nombre'] as String? ?? '';
  final curso = oferta['curso_academico'] as String? ?? '';
  final modalidad = _modalidades[oferta['modalidad']] ?? '';
  final horas = titulo['duracion_horas'];
  final cursos = titulo['duracion_cursos'];
  final practicas = titulo['horas_formacion_empresa'];
  final turno = oferta['turno'];
  final fin = DateTime.tryParse(oferta['fin_inscripcion'] as String? ?? '');
  // Las salidas del BOE llegan con punto final ("Programador web.").
  final salidas = _lista(titulo['salidas_profesionales'])
      .map((s) => s.trim().replaceAll(RegExp(r'\.$'), ''))
      .toList();
  final requisitos = _lista(titulo['requisitos_acceso']);
  final modulos = _lista(titulo['modulos']);
  final organizacion = [
    if (cursos != null) '$cursos ${cursos == 1 ? 'curso' : 'cursos'}',
    if (horas != null) '$horas h',
    if (practicas != null) '$practicas h de prácticas en empresa',
    if (modalidad.isNotEmpty) modalidad,
    if (turno != null) 'Turno de $turno',
  ];
  final urlCentro = oferta['url'] as String?;
  final webCentro = centro['web'] as String?;
  final fichaTodoFp = titulo['url_ficha_todofp'] as String?;

  return Training(
    // Mismo id que el documento de formacion_oferta.
    id: '${oferta['titulo_id']}@${oferta['centro_id']}@${oferta['modalidad']}',
    title: prefijo == null ? nombre : '$prefijo $nombre',
    center: centro['nombre'] as String? ?? '',
    location: centro['localidad'] as String? ?? '',
    contextLabel: curso.isEmpty ? '' : 'Curso $curso',
    dataChips: ['FP · Grado ${titulo['grado_sistema_fp']}'],
    deadlineChip: fin == null ? '' : 'Inscripción hasta el ${JobOffer.formatDayMonth(fin)}',
    plainTags: [if (modalidad.isNotEmpty) modalidad, if (horas != null) '$horas h'],
    detailRows: [
      if (salidas.isNotEmpty) (label: 'Salidas profesionales', value: salidas.join(' · ')),
      if (requisitos.isNotEmpty) (label: 'Requisitos de acceso', value: requisitos.join(' · ')),
      if (organizacion.isNotEmpty) (label: 'Organización', value: organizacion.join(' · ')),
      if (modulos.isNotEmpty) (label: 'Módulos formativos', value: modulos.join(' · ')),
    ],
    links: [
      if (urlCentro != null)
        (label: 'Ver ficha completa en la web del centro', url: urlCentro)
      else if (webCentro != null)
        (label: 'Ver la web del centro', url: webCentro),
      if (fichaTodoFp != null)
        (label: 'Consultar el ciclo en TodoFP (Ministerio de Educación)', url: fichaTodoFp),
    ],
  );
}
