import 'package:app/domain/job_offer.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:app/ui/screens/my_opportunities.dart';
import 'package:flutter_test/flutter_test.dart';

SavedOpportunity _op(
  String id, {
  OpportunityType tipo = OpportunityType.empleo,
  String titulo = 'Oferta',
  String entidad = '',
  bool descartada = false,
  String recibidaDe = '',
  int orden = 0,
}) {
  return SavedOpportunity(
    id: id,
    type: tipo,
    title: titulo,
    entity: entidad,
    status: descartada ? OpportunityStatus.descartada : OpportunityStatus.sinSolicitar,
    originLabel: recibidaDe,
    order: orden,
  );
}

void main() {
  group('pestañas', () {
    final todas = [
      _op('a', orden: 0),
      _op('b', descartada: true, orden: 1),
      _op('c', orden: 2),
    ];

    test('Activas deja fuera las inactivas', () {
      final r = filtrarOportunidades(todas, enInactivas: false);
      expect(r.map((o) => o.id), ['a', 'c']);
    });

    test('Inactivas enseña solo las inactivas', () {
      final r = filtrarOportunidades(todas, enInactivas: true);
      expect(r.map((o) => o.id), ['b']);
    });
  });

  group('filtros', () {
    final todas = [
      _op('empleo', tipo: OpportunityType.empleo, orden: 0),
      _op('formacion', tipo: OpportunityType.formacion, orden: 1),
      _op('propia', tipo: OpportunityType.personalizada, orden: 2),
      _op('recibida', recibidaDe: 'Recibida de Marta Rivas · orientadora', orden: 3),
    ];

    test('el chip de tipo acota a ese tipo', () {
      expect(
        filtrarOportunidades(todas, enInactivas: false, tipo: 'formacion')
            .map((o) => o.id),
        ['formacion'],
      );
    });

    test('"Todas" no acota nada', () {
      expect(filtrarOportunidades(todas, enInactivas: false, tipo: 'todas').length, 4);
    });

    test('Recibidas deja solo las que envió el equipo de orientación', () {
      final r = filtrarOportunidades(todas, enInactivas: false, soloRecibidas: true);
      expect(r.map((o) => o.id), ['recibida']);
    });

    test('los filtros se combinan entre sí', () {
      final r = filtrarOportunidades(
        todas,
        enInactivas: false,
        tipo: 'empleo',
        soloRecibidas: true,
      );
      expect(r.map((o) => o.id), ['recibida']);
    });
  });

  group('búsqueda', () {
    final todas = [
      _op('a', titulo: 'Diseñador/a UX junior', entidad: 'Grupo Ferro', orden: 0),
      _op('b', titulo: 'Auxiliar administrativo', entidad: 'Nemesis Studio', orden: 1),
    ];

    test('busca en el título, sin distinguir mayúsculas', () {
      expect(
        filtrarOportunidades(todas, enInactivas: false, busqueda: 'DISEÑADOR')
            .map((o) => o.id),
        ['a'],
      );
    });

    test('busca también en la línea de contexto', () {
      expect(
        filtrarOportunidades(todas, enInactivas: false, busqueda: 'nemesis')
            .map((o) => o.id),
        ['b'],
      );
    });

    test('una búsqueda de solo espacios no filtra', () {
      expect(filtrarOportunidades(todas, enInactivas: false, busqueda: '   ').length, 2);
    });

    test('sin coincidencias devuelve vacío, no todo', () {
      expect(
        filtrarOportunidades(todas, enInactivas: false, busqueda: 'fontanería'),
        isEmpty,
      );
    });
  });

  group('orden', () {
    final todas = [
      _op('primera', orden: 0),
      _op('segunda', orden: 1),
      _op('tercera', orden: 2),
    ];

    test('personalizado respeta el orden que trae el repositorio', () {
      expect(
        filtrarOportunidades(todas, enInactivas: false, orden: 'personalizado')
            .map((o) => o.id),
        ['primera', 'segunda', 'tercera'],
      );
    });

    test('recientes pone lo último guardado arriba', () {
      expect(
        filtrarOportunidades(todas, enInactivas: false, orden: 'recientes')
            .map((o) => o.id),
        ['tercera', 'segunda', 'primera'],
      );
    });

    test('ordenar no modifica la lista que recibe', () {
      filtrarOportunidades(todas, enInactivas: false, orden: 'recientes');
      expect(todas.map((o) => o.id), ['primera', 'segunda', 'tercera']);
    });
  });

  _pruebasDescartadas();
  _pruebasFechas();

  group('contrato de datos del Figma: un dato que no existe no se pinta', () {
    test('la línea 2 omite los huecos junto con su separador', () {
      expect(
        SavedOpportunity(
          id: 'x',
          type: OpportunityType.empleo,
          title: 'T',
          entity: 'Grupo Ferro',
          location: 'Vigo',
          contextLabel: 'Guardado el 15 sep 2026',
        ).contextLine,
        'Grupo Ferro · Vigo · Guardado el 15 sep 2026',
      );

      expect(
        SavedOpportunity(
          id: 'x',
          type: OpportunityType.empleo,
          title: 'T',
          entity: 'Grupo Ferro',
          contextLabel: 'Guardado el 15 sep 2026',
        ).contextLine,
        'Grupo Ferro · Guardado el 15 sep 2026',
        reason: 'sin localidad no debe quedar " ·  · "',
      );

      expect(
        SavedOpportunity(id: 'x', type: OpportunityType.empleo, title: 'T').contextLine,
        '',
      );
    });

    test('fromMap descarta filas y enlaces a medias', () {
      final o = SavedOpportunity.fromMap({
        'type': 'empleo',
        'title': 'T',
        'detailRows': [
          {'label': 'Funciones', 'value': 'Investigación'},
          {'label': 'Requisitos', 'value': ''},
          {'label': '', 'value': 'huérfano'},
        ],
        'links': [
          {'label': 'Ver oferta', 'url': 'https://x.com'},
          {'label': 'Roto', 'url': ''},
        ],
        'decisionChips': ['Sin experiencia', '', '  '],
      }, 'x');

      expect(o.detailRows.map((r) => r.label), ['Funciones']);
      expect(o.links.map((l) => l.label), ['Ver oferta']);
      expect(o.decisionChips, ['Sin experiencia']);
    });

    test('un tipo desconocido no revienta: cae en personalizada', () {
      final o = SavedOpportunity.fromMap({'type': 'marciano', 'title': 'T'}, 'x');
      expect(o.type, OpportunityType.personalizada);
    });

    test('hasDetail es falso cuando no hay nada que desplegar', () {
      expect(
        SavedOpportunity(id: 'x', type: OpportunityType.empleo, title: 'T').hasDetail,
        isFalse,
      );
    });
  });
}

