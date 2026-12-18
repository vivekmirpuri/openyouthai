import 'dart:async';

import 'package:app/data/job_search_repository.dart';
import 'package:app/data/orientacion_repository.dart';
import 'package:app/data/saved_opportunity_repository.dart';
import 'package:app/domain/orientacion.dart';
import 'package:app/domain/job_offer.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:app/ui/screens/ficha_participante.dart';
import 'package:app/ui/screens/job_search.dart';
import 'package:app/ui/screens/oportunidades_orientador.dart';
import 'package:app/ui/screens/participantes.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _RepoFalso implements OrientacionRepository {
  final compartidos =
      <({Map<String, dynamic> oportunidad, List<String> destinatarios, String? grupo})>[];
  final cambios = <(String, EstadoVinculacion)>[];

  @override
  Future<({String grupo, int enviados, List<String> nombres})> compartir({
    required Map<String, dynamic> oportunidad,
    required List<String> destinatarios,
    String? grupo,
    String mensaje = '',
  }) async {
    compartidos.add(
        (oportunidad: oportunidad, destinatarios: destinatarios, grupo: grupo));
    return (grupo: 'g', enviados: destinatarios.length, nombres: ['Sara Torres']);
  }

  /// Para probar que una nota no se pierde si falla al guardarse.
  bool fallaAlGuardarNota = false;

  @override
  Future<void> editarNota(String uid, String id, String texto) async {
    if (fallaAlGuardarNota) throw Exception('sin conexión');
  }

  @override
  Future<void> cambiarEstado(
          Participante p, EstadoVinculacion estado, AmbitoOrientador yo) async =>
      cambios.add((p.uid, estado));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _yo = AmbitoOrientador(
    uid: 'm1', nombre: 'Marta Rivas', proyecto: 'impulsa_centros', ambitos: ['c1']);

Participante _p(String uid, String nombre, String apellidos,
        {EstadoVinculacion estado = EstadoVinculacion.activa,
        bool ve = false,
        int total = 0,
        int solicitadas = 0}) =>
    Participante(
      uid: uid,
      nombre: nombre,
      apellidos: apellidos,
      email: '$uid@gmail.com',
      proyecto: 'impulsa_centros',
      ambitoId: 'c1',
      ambitoNombre: 'IES Zalaeta',
      estado: estado,
      nacimiento: DateTime(2009, 3, 14),
      equipoVeOportunidades: ve,
      total: total,
      solicitadas: solicitadas,
    );

final _participantes = [
  _p('lucia', 'Lucía', 'García Pérez', ve: true, total: 9, solicitadas: 1),
  _p('diego', 'Diego', 'Martínez'),
  _p('sara', 'Sara', 'Torres'),
  _p('samuel', 'Samuel', 'Ruiz', estado: EstadoVinculacion.pendiente),
  _p('pablo', 'Pablo', 'Ríos', estado: EstadoVinculacion.rechazada),
];

Envio _envio(String grupo, String por, String porNombre, DateTime el,
        Map<String, (String, OpportunityStatus)> a, String titulo) =>
    Envio(
      grupo: grupo,
      enviadaPor: por,
      enviadaPorNombre: porNombre,
      enviadaEl: el,
      oportunidad: SavedOpportunity(
          id: grupo,
          type: OpportunityType.empleo,
          title: titulo,
          entity: 'Grupo Ferro',
          location: 'Vigo',
          detailRows: const [
            OpportunityDetailRow(label: 'Funciones', value: 'Gestión documental')
          ]),
      datos: {'offerId': 'of-$grupo', 'title': titulo},
      destinatarios: [
        for (final MapEntry(key: uid, value: (nombre, estado)) in a.entries)
          DestinatarioEnvio(
              uid: uid,
              nombre: nombre.split(' ').first,
              apellidos: nombre.split(' ').last,
              estado: estado),
      ],
      rutas: ['proyectos/impulsa_centros/ambitos/c1/envios/$grupo'],
    );

final _envios = [
  _envio(
      'g1',
      'm1',
      'Marta Rivas',
      DateTime(2026, 9, 3),
      {
        'lucia': ('Lucía García', OpportunityStatus.sinSolicitar),
        'diego': ('Diego Martínez', OpportunityStatus.solicitada),
        'sara': ('Sara Torres', OpportunityStatus.descartada),
      },
      'Auxiliar administrativo/a'),
  _envio(
      'g2',
      'a2',
      'Ana Souto',
      DateTime(2026, 9, 2),
      {'diego': ('Diego Martínez', OpportunityStatus.denegada)},
      'Prácticas en marketing digital'),
];

