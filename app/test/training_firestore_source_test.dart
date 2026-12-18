import 'package:app/data/training_firestore_source.dart';
import 'package:app/ui/screens/training_search.dart';
import 'package:flutter_test/flutter_test.dart';

/// Las tres colecciones como las sube tool/formacion_a_firestore.py, con la
/// estructura pedida a Joaquín.
const _colecciones = {
  'formacion_titulos': [
    {
      'id': 'DAW',
      'tipo': 'ciclo_grado_superior',
      'grado_sistema_fp': 'D',
      'nombre': 'Desarrollo de Aplicaciones Web',
      'familia_profesional': 'Informática y Comunicaciones',
      'duracion_horas': 2000,
      'duracion_cursos': 2,
      'horas_formacion_empresa': null,
      'requisitos_acceso': [],
      'modulos': [],
      'salidas_profesionales': ['Programador / programadora Web.'],
      'url_ficha_todofp': null,
    },
    {
      'id': 'COC',
      'tipo': 'ciclo_grado_medio',
      'grado_sistema_fp': 'D',
      'nombre': 'Cocina y Gastronomía',
      'familia_profesional': 'Hostelería y Turismo',
      'salidas_profesionales': [],
    },
  ],
  'formacion_centros': [
    {'id': 'C1', 'nombre': 'IES Zalaeta', 'localidad': 'A Coruña', 'codigo_postal': '15002', 'web': 'https://zalaeta.gal'},
    {'id': 'C2', 'nombre': 'IES Politécnico', 'localidad': 'Vigo', 'codigo_postal': '36204', 'web': null},
  ],
  'formacion_oferta': [
    {'titulo_id': 'DAW', 'centro_id': 'C1', 'modalidad': 'presencial', 'turno': 'mañana', 'fin_inscripcion': null, 'url': null, 'curso_academico': '2026/27'},
    {'titulo_id': 'DAW', 'centro_id': 'C2', 'modalidad': 'a_distancia', 'turno': null, 'fin_inscripcion': '2026-07-15', 'url': null, 'curso_academico': '2026/27'},
    {'titulo_id': 'COC', 'centro_id': 'C2', 'modalidad': 'presencial', 'turno': null, 'fin_inscripcion': null, 'url': null, 'curso_academico': '2026/27'},
    {'titulo_id': 'NOEXISTE', 'centro_id': 'C1', 'modalidad': 'presencial', 'curso_academico': '2026/27'},
  ],
};

FirestoreTrainingSource _fuente() => FirestoreTrainingSource.desde((coleccion) async => _colecciones[coleccion]!);

void main() {
  test('busca por palabra sin tildes y por localidad', () async {
    final fuente = _fuente();
    expect((await fuente.search(const TrainingQuery(q: 'aplicaciones'))).length, 2);
    expect((await fuente.search(const TrainingQuery(q: 'programador'))).length, 2,
        reason: 'también busca en las salidas profesionales');
    final coruna = await fuente.search(const TrainingQuery(localidad: 'coruna'));
    expect(coruna.map((t) => t.center), ['IES Zalaeta']);
    expect((await fuente.search(const TrainingQuery(codigoPostal: '362'))).length, 2);
  });

  test('la tarjeta sigue la hoja de datos del Figma', () async {
    final daw = (await _fuente().search(const TrainingQuery(localidad: 'coruña'))).single;
    expect(daw.id, 'DAW@C1@presencial');
    expect(daw.title, 'Grado Superior en Desarrollo de Aplicaciones Web');
    expect(daw.contextLine, 'IES Zalaeta · A Coruña · Curso 2026/27');
    expect(daw.dataChips, ['FP · Grado D']);
    expect(daw.plainTags, ['Presencial', '2000 h']);
    expect(daw.detailRows.map((r) => r.label), ['Salidas profesionales', 'Organización'],
        reason: 'sin requisitos ni módulos no aparecen sus filas');
    expect(daw.detailRows.first.value, 'Programador / programadora Web');
    expect(daw.detailRows.last.value, '2 cursos · 2000 h · Presencial · Turno de mañana');
    expect(daw.links.single.label, 'Ver la web del centro');
    expect(daw.deadlineChip, isEmpty);

    final vigo = (await _fuente().search(const TrainingQuery(q: 'web', localidad: 'vigo'))).single;
    expect(vigo.plainTags.first, 'A distancia');
    expect(vigo.deadlineChip, startsWith('Inscripción hasta el 15'));
    expect(vigo.links, isEmpty, reason: 'sin web ni ficha no hay enlaces');
  });

  test('si falla la carga, la siguiente búsqueda lo reintenta', () async {
    var fallar = true;
    final fuente = FirestoreTrainingSource.desde((coleccion) async {
      if (fallar) throw Exception('sin red');
      return _colecciones[coleccion]!;
    });
    await expectLater(fuente.search(const TrainingQuery(q: 'a')), throwsException);
    fallar = false;
    expect((await fuente.search(const TrainingQuery(q: 'a'))).length, 3,
        reason: 'una oferta con un título que no existe no se pinta');
  });

  test('sin filtros (al abrir) da una formación por título, de la A a la Z', () async {
    final iniciales = await _fuente().search(const TrainingQuery());
    expect(iniciales.map((t) => t.title), [
      'Grado Medio en Cocina y Gastronomía',
      'Grado Superior en Desarrollo de Aplicaciones Web',
    ]);
  });
}