// ── Añadidos al comprobar el frame 07 contra la implementación ──
void _pruebasDescartadas() {
  group('frame 07 · inactivas', () {
    test('la línea de contexto pasa a "Descartada el …"', () {
      final o = SavedOpportunity(
        id: 'x',
        type: OpportunityType.empleo,
        title: 'Mozo/a de almacén',
        entity: 'Logística Atlántica',
        location: 'A Coruña',
        contextLabel: 'Guardado el 1 sep 2026',
        status: OpportunityStatus.descartada,
        statusAt: DateTime(2026, 9, 4),
      );
      expect(o.contextLine, 'Logística Atlántica · A Coruña · Descartada el 4 sep 2026');
    });

    test('una denegada dice "Denegada el …"', () {
      final o = SavedOpportunity(
        id: 'x',
        type: OpportunityType.empleo,
        title: 'T',
        contextLabel: 'Guardado el 1 sep 2026',
        status: OpportunityStatus.denegada,
        statusAt: DateTime(2026, 9, 10),
      );
      expect(o.contextLine, 'Denegada el 10 sep 2026');
    });

    test('las guardadas antes de los estados con discarded son descartadas', () {
      expect(SavedOpportunity.fromMap({'type': 'empleo', 'title': 'T', 'discarded': true}, 'x').status,
          OpportunityStatus.descartada);
      expect(SavedOpportunity.fromMap({'type': 'empleo', 'title': 'T'}, 'x').status,
          OpportunityStatus.sinSolicitar);
      expect(SavedOpportunity.fromMap({'type': 'empleo', 'title': 'T', 'status': 'solicitada', 'discarded': true}, 'x').status,
          OpportunityStatus.solicitada);
    });

    test('al volver a activa vuelve el "Guardado el …" original', () {
      final o = SavedOpportunity(
        id: 'x',
        type: OpportunityType.empleo,
        title: 'T',
        entity: 'Logística Atlántica',
        contextLabel: 'Guardado el 1 sep 2026',
        status: OpportunityStatus.sinSolicitar,
        statusAt: DateTime(2026, 9, 4),
      );
      expect(o.contextLine, 'Logística Atlántica · Guardado el 1 sep 2026');
    });

    test('descartada sin fecha sellada no inventa una', () {
      final o = SavedOpportunity(
        id: 'x',
        type: OpportunityType.empleo,
        title: 'T',
        contextLabel: 'Guardado el 1 sep 2026',
        status: OpportunityStatus.descartada,
      );
      expect(o.contextLine, 'Guardado el 1 sep 2026');
    });
  });
}