/// Una oferta en el buscador; el detalle de InfoJobs no llega nunca.
class _InfoJobsLento implements JobSearchRepository {
  @override
  Future<JobSearchResults> search(JobQuery query, int page) async => page > 1
      ? JobSearchResults.empty
      : const JobSearchResults(
          offers: [JobOffer(id: 'of1', title: 'Auxiliar administrativo/a', company: 'Grupo Ferro')],
          totalResults: 1,
          totalPages: 1,
          currentPage: 1);

  @override
  Future<JobOfferDetail> detail(String offerId) => Completer<JobOfferDetail>().future;
}

Widget _app(_RepoFalso repo, String inicio,
    {List<SavedOpportunity> guardadas = const [],
    List<Participante>? participantes,
    AmbitoOrientador yo = _yo,
    List<OportunidadDeParticipante> oportunidades = const [],
    Stream<List<Participante>> Function()? cargar}) {
  final router = GoRouter(initialLocation: inicio, routes: [
    GoRoute(
      path: '/orientacion',
      builder: (_, s) => OportunidadesOrientadorPage(
        tab: s.uri.queryParameters['tab'] ?? 'enviadas',
        soloMias: s.uri.queryParameters['enviadas'] == 'yo',
      ),
      routes: [
        GoRoute(
            path: 'empleo',
            builder: (_, __) => const JobSearchPage(orientador: true)),
      ],
    ),
    GoRoute(
      path: '/participantes',
      builder: (_, s) =>
          ParticipantesPage(tab: s.uri.queryParameters['tab'] ?? 'activos'),
      routes: [
        GoRoute(
            path: ':uid',
            builder: (_, s) =>
                FichaParticipantePage(uid: s.pathParameters['uid']!)),
      ],
    ),
  ]);
  return ProviderScope(
    overrides: [
      orientacionRepositoryProvider.overrideWithValue(repo),
      jobSearchRepositoryProvider.overrideWithValue(_InfoJobsLento()),
      savedOpportunityIdsProvider.overrideWith((ref) => Stream.value(const <String>{})),
      ambitoOrientadorProvider.overrideWith((ref) => Stream.value(yo)),
      participantesProvider.overrideWith((ref) =>
          cargar?.call() ?? Stream.value(participantes ?? _participantes)),
      notasProvider.overrideWith((ref, _) => Stream.value([
            NotaSeguimiento(
                id: 'n1',
                participanteId: 'lucia',
                texto: 'Primera reunión',
                creadaEl: DateTime(2026, 9, 3)),
          ])),
      oportunidadesDeParticipanteProvider
          .overrideWith((ref, _) => Stream.value(oportunidades)),
      enviosProvider.overrideWith((ref) => Stream.value(_envios)),
      savedOpportunitiesProvider.overrideWith((ref) => Stream.value(guardadas)),
    ],
    child: MaterialApp.router(
        routerConfig: router, theme: ThemeData(fontFamily: 'Rubik')),
  );
}

/// Con la fuente de pruebas cada letra es un cuadrado y todo mide el doble.
Future<void> _rubik() async {
  final rubik = FontLoader('Rubik')
    ..addFont(rootBundle.load('assets/fonts/Rubik-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Rubik-SemiBold.ttf'));
  await rubik.load();
}

