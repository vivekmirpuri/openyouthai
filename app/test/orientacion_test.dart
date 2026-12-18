import 'package:app/ui/components/oportunidades.dart';
import 'dart:async';

import 'package:app/data/orientacion_repository.dart';
import 'package:app/domain/orientacion.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:app/ui/screens/compartir_participantes.dart';
import 'package:app/ui/screens/oportunidades_orientador.dart';
import 'package:app/ui/screens/participantes.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

Participante _p(
  String uid, {
  String nombre = 'Lucía',
  String apellidos = 'García Pérez',
  String? email,
  EstadoVinculacion estado = EstadoVinculacion.activa,
  DateTime? nacimiento,
  String centro = 'IES Zalaeta',
  String situacion = 'Estudio',
  String objetivo = 'Encontrar trabajo',
  DateTime? actividad,
}) =>
    Participante(
      uid: uid,
      nombre: nombre,
      apellidos: apellidos,
      email: email ?? '$uid@example.org',
      proyecto: 'impulsa_centros',
      ambitoId: 'c1',
      ambitoNombre: centro,
      estado: estado,
      nacimiento: nacimiento,
      situacion: situacion,
      objetivo: objetivo,
      ultimaActividad: actividad,
    );

void main() {
  group('ámbito del equipo', () {
    test('Impulsa Centros: un ámbito por centro, con su nombre', () {
      final yo = AmbitoOrientador.deUsuario('m1', {
        'role': 'Orientador',
        'name': 'Marta',
        'surnames': 'Rivas',
        'proyecto': 'impulsa_centros',
        'centroIds': ['zalaeta', 'anxel-casal'],
      })!;
      expect(yo.ambitos, ['zalaeta', 'anxel-casal']);
      expect(yo.nombre, 'Marta Rivas');
      expect(yo.ruta('zalaeta'), 'proyectos/impulsa_centros/ambitos/zalaeta');
    });

    test('Impulsa Empleo Joven: su municipio', () {
      final yo = AmbitoOrientador.deUsuario('m1', {
        'role': 'Orientador',
        'proyecto': 'impulsa_empleo_joven',
        'municipioId': 'cordoba',
      })!;
      expect(yo.ambitos, ['cordoba']);
    });

    test('sin proyecto o sin centro no hay equipo', () {
      expect(AmbitoOrientador.deUsuario('m1', {'proyecto': 'ninguno'}), isNull);
      expect(
          AmbitoOrientador.deUsuario(
              'm1', {'proyecto': 'impulsa_centros', 'centroIds': []}),
          isNull);
      // Un/a joven no lee participantes (las reglas se lo deniegan).
      expect(
          AmbitoOrientador.deUsuario('j1', {
            'role': 'Joven',
            'proyecto': 'impulsa_centros',
            'centroIds': ['zalaeta'],
          }),
          isNull);
    });
  });

  group('participante', () {
    test('una vinculación por cambio de centro trae el de antes (OS09 · 2)', () {
      expect(Participante.fromMap({'uid': 'u1'}).ambitoAnterior, isNull);
      final p = Participante.fromMap({
        'uid': 'u1',
        'estado': 'pendiente',
        'anterior': {'ruta': 'x', 'ambitoNombre': 'IES Zalaeta'},
      });
      expect(p.ambitoAnterior, 'IES Zalaeta');
    });

    test('lee la vinculación y calcula edad, iniciales y lo que se ve', () {
      final p = Participante.fromMap({
        'uid': 'u1',
        'nombre': 'Lucía',
        'apellidos': 'García Pérez',
        'estado': 'activa',
        'nacimiento': Timestamp.fromDate(DateTime(2009, 3, 14)),
        'equipoVeOportunidades': false,
        'oportunidades': {
          'total': 9,
          'solicitadas': 1,
          'enviadas': 3,
          'solicitadasEnviadas': 0,
        },
        'situacion': 'Otra',
        'situacionOtra': 'Busco prácticas',
      });
      expect(p.edad(DateTime(2026, 9, 16)), 17);
      expect(p.edad(DateTime(2026, 3, 13)), 16, reason: 'aún no los ha cumplido');
      expect((p.iniciales, p.nombreCorto), ('LG', 'Lucía García'));
      expect(p.situacionTexto, 'Busco prácticas');
      // Sin su permiso, el equipo solo cuenta lo que le envió.
      expect((p.oportunidadesVisibles, p.solicitadasVisibles), (3, 0));
      expect(EstadoVinculacion.fromKey('rara'), EstadoVinculacion.pendiente);
    });
  });

  group('envíos', () {
    Map<String, dynamic> doc(String grupo, DateTime el, Map<String, String> estados) => {
          'grupo': grupo,
          'enviadaPor': 'm1',
          'enviadaPorNombre': 'Marta Rivas',
          'enviadaEl': Timestamp.fromDate(el),
          'oportunidad': {'type': 'empleo', 'title': 'Auxiliar', 'offerId': 'of1'},
          'destinatarios': {
            for (final MapEntry(key: uid, value: estado) in estados.entries)
              uid: {'nombre': uid.toUpperCase(), 'apellidos': 'X', 'estado': estado},
          },
        };

    test('un envío a varios centros es una sola tarjeta, la más reciente arriba', () {
      final envios = Envio.agrupar([
        ('p/a/c1/envios/1', doc('g1', DateTime(2026, 9, 3), {'lucia': 'sin_solicitar'})),
        ('p/a/c2/envios/2', doc('g1', DateTime(2026, 9, 3), {'diego': 'solicitada', 'sara': 'descartada'})),
        ('p/a/c1/envios/3', doc('g2', DateTime(2026, 9, 9), {'hugo': 'denegada'})),
      ]);
      expect([for (final e in envios) e.grupo], ['g2', 'g1']);
      final g1 = envios.last;
      expect(g1.rutas, ['p/a/c1/envios/1', 'p/a/c2/envios/2']);
      expect(g1.destinatarios.length, 3);
      expect(g1.cuantos(OpportunityStatus.solicitada), 1);
      expect(g1.cuantos(OpportunityStatus.descartada), 1);
      expect(g1.datos['offerId'], 'of1');
      expect(g1.oportunidad.title, 'Auxiliar');
    });

    test('«Compartir con más» no vuelve a ofrecer a quien ya la tiene del equipo', () {
      final envios = Envio.agrupar([
        ('r1', doc('g1', DateTime(2026, 9, 3), {'lucia': 'sin_solicitar'})),
        // La misma oferta, enviada por otra persona del equipo.
        ('r2', {...doc('g2', DateTime(2026, 9, 4), {'diego': 'solicitada'}), 'enviadaPor': 'ana'}),
        ('r3', {
          ...doc('g3', DateTime(2026, 9, 5), {'sara': 'sin_solicitar'}),
          'oportunidad': {'type': 'personalizada', 'title': 'Beca'},
        }),
      ]);
      Envio grupo(String g) => envios.firstWhere((e) => e.grupo == g);
      expect(conLaOferta(envios, 'of1'), {'lucia', 'diego'});
      expect(yaLaTienen(envios, grupo('g2')), {'diego', 'lucia'});
      expect(yaLaTienen(envios, grupo('g3')), {'sara'});
    });

    test('«Lucía García, Diego Martínez y Sara Torres»', () {
      expect(listaDeNombres(['Lucía']), 'Lucía');
      expect(listaDeNombres(['Lucía', 'Diego', 'Sara']), 'Lucía, Diego y Sara');
    });
  });

  group('lista de participantes', () {
    final hoy = DateTime(2026, 9, 16);
    final todos = [
      _p('lucia', nacimiento: DateTime(2009, 3, 14), actividad: DateTime(2026, 9, 14)),
      _p('diego', nombre: 'Diego', apellidos: 'Martínez', email: 'diego@example.com',
          nacimiento: DateTime(2008, 1, 2), situacion: 'Trabajo', actividad: DateTime(2026, 9, 15)),
      _p('nerea', nombre: 'Nerea', apellidos: 'Castro', centro: 'CIFP Ánxel Casal',
          nacimiento: DateTime(2009, 6, 1), objetivo: 'Emprender'),
      _p('pablo', nombre: 'Pablo', apellidos: 'Ríos', estado: EstadoVinculacion.rechazada),
    ];

    test('cada pestaña ve solo su estado, por actividad reciente', () {
      expect([
        for (final p in filtrarParticipantes(todos, estado: EstadoVinculacion.activa, hoy: hoy)) p.uid
      ], ['diego', 'lucia', 'nerea']);
      expect([
        for (final p in filtrarParticipantes(todos, estado: EstadoVinculacion.rechazada, hoy: hoy)) p.uid
      ], ['pablo']);
    });

    test('buscador sin tildes por nombre, apellidos o correo', () {
      List<String> buscar(String q) => [
            for (final p in filtrarParticipantes(todos,
                estado: EstadoVinculacion.activa, busqueda: q, hoy: hoy))
              p.uid
          ];
      expect(buscar('martinez'), ['diego']);
      expect(buscar('LUCÍA'), ['lucia']);
      expect(buscar('diego@ex'), ['diego']);
    });

    test('filtros de edad, centro, situación y objetivo; orden por nombre', () {
      List<String> ver({String edad = 'todas', String centro = '', String situacion = '', String objetivo = ''}) => [
            for (final p in filtrarParticipantes(todos,
                estado: EstadoVinculacion.activa,
                edad: edad,
                centro: centro,
                situacion: situacion,
                objetivo: objetivo,
                orden: 'nombre',
                hoy: hoy))
              p.uid
          ];
      expect(ver(edad: 'menos18'), ['lucia', 'nerea']);
      expect(ver(edad: '18a21'), ['diego']);
      expect(ver(centro: 'CIFP Ánxel Casal'), ['nerea']);
      expect(ver(situacion: 'Trabajo'), ['diego']);
      expect(ver(objetivo: 'Emprender'), ['nerea']);
      expect(ver(), ['diego', 'lucia', 'nerea']);
    });
  });

  test('una guardada de InfoJobs se manda con su oferta (lo propio lo filtra el servidor)', () {
    const o = SavedOpportunity(id: 'of1', type: OpportunityType.empleo, title: 'Recepcionista');
    final datos = datosParaCompartir(o);
    expect((datos['offerId'], datos['source']), ('of1', 'infojobs'));
    const beca = SavedOpportunity(id: 'b1', type: OpportunityType.personalizada, title: 'Beca');
    expect(datosParaCompartir(beca).containsKey('offerId'), isFalse);
  });

  test('las consultas de cada ámbito se juntan en una lista', () async {
    final a = StreamController<List<int>>();
    final b = StreamController<List<int>>();
    final salidas = <List<int>>[];
    final sub = combinarListas([a.stream, b.stream]).listen(salidas.add);
    a.add([1]);
    await Future<void>.delayed(Duration.zero);
    expect(salidas, isEmpty, reason: 'espera a que respondan todos');
    b.add([2, 3]);
    a.add([4]);
    await Future<void>.delayed(Duration.zero);
    expect(salidas, [
      [1, 2, 3],
      [4, 2, 3],
    ]);
    await sub.cancel();
  });
}