// ── Formato de fechas de los chips (hoja PARA DESARROLLO) ──
void _pruebasFechas() {
  group('formato de fechas', () {
    test('el chip ámbar va sin año, la línea de contexto con año', () {
      final fecha = DateTime(2026, 9, 14);
      expect(JobOffer.formatDayMonth(fecha), '14 sep');
      expect(JobOffer.formatShortDate(fecha), '14 sep 2026');
    });

    test('una oferta guardada produce los chips del contrato', () {
      final guardada = JobOffer(
        id: 'abc',
        title: 'Diseñador/a UX junior',
        company: 'Grupo Ferro',
        city: 'Vigo',
        experienceMin: 'Al menos 1 año',
        study: 'Grado Superior',
        published: DateTime(2026, 9, 14),
      ).toSavedOpportunity(savedAt: DateTime(2026, 9, 15));

      expect(guardada['decisionChips'],
          ['Experiencia requerida: ≥ 1 año', 'Estudios: Grado Superior']);
      expect(guardada['deadlineChip'], 'Publicada el 14 sep');
      expect(guardada['contextLabel'], 'Guardado el 15 sep 2026');
      expect(guardada['footer'], 'Guardado desde el buscador de empleo');
    });

    test('experiencia requerida: lo que manda InfoJobs, con su categoría', () {
      expect(JobOffer.experienciaRequerida('Al menos 3 años'),
          'Experiencia requerida: ≥ 3 años');
      expect(JobOffer.experienciaRequerida('Al menos 1 año'),
          'Experiencia requerida: ≥ 1 año');
      expect(JobOffer.experienciaRequerida('Más de 5 años'),
          'Experiencia requerida: > 5 años');
      expect(JobOffer.experienciaRequerida('No Requerida'),
          'Experiencia requerida: Ninguna');
      expect(JobOffer.experienciaRequerida('Otra cosa'),
          'Experiencia requerida: Otra cosa');
    });

    test('las ofertas guardadas antes también enseñan la categoría', () {
      const empleo = SavedOpportunity(
        id: 'a',
        type: OpportunityType.empleo,
        title: 'Auxiliar',
        decisionChips: ['No Requerida', 'Estudios: ESO'],
      );
      expect(empleo.chips, ['Experiencia requerida: Ninguna', 'Estudios: ESO']);

      // Ya guardada con categoría: no se repite.
      const nueva = SavedOpportunity(
        id: 'b',
        type: OpportunityType.empleo,
        title: 'Auxiliar',
        decisionChips: ['Experiencia requerida: ≥ 3 años'],
      );
      expect(nueva.chips, ['Experiencia requerida: ≥ 3 años']);

      // Las formaciones guardadas no son de InfoJobs: sus chips no cambian.
      const formacion = SavedOpportunity(
        id: 'c',
        type: OpportunityType.formacion,
        title: 'DAW',
        decisionChips: ['FP · Grado D'],
      );
      expect(formacion.chips, ['FP · Grado D']);
    });

    test('condiciones: con contrato, sin repetir el título ni datos', () {
      const oferta = JobOffer(
        id: 'x',
        title: 'Auxiliar administrativo/a · media jornada',
        company: 'Grupo Ferro',
        workDay: 'Media jornada',
        teleworking: 'Híbrido',
        contractType: 'Indefinido',
        salaryDescription: '18.000€ - 21.000€ Bruto/año',
      );
      expect(oferta.condicionesGuardadas(),
          'Híbrido · Indefinido · 18.000€ - 21.000€ Bruto/año');
      // El detalle repite contrato y jornada y añade las vacantes.
      expect(oferta.condicionesGuardadas('Indefinido · Media jornada · 2 vacantes'),
          'Híbrido · Indefinido · 18.000€ - 21.000€ Bruto/año · 2 vacantes');
    });

    test('el detalle añade Funciones y los enlaces del Figma', () {
      const oferta = JobOffer(
          id: 'x', title: 'T', company: 'E', link: 'https://infojobs.net/x');
      final datos = oferta.detalleGuardado(const JobOfferDetail(
        id: 'x',
        functions: 'Gestión documental',
        requirements: 'Office',
        conditions: 'Indefinido',
        externalUrlForm: 'https://empresa.es/empleo',
      ));
      expect(
        [for (final f in datos['detailRows'] as List) f['label']],
        ['Funciones', 'Requisitos', 'Condiciones'],
      );
      expect(
        [for (final e in datos['links'] as List) e['label']],
        ['Ver ficha completa en Infojobs',
         'Ver web de la empresa'],
      );
    });

    test('sin experiencia ni estudios no se inventan chips', () {
      final guardada = JobOffer(id: 'x', title: 'T', company: 'E')
          .toSavedOpportunity(savedAt: DateTime(2026, 9, 15));
      expect(guardada['decisionChips'], isEmpty);
      expect(guardada['deadlineChip'], '');
    });
  });

  group('aviso de plazo (01c)', () {
    final hoy = DateTime(2026, 9, 23, 18, 30);
    SavedOpportunity plazo(String id, DateTime? fecha,
            {bool avisar = true, bool cerrado = false, bool descartada = false}) =>
        SavedOpportunity(
          id: id,
          type: OpportunityType.personalizada,
          title: id,
          deadlineAt: fecha,
          remindBeforeDeadline: avisar,
          reminderDismissed: cerrado,
          status: descartada
              ? OpportunityStatus.descartada
              : OpportunityStatus.sinSolicitar,
        );

    test('cuenta días de calendario, no horas', () {
      expect(diasHastaPlazo(plazo('a', DateTime(2026, 9, 24, 8)), hoy), 1);
      expect(diasHastaPlazo(plazo('a', DateTime(2026, 9, 23)), hoy), 0);
      expect(diasHastaPlazo(plazo('a', DateTime(2026, 9, 22)), hoy), -1);
      expect(diasHastaPlazo(plazo('a', null), hoy), isNull);
    });

    test('solo la última semana, con "Avísame", sin cerrar y activas', () {
      final todas = [
        plazo('en7', DateTime(2026, 9, 30)),
        plazo('hoy', DateTime(2026, 9, 23)),
        plazo('en8', DateTime(2026, 10, 1)),
        plazo('ayer', DateTime(2026, 9, 22)),
        plazo('sinAviso', DateTime(2026, 9, 25), avisar: false),
        plazo('cerrado', DateTime(2026, 9, 25), cerrado: true),
        plazo('descartada', DateTime(2026, 9, 25), descartada: true),
        plazo('sinFecha', null),
      ];
      // La más urgente primero.
      expect(plazosQueVencen(todas, hoy).map((o) => o.id), ['hoy', 'en7']);
    });

    test('texto del chip', () {
      final fecha = DateTime(2026, 9, 30);
      expect(textoCuentaAtras(0, fecha), 'Cierra hoy · 30 sep');
      expect(textoCuentaAtras(1, fecha), 'Cierra en 1 día · 30 sep');
      expect(textoCuentaAtras(7, fecha), 'Cierra en 7 días · 30 sep');
    });
  });
}