void _escritorio(WidgetTester tester) {
  tester.view.physicalSize = const Size(1440, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  setUpAll(_rubik);

  group('OS01 · Enviadas', () {
    testWidgets('cada envío resume los estados y solo se quita lo propio',
        (tester) async {
      _escritorio(tester);
      await tester.pumpWidget(_app(_RepoFalso(), '/orientacion'));
      await tester.pumpAndSettle();

      expect(find.text('Enviadas (2)'), findsOneWidget);
      expect(find.text('1 · Solicitada'), findsOneWidget);
      expect(find.text('1 · Descartada'), findsOneWidget);
      expect(
          find.textContaining('Enviada por ti a 3 participantes el 3 sep'),
          findsOneWidget);
      expect(
          find.textContaining(
              'Enviada por Ana Souto a Diego Martínez el 2 sep'),
          findsOneWidget);
      // Un solo destinatario: su estado sin número.
      expect(find.text('Denegada'), findsOneWidget);
      // La papelera solo en lo que ha enviado una misma.
      expect(find.byTooltip('Quitar del registro'), findsOneWidget);
    });

    testWidgets('desplegada: a quién se envió y el estado de cada uno',
        (tester) async {
      _escritorio(tester);
      await tester.pumpWidget(_app(_RepoFalso(), '/orientacion'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ver detalles').first);
      await tester.pumpAndSettle();

      expect(
          find.text('Enviada por ti a Lucía García, Diego Martínez y Sara Torres'),
          findsOneWidget);
      expect(find.text('Solicitada por 1 de 3'), findsOneWidget);
      expect(find.text('Gestión documental'), findsOneWidget);
      expect(find.textContaining('Solo puedes consultar el estado'),
          findsOneWidget);
      expect(find.text('Compartir con más participantes'), findsOneWidget);
    });

    testWidgets('«Enviadas por: solo yo» deja lo propio', (tester) async {
      _escritorio(tester);
      await tester.pumpWidget(_app(_RepoFalso(), '/orientacion'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Enviadas por: todo el equipo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Solo yo'));
      await tester.pumpAndSettle();

      expect(find.text('Enviadas por: solo yo'), findsOneWidget);
      expect(find.text('Auxiliar administrativo/a'), findsOneWidget);
      expect(find.text('Prácticas en marketing digital'), findsNothing);
    });
  });

  group('OS01 · lo que ya no se ve o ya se tiene', () {
    testWidgets('«Compartir con más» no ofrece a quien ya la tiene del equipo',
        (tester) async {
      _escritorio(tester);
      await tester.pumpWidget(_app(_RepoFalso(), '/orientacion'));
      await tester.pumpAndSettle();

      // El envío de Ana Souto a Diego Martínez.
      await tester.tap(find.text('Ver detalles').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Compartir con más participantes'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();

      final dialogo = find.byType(Dialog);
      expect(find.descendant(of: dialogo, matching: find.text('Lucía García Pérez')),
          findsOneWidget);
      expect(find.descendant(of: dialogo, matching: find.text('Diego Martínez')),
          findsNothing);
    });

    testWidgets('desactivado/a: el equipo deja de ver su estado (OS11)',
        (tester) async {
      _escritorio(tester);
      await tester.pumpWidget(_app(_RepoFalso(), '/orientacion', participantes: [
        for (final p in _participantes)
          p.uid == 'sara'
              ? _p('sara', 'Sara', 'Torres',
                  estado: EstadoVinculacion.desactivada)
              : p,
      ]));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver detalles').first);
      await tester.pumpAndSettle();

      expect(find.text('Desactivado/a'), findsOneWidget);
      expect(find.text('Descartada'), findsNothing, reason: 'el de Sara');
      expect(find.text('Solicitada por 1 de 2'), findsOneWidget);
    });
  });

  group('OS03 / OS06–OS08 · Guardadas y compartir', () {
    testWidgets('se comparte con quien se elige en «Para» y avisa',
        (tester) async {
      _escritorio(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo, '/orientacion?tab=guardadas',
          guardadas: const [
            SavedOpportunity(
                id: 'of9',
                type: OpportunityType.empleo,
                title: 'Recepcionista · media jornada',
                contextLabel: 'Guardado el 12 sep 2026'),
          ]));
      await tester.pumpAndSettle();
      expect(find.text('Guardadas (1)'), findsOneWidget);

      await tester.tap(find.text('Compartir con participante/s'));
      await tester.pumpAndSettle();

      final para = find.byType(TextField).first;
      await tester.tap(para);
      await tester.enterText(para, 'sa');
      await tester.pumpAndSettle();
      // Solo vinculados/as activos/as: Samuel está pendiente de validar.
      expect(find.text('1 coincidencia con «sa»'), findsOneWidget);
      expect(find.textContaining('Samuel'), findsNothing);

      await tester.tap(find.text('Sara Torres'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Compartir con 1'));
      await tester.pumpAndSettle();

      expect(repo.compartidos.single.destinatarios, ['sara']);
      expect(repo.compartidos.single.oportunidad['offerId'], 'of9');
      expect(find.text('Oportunidad compartida con 1 participante'),
          findsOneWidget);
    });

    testWidgets('OS06: compartir una oferta no espera a que InfoJobs responda',
        (tester) async {
      _escritorio(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo, '/orientacion/empleo'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Compartir con participante/s'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      // El diálogo ya está abierto aunque el detalle no haya llegado.
      final para = find
          .descendant(of: find.byType(Dialog), matching: find.byType(TextField))
          .first;
      await tester.tap(para);
      await tester.enterText(para, 'sa');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Sara Torres'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.text('Compartir con 1'));
      // Sin detalle, a los 8 s se comparte lo del buscador.
      await tester.pump(const Duration(seconds: 9));
      await tester.pumpAndSettle();

      expect(repo.compartidos.single.destinatarios, ['sara']);
      expect(repo.compartidos.single.oportunidad['offerId'], 'of1');
      expect(find.text('Oportunidad compartida con 1 participante'),
          findsOneWidget);
    });
  });

  group('OS09–OS13 · Participantes', () {
    testWidgets('pestañas con su número y validar una vinculación pendiente',
        (tester) async {
      _escritorio(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo, '/participantes'));
      await tester.pumpAndSettle();

      expect(find.text('Activos/as (3)'), findsOneWidget);
      expect(find.text('Rechazados/as (1)'), findsOneWidget);
      expect(find.text('1 solicitud pendiente de validar'),
          findsOneWidget);
      expect(find.text('9 · 1 solicitada'), findsOneWidget);
      expect(find.text('Las comparte con el equipo'), findsOneWidget);

      await tester.tap(find.text('Validar'));
      await tester.pumpAndSettle();
      expect(repo.cambios, [('samuel', EstadoVinculacion.activa)]);
    });

    testWidgets('el buscador mide lo de Figma: 38 px en escritorio, 43 en móvil',
        (tester) async {
      _escritorio(tester);
      await tester.pumpWidget(_app(_RepoFalso(), '/participantes'));
      await tester.pumpAndSettle();
      final buscador = find.widgetWithText(TextField, 'Buscar por nombre, apellidos o correo');
      expect(tester.getSize(buscador).height, moreOrLessEquals(38, epsilon: 0.5));

      tester.view.physicalSize = const Size(390, 1600);
      await tester.pumpAndSettle();
      expect(tester.getSize(buscador).height, moreOrLessEquals(43, epsilon: 0.5));
    });

    testWidgets('pendientes: primero la que más lleva esperando, por la fecha de la solicitud',
        (tester) async {
      _escritorio(tester);
      Participante pendiente(String uid, String nombre, DateTime registro, DateTime solicitud) =>
          Participante(
            uid: uid,
            nombre: nombre,
            apellidos: 'Ruiz',
            email: '$uid@gmail.com',
            proyecto: 'impulsa_centros',
            ambitoId: 'c1',
            ambitoNombre: 'IES Zalaeta',
            estado: EstadoVinculacion.pendiente,
            registradoEl: registro,
            estadoEl: solicitud,
          );
      await tester.pumpWidget(_app(_RepoFalso(), '/participantes', participantes: [
        // Se registró en marzo, pero pidió el cambio de centro ayer.
        pendiente('cambio', 'Carla', DateTime(2026, 3, 1), DateTime(2026, 11, 6)),
        pendiente('espera', 'Nora', DateTime(2026, 2, 1), DateTime(2026, 2, 1)),
      ]));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.textContaining('Nora Ruiz')).dy,
          lessThan(tester.getTopLeft(find.textContaining('Carla Ruiz')).dy));
    });

    testWidgets('pestaña vacía: sin filtros lo dice; con filtros, «Limpiar filtros»',
        (tester) async {
      _escritorio(tester);
      await tester.pumpWidget(_app(_RepoFalso(), '/participantes?tab=desactivados'));
      await tester.pumpAndSettle();
      expect(find.text('Todavía no hay participantes desactivados/as.'), findsOneWidget);
      expect(find.text('Limpiar filtros'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(_RepoFalso(), '/participantes'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextField, 'Buscar por nombre, apellidos o correo'), 'zzz');
      await tester.pumpAndSettle();
      expect(find.text('No hay participantes con estos filtros.'), findsOneWidget);

      await tester.tap(find.text('Limpiar filtros'));
      await tester.pumpAndSettle();
      expect(find.text('9 · 1 solicitada'), findsOneWidget, reason: 'vuelve la lista');
      expect(find.text('Limpiar filtros'), findsNothing);
    });

    testWidgets('si la lista no carga lo dice y «Reintentar» la vuelve a pedir',
        (tester) async {
      _escritorio(tester);
      var intentos = 0;
      await tester.pumpWidget(_app(_RepoFalso(), '/participantes',
          cargar: () => ++intentos == 1
              ? Stream.error(Exception('permission-denied'))
              : Stream.value(_participantes)));
      await tester.pumpAndSettle();
      expect(find.text('No se han podido cargar los participantes.'), findsOneWidget);
      expect(find.text('No hay participantes con estos filtros.'), findsNothing);

      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(intentos, 2);
      expect(find.text('9 · 1 solicitada'), findsOneWidget);
    });

    testWidgets('desactivar pide confirmación (OS11)', (tester) async {
      _escritorio(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo, '/participantes'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Más opciones').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Desactivar participante'));
      await tester.pumpAndSettle();
      expect(find.textContaining('¿Desactivar a'), findsOneWidget);

      await tester.tap(find.text('Desactivar'));
      await tester.pumpAndSettle();
      expect(repo.cambios.single.$2, EstadoVinculacion.desactivada);
    });

    testWidgets('«Centro» solo en Impulsa Centros', (tester) async {
      _escritorio(tester);
      await tester.pumpWidget(_app(_RepoFalso(), '/participantes'));
      await tester.pumpAndSettle();
      expect(find.text('Centro: todos'), findsOneWidget);

      // Otro ProviderScope: si no, se queda con el ámbito de antes.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(_RepoFalso(), '/participantes',
          yo: const AmbitoOrientador(
              uid: 'm1',
              nombre: 'Marta Rivas',
              proyecto: 'impulsa_empleo_joven',
              ambitos: ['cordoba'])));
      await tester.pumpAndSettle();
      expect(find.text('Centro: todos'), findsNothing);
      expect(find.text('Centro'), findsNothing, reason: 'ni la columna');
    });

    testWidgets('OS10b: los datos del registro se quedan como los dejó', (tester) async {
      _escritorio(tester);
      await tester.pumpWidget(_app(_RepoFalso(), '/participantes/lucia'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver datos del registro'));
      await tester.pumpAndSettle();
      expect(find.text('Ocultar datos del registro'), findsOneWidget);

      // Otra visita a la ficha: siguen desplegados.
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(_app(_RepoFalso(), '/participantes/lucia'));
      await tester.pumpAndSettle();
      expect(find.text('Ocultar datos del registro'), findsOneWidget);

      await tester.tap(find.text('Ocultar datos del registro'));
      await tester.pumpAndSettle();
    });

    testWidgets('OS10: las inactivas de la persona joven van en su pestaña',
        (tester) async {
      _escritorio(tester);
      await tester.pumpWidget(
          _app(_RepoFalso(), '/participantes/lucia', oportunidades: const [
        OportunidadDeParticipante(
            oportunidad: SavedOpportunity(
                id: 'a', type: OpportunityType.empleo, title: 'Camarera')),
        OportunidadDeParticipante(
            oportunidad: SavedOpportunity(
                id: 'b',
                type: OpportunityType.empleo,
                title: 'Reponedora',
                status: OpportunityStatus.descartada)),
      ]));
      await tester.pumpAndSettle();

      expect(find.text('Camarera'), findsOneWidget);
      expect(find.text('Reponedora'), findsNothing);

      await tester.tap(find.text('Inactivas (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Reponedora'), findsOneWidget);
      expect(find.text('Camarera'), findsNothing);
    });

    testWidgets('OS10: si la nota editada no se guarda, lo escrito sigue ahí',
        (tester) async {
      _escritorio(tester);
      final repo = _RepoFalso()..fallaAlGuardarNota = true;
      await tester.pumpWidget(_app(repo, '/participantes/lucia'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Opciones de la nota'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Editar nota'));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextField, 'Primera reunión'), 'Reunión con su madre');
      await tester.tap(find.text('Guardar'));
      await tester.pumpAndSettle();

      expect(find.text('No se ha podido guardar la nota. Inténtalo de nuevo.'),
          findsOneWidget);
      expect(find.widgetWithText(TextField, 'Reunión con su madre'),
          findsOneWidget);
    });

    testWidgets('Rechazados/as: «Aceptar» la pasa a Activos/as',
        (tester) async {
      _escritorio(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo, '/participantes?tab=rechazados'));
      await tester.pumpAndSettle();

      expect(find.text('Pablo Ríos'), findsOneWidget);
      await tester.tap(find.text('Aceptar'));
      await tester.pumpAndSettle();
      expect(repo.cambios, [('pablo', EstadoVinculacion.activa)]);
    });
  });
}
