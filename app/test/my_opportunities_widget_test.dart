import 'dart:async';

import 'package:app/data/auth_repository.dart';
import 'package:app/data/saved_opportunity_repository.dart';
import 'package:app/domain/job_offer.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:app/ui/components/oportunidades.dart';
import 'package:app/ui/screens/my_opportunities.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:app/data/permiso_equipo.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Repositorio en memoria: registra lo que la pantalla le pide y devuelve la
/// lista actualizada, para poder comprobar el flujo completo de cada control.
class _RepoFalso implements SavedOpportunityRepository {
  _RepoFalso(this._items, {this.tieneEquipo = true, this.permitido = false});

  List<SavedOpportunity> _items;
  final bool tieneEquipo;
  bool permitido;
  final List<String> llamadas = [];
  final Set<String> avisosVistos = {};

  final _controlador = StreamController<List<SavedOpportunity>>.broadcast();

  List<SavedOpportunity> get items => _items;

  void _emitir() {
    _items = [..._items]..sort((a, b) => a.order.compareTo(b.order));
    _controlador.add(_items);
  }

  @override
  Stream<List<SavedOpportunity>> watchOpportunities(String uid) =>
      Stream<List<SavedOpportunity>>.value(_items).asyncExpand(
        (inicial) async* {
          yield inicial;
          yield* _controlador.stream;
        },
      );

  @override
  Stream<Set<String>> watchSavedIds(String uid) =>
      Stream.value(_items.map((o) => o.id).toSet());

  @override
  Future<void> setStatus(
      String uid, String id, OpportunityStatus status) async {
    llamadas.add('setStatus:$id:${status.key}');
    _items = _items
        .map((o) => o.id == id ? o.copyWith(status: status) : o)
        .toList();
    _emitir();
  }

  @override
  Stream<({bool tieneEquipo, bool permitido})> watchPermisoEquipo(
          String uid) =>
      Stream.value((tieneEquipo: tieneEquipo, permitido: permitido));

  @override
  Future<void> setPermisoEquipo(String uid, bool permitido) async {
    llamadas.add('setPermisoEquipo:$permitido');
    this.permitido = permitido;
  }

  @override
  Future<void> swapOrder(
      String uid, SavedOpportunity a, SavedOpportunity b) async {
    llamadas.add('swapOrder:${a.id}<->${b.id}');
    _items = _items.map((o) {
      if (o.id == a.id) return o.copyWith(order: b.order);
      if (o.id == b.id) return o.copyWith(order: a.order);
      return o;
    }).toList();
    _emitir();
  }

  @override
  Future<void> setOrders(String uid, Map<String, int> orders) async {
    llamadas.add(
        'setOrders:${orders.entries.map((e) => '${e.key}=${e.value}').join(',')}');
    _items = _items
        .map((o) =>
            orders.containsKey(o.id) ? o.copyWith(order: orders[o.id]) : o)
        .toList();
    _emitir();
  }

  @override
  Future<String> shareWithOrientator({
    required String opportunityId,
    required String email,
    String message = '',
  }) async {
    llamadas.add('share:$opportunityId:$email:$message');
    return 'Marta Rivas';
  }

  @override
  Future<void> markAsSeen(String uid, String id) async {
    llamadas.add('markAsSeen:$id');
  }

  @override
  Future<void> delete(String uid, String id) async {
    llamadas.add('delete:$id');
  }

  @override
  Future<void> restore(String uid, String id, Map<String, dynamic> data) async {
    llamadas.add('restore:$id');
  }

  @override
  Future<void> addJobOfferDetail(
      String uid, String id, Map<String, dynamic> data) async {
    llamadas.add('addJobOfferDetail:$id');
  }

  @override
  Stream<Set<String>> watchAvisosVistos(String uid) =>
      Stream.value({...avisosVistos});

  @override
  Future<void> marcarAvisoVisto(String uid, String aviso) async {
    llamadas.add('marcarAvisoVisto:$aviso');
    avisosVistos.add(aviso);
  }

  @override
  Future<void> dismissDeadlineReminder(String uid, Iterable<String> ids) async {
    llamadas.add('dismissDeadlineReminder:${ids.join(',')}');
  }

  @override
  Future<void> saveJobOffer(String uid, JobOffer offer) async {
    llamadas.add('saveJobOffer:${offer.id}');
  }

  @override
  Future<void> saveTraining(
      String uid, String id, Map<String, dynamic> data) async {
    llamadas.add('saveTraining:$id');
  }

  @override
  Future<String> createCustom(String uid, Map<String, dynamic> data) async {
    llamadas.add('createCustom');
    return 'nuevo';
  }

  @override
  Future<void> updateCustom(
      String uid, String id, Map<String, dynamic> data) async {
    llamadas.add('updateCustom:$id');
  }
}

/// AuthRepository mínimo: la pantalla solo le pide el uid.
class _AuthFalso implements AuthRepository {
  _AuthFalso({this.conSesion = true});
  final bool conSesion;

  @override
  User? get currentUser => conSesion ? _UserFalso() : null;

  @override
  Stream<User?> authStateChanges() => Stream.value(currentUser);

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _UserFalso implements User {
  @override
  String get uid => 'u1';

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

SavedOpportunity _op(
  String id, {
  String titulo = 'Oferta',
  OpportunityType tipo = OpportunityType.empleo,
  OpportunityStatus estado = OpportunityStatus.sinSolicitar,
  String recibidaDe = '',
  bool nueva = false,
  int orden = 0,
  List<OpportunityDetailRow> filas = const [],
  DateTime? estadoEl,
}) {
  return SavedOpportunity(
    id: id,
    type: tipo,
    title: titulo,
    entity: 'Entidad $id',
    status: estado,
    originLabel: recibidaDe,
    isNew: nueva,
    order: orden,
    detailRows: filas,
    statusAt: estadoEl,
  );
}

/// La pantalla usa context.go/push, así que necesita un router de verdad. Se
/// guardan las rutas visitadas para comprobar a dónde lleva cada control.
class _Banco {
  final List<String> rutas = [];
}

Widget _app(_RepoFalso repo, _Banco banco,
    {String consulta = '', bool conSesion = true}) {
  final router = GoRouter(
    initialLocation: '/oportunidades$consulta',
    routes: [
      GoRoute(
        path: '/oportunidades',
        builder: (context, state) {
          final q = state.uri.queryParameters;
          banco.rutas.add(state.uri.toString());
          return MyOpportunitiesPage(
            tab: q['tab'] ?? 'activas',
            tipo: q['tipo'] ?? 'todas',
            soloRecibidas: q['recibidas'] == '1',
            orden: q['orden'] ?? 'personalizado',
            busqueda: q['q'] ?? '',
            abierta: q['abierta'],
          );
        },
        routes: [
          GoRoute(
            path: 'nueva',
            builder: (context, state) {
              banco.rutas.add(state.uri.toString());
              return const Scaffold(body: Text('FORMULARIO'));
            },
          ),
          GoRoute(
            path: 'empleo',
            builder: (context, state) {
              banco.rutas.add(state.uri.toString());
              return const Scaffold(body: Text('BUSCADOR EMPLEO'));
            },
          ),
        ],
      ),
    ],
  );

  return ProviderScope(
    overrides: [
      savedOpportunityRepositoryProvider.overrideWithValue(repo),
      savedOpportunitiesProvider
          .overrideWith((ref) => repo.watchOpportunities('u')),
      authRepositoryProvider
          .overrideWithValue(_AuthFalso(conSesion: conSesion)),
      vinculacionJovenProvider.overrideWith((ref) => Stream.value(null)),
    ],
    child: MaterialApp.router(
        routerConfig: router, theme: ThemeData(fontFamily: 'Rubik')),
  );
}

void _ventana(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// El ancho de los frames móviles del Figma.
void _movil(WidgetTester tester) {
  tester.view.physicalSize = const Size(390, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// Con la fuente de pruebas cada letra es un cuadrado y todo mide el doble:
/// para comprobar desbordes a 390 px hace falta la fuente de verdad.
Future<void> _rubik() async {
  final rubik = FontLoader('Rubik')
    ..addFont(rootBundle.load('assets/fonts/Rubik-Regular.ttf'))
    ..addFont(rootBundle.load('assets/fonts/Rubik-SemiBold.ttf'));
  await rubik.load();
}

/// Elige un estado en el selector de la tarjeta (14b).
Future<void> _elegirEstado(WidgetTester tester, String actual, String nuevo) async {
  await tester.tap(find.text(actual).first);
  await tester.pumpAndSettle();
  await tester.tap(find.text(nuevo).last);
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(_rubik);

  group('01 · estado inicial', () {
    testWidgets('sin nada guardado sale el estado vacío con sus entradas',
        (tester) async {
      _ventana(tester);
      await tester.pumpWidget(_app(_RepoFalso([]), _Banco()));
      await tester.pumpAndSettle();

      expect(find.text('Añade tu primera oportunidad'), findsOneWidget);
      // Formación fuera por ahora (sin catálogo).
      expect(find.text('Formación'), findsNothing);
      expect(find.text('Empleo'), findsOneWidget);
      expect(find.text('Personalizada'), findsOneWidget);
      // Con la lista vacía no tiene sentido enseñar filtros ni pestañas.
      expect(find.textContaining('Activas ('), findsNothing);
    });

    testWidgets('con datos salen pestañas, filtros y el contador',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([
        _op('a', orden: 0),
        _op('b', estado: OpportunityStatus.descartada, orden: 1),
      ]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      expect(find.text('Activas (1)'), findsOneWidget);
      expect(find.text('Inactivas (1)'), findsOneWidget);
      // Sin paginación; con la lista entera, el contador va al pie (12, 14e).
      expect(find.text('1 oportunidad activa'), findsOneWidget);
      expect(find.textContaining('Mostrando'), findsNothing);
      expect(find.textContaining('Cargar'), findsNothing);
    });

    testWidgets('M01: en móvil el contador va en su fila, junto al orden',
        (tester) async {
      _movil(tester);
      final repo = _RepoFalso([
        _op('a', orden: 0),
        _op('b', estado: OpportunityStatus.descartada, orden: 1),
      ]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      expect(find.text('1 oportunidad activa'), findsOneWidget);
      expect(find.text('Orden: Personalizado'), findsOneWidget);
      expect(tester.takeException(), isNull,
          reason: 'nada se sale de los 390 px');
    });
  });

  group('01 · cada control lleva a donde dice', () {
    testWidgets('el estado vacío: "Empleo" abre el buscador', (tester) async {
      _ventana(tester);
      final banco = _Banco();
      await tester.pumpWidget(_app(_RepoFalso([]), banco));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Buscar ofertas de trabajo'));
      await tester.pumpAndSettle();

      expect(find.text('BUSCADOR EMPLEO'), findsOneWidget);
    });

    testWidgets('"Nueva oportunidad" abre el selector y lleva al formulario',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([_op('a')]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Nueva oportunidad'));
      await tester.pumpAndSettle();
      expect(find.text('¿Qué quieres añadir?'), findsOneWidget);

      await tester.tap(find.text('Añadir a mano cualquier otra'));
      await tester.pumpAndSettle();

      expect(find.text('FORMULARIO'), findsOneWidget);
    });

    testWidgets('el lápiz abre el formulario en modo edición con el id',
        (tester) async {
      _ventana(tester);
      final banco = _Banco();
      await tester.pumpWidget(_app(_RepoFalso([_op('abc')]), banco));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Editar'));
      await tester.pumpAndSettle();

      expect(find.text('FORMULARIO'), findsOneWidget);
      // `last` no sirve: la lista vuelve a construirse detrás del push.
      expect(banco.rutas.any((r) => r.contains('id=abc')), isTrue,
          reason: 'el lápiz debe llevar el id al formulario');
    });
  });

  group('14 · estados', () {
    testWidgets('cada tarjeta lleva su estado, sin compartir ni papelera',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([
        _op('a', orden: 0),
        _op('b', estado: OpportunityStatus.solicitada, orden: 1),
      ]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      expect(find.text('Sin solicitar'), findsOneWidget);
      expect(find.text('Solicitada'), findsOneWidget);
      expect(find.byTooltip('Descartar'), findsNothing);
      expect(find.byTooltip('Compartir con tu orientador/a'), findsNothing);
    });

    testWidgets('14b: el selector explica cada estado y avisa de quién lo ve',
        (tester) async {
      for (final movil in [false, true]) {
        movil ? _movil(tester) : _ventana(tester);
        await tester.pumpWidget(
            _app(_RepoFalso([_op('a', titulo: 'Una oferta')]), _Banco()));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Sin solicitar').first);
        await tester.pumpAndSettle();

        for (final texto in [
          'Aún no la has pedido',
          'Ya has enviado tu solicitud',
          'INACTIVA · pasa a «Inactivas»',
          'No te han aceptado',
          'Ya no te interesa',
          'Tu equipo de orientación verá el estado que elijas.',
        ]) {
          expect(find.text(texto), findsOneWidget, reason: texto);
        }
        // M14b: hoja con su título y el de la oportunidad.
        expect(find.text('Estado de la oportunidad'),
            movil ? findsOneWidget : findsNothing);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('«Solicitada» la deja en Activas', (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([_op('a', titulo: 'Una oferta')]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      await _elegirEstado(tester, 'Sin solicitar', 'Solicitada');

      expect(repo.llamadas, contains('setStatus:a:solicitada'));
      expect(find.text('Activas (1)'), findsOneWidget);
      expect(find.text('Deshacer'), findsNothing);
    });

    testWidgets('«Descartada» la pasa a Inactivas y ofrece deshacer (09b)',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([_op('a', titulo: 'Una oferta')]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      await _elegirEstado(tester, 'Sin solicitar', 'Descartada');

      expect(repo.llamadas, contains('setStatus:a:descartada'));
      expect(find.text('Oportunidad descartada. La encontrarás en «Inactivas».'),
          findsOneWidget);
      expect(find.text('Deshacer'), findsOneWidget);
      expect(find.text('Activas (0)'), findsOneWidget);
      expect(find.text('Inactivas (1)'), findsOneWidget);

      await tester.tap(find.text('Deshacer'));
      await tester.pumpAndSettle();
      expect(repo.llamadas, contains('setStatus:a:sin_solicitar'));
      expect(find.text('Activas (1)'), findsOneWidget);
    });

    testWidgets('el aviso de deshacer se va solo', (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([_op('a', titulo: 'Una oferta')]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      await _elegirEstado(tester, 'Sin solicitar', 'Descartada');
      // Se quedaba fijo: con acción, Flutter no lo oculta si no se le dice.
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();
      expect(find.text('Deshacer'), findsNothing);
    });

    testWidgets('en Inactivas se recupera cambiando el estado',
        (tester) async {
      _ventana(tester);
      final repo =
          _RepoFalso([_op('a', estado: OpportunityStatus.denegada)]);
      await tester
          .pumpWidget(_app(repo, _Banco(), consulta: '?tab=inactivas'));
      await tester.pumpAndSettle();

      expect(find.text('Restaurar'), findsNothing);
      // 14e: el aviso arriba; al cerrarlo, la nota de los 90 días (07).
      expect(find.text('Aquí están las oportunidades denegadas o descartadas'),
          findsOneWidget);
      expect(find.textContaining('se guardan 90 días'), findsNothing);
      await tester.tap(find.text('Entendido'));
      await tester.pumpAndSettle();
      expect(find.textContaining('se guardan 90 días'), findsOneWidget);

      await _elegirEstado(tester, 'Denegada', 'Sin solicitar');
      expect(repo.llamadas, contains('setStatus:a:sin_solicitar'));
      expect(find.text('Activas (1)'), findsOneWidget);
    });

    testWidgets('un enlace antiguo a Descartadas abre Inactivas',
        (tester) async {
      _ventana(tester);
      final repo =
          _RepoFalso([_op('a', estado: OpportunityStatus.descartada)]);
      await tester
          .pumpWidget(_app(repo, _Banco(), consulta: '?tab=descartadas'));
      await tester.pumpAndSettle();

      expect(find.text('Descartada'), findsOneWidget);
    });

    testWidgets(
        'Inactivas va por fecha de cambio y el orden de Activas se conserva',
        (tester) async {
      _ventana(tester);
      final banco = _Banco();
      final repo = _RepoFalso([
        _op('activa', orden: 0),
        _op('antigua',
            titulo: 'Inactiva antigua',
            estado: OpportunityStatus.descartada,
            orden: 1,
            estadoEl: DateTime(2026, 8, 30)),
        _op('reciente',
            titulo: 'Inactiva reciente',
            estado: OpportunityStatus.denegada,
            orden: 2,
            estadoEl: DateTime(2026, 9, 4)),
      ]);
      await tester.pumpWidget(
          _app(repo, banco, consulta: '?tab=inactivas&orden=personalizado'));
      await tester.pumpAndSettle();

      expect(find.text('Orden: Recientes'), findsOneWidget);
      final y = (String t) => tester.getTopLeft(find.text(t)).dy;
      expect(y('Inactiva reciente'), lessThan(y('Inactiva antigua')));

      await tester.tap(find.text('Activas (1)'));
      await tester.pumpAndSettle();
      expect(banco.rutas.last, contains('orden=personalizado'));
    });
  });

  group('14 · permiso para el equipo de orientación', () {
    testWidgets('activarlo lo guarda; retirarlo avisa con deshacer (14c)',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([_op('a')]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      expect(find.text('Tu equipo de orientación'), findsOneWidget);
      await tester.tap(find.byType(Interruptor));
      await tester.pumpAndSettle();
      expect(repo.llamadas, contains('setPermisoEquipo:true'));
      expect(find.text('Deshacer'), findsNothing);
    });

    testWidgets('sin equipo (sin proyecto) el interruptor va desactivado (14d)',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([_op('a')], tieneEquipo: false);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      final interruptor = tester.widget<Interruptor>(find.byType(Interruptor));
      expect(interruptor.onCambiar, isNull);
      expect(interruptor.valor, isFalse);
      expect(find.text('Aún no tienes equipo de orientación'), findsOneWidget);
      expect(find.textContaining('Cuando te vincules a un equipo'), findsOneWidget);
    });

    testWidgets('sin el permiso, el bloque dice que solo ven lo que envían (14c)',
        (tester) async {
      _ventana(tester);
      await tester.pumpWidget(_app(_RepoFalso([_op('a')]), _Banco()));
      await tester.pumpAndSettle();
      expect(find.textContaining('Ven solo las oportunidades que te envían'),
          findsOneWidget);
    });

    testWidgets('retirarlo avisa con el texto del Figma y deshace (14c)',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([_op('a')], permitido: true);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Interruptor));
      await tester.pumpAndSettle();
      expect(
          find.text('Tu equipo de orientación ya no ve las oportunidades que añades tú. Sigue viendo las que te envía.'),
          findsOneWidget);
      await tester.tap(find.text('Deshacer'));
      await tester.pumpAndSettle();
      expect(repo.llamadas, ['setPermisoEquipo:false', 'setPermisoEquipo:true']);
    });

    testWidgets('también en el estado vacío', (tester) async {
      _ventana(tester);
      await tester.pumpWidget(_app(_RepoFalso([]), _Banco()));
      await tester.pumpAndSettle();
      expect(find.text('Tu equipo de orientación'), findsOneWidget);
    });
  });

  group('01 · reordenar', () {
    testWidgets('la flecha de bajar intercambia con la siguiente',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([
        _op('primera', titulo: 'Primera', orden: 0),
        _op('segunda', titulo: 'Segunda', orden: 1),
      ]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Bajar').first);
      await tester.pumpAndSettle();

      expect(repo.llamadas, contains('swapOrder:primera<->segunda'));
    });

    testWidgets('la primera no puede subir y la última no puede bajar',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([
        _op('primera', orden: 0),
        _op('segunda', orden: 1),
      ]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Subir').first);
      await tester.tap(find.bySemanticsLabel('Bajar').last);
      await tester.pumpAndSettle();

      expect(repo.llamadas, isEmpty,
          reason: 'los extremos no deben mover nada');
    });

    testWidgets('con orden "Recientes" no se puede reordenar a mano',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([_op('a', orden: 0), _op('b', orden: 1)]);
      await tester
          .pumpWidget(_app(repo, _Banco(), consulta: '?orden=recientes'));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Bajar').first);
      await tester.pumpAndSettle();

      expect(repo.llamadas, isEmpty);
    });
  });

  group('01 · aviso de cómo ordenar', () {
    testWidgets('"Entendido" lo cierra y no vuelve', (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([_op('a')]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      expect(find.textContaining('Puedes colocar tus oportunidades'),
          findsOneWidget);

      await tester.tap(find.text('Entendido'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Puedes colocar tus oportunidades'),
          findsNothing);
      // Se recuerda para esta persona, no solo durante la sesión.
      expect(repo.llamadas, contains('marcarAvisoVisto:ordenOportunidades'));
    });

    testWidgets('aviso de etiquetas: sale al ver detalles y la ✕ lo cierra para siempre',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([
        _op('a', filas: const [
          OpportunityDetailRow(label: 'Funciones', value: 'Atender al público'),
        ]),
      ]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      expect(find.textContaining('Las etiquetas las asigna la empresa'),
          findsNothing);

      await tester.tap(find.text('Ver detalles'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Las etiquetas las asigna la empresa'),
          findsOneWidget);

      await tester.tap(find.byTooltip('Cerrar aviso'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Las etiquetas las asigna la empresa'),
          findsNothing);
      expect(repo.llamadas, contains('marcarAvisoVisto:etiquetasInfojobs'));
    });

    testWidgets('ya cerrado otra vez no vuelve a salir', (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([_op('a')])
        ..avisosVistos.add('ordenOportunidades');
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      expect(find.textContaining('Puedes colocar tus oportunidades'),
          findsNothing);
    });

    testWidgets('con orden "Recientes" el aviso no aparece', (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([_op('a')]);
      await tester
          .pumpWidget(_app(repo, _Banco(), consulta: '?orden=recientes'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Puedes colocar tus oportunidades'),
          findsNothing);
    });
  });

  group('01b · ver detalles', () {
    testWidgets('despliega el detalle y el estado viaja en la URL',
        (tester) async {
      _ventana(tester);
      final banco = _Banco();
      final repo = _RepoFalso([
        _op('a', filas: const [
          OpportunityDetailRow(label: 'Funciones', value: 'Atender al público'),
        ]),
      ]);
      await tester.pumpWidget(_app(repo, banco));
      await tester.pumpAndSettle();

      expect(find.text('Funciones'), findsNothing);

      await tester.tap(find.text('Ver detalles'));
      await tester.pumpAndSettle();

      expect(find.text('Funciones'), findsOneWidget);
      expect(find.text('Atender al público'), findsOneWidget);
      expect(banco.rutas.any((r) => r.contains('abierta=a')), isTrue);
    });

    testWidgets('abrir otra tarjeta no cierra la primera (01b)',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([
        _op('a', orden: 0, filas: const [
          OpportunityDetailRow(label: 'Funciones', value: 'x')
        ]),
        _op('b', orden: 1, filas: const [
          OpportunityDetailRow(label: 'Qué ofrece', value: 'y')
        ]),
      ]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ver detalles').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver detalles'));
      await tester.pumpAndSettle();
      expect(find.text('Funciones'), findsOneWidget);
      expect(find.text('Qué ofrece'), findsOneWidget);

      await tester.tap(find.text('Ocultar detalles').first);
      await tester.pumpAndSettle();
      expect(find.text('Funciones'), findsNothing);
      expect(find.text('Qué ofrece'), findsOneWidget);
    });

    testWidgets('una oportunidad sin detalle no enseña el botón',
        (tester) async {
      _ventana(tester);
      await tester.pumpWidget(_app(_RepoFalso([_op('a')]), _Banco()));
      await tester.pumpAndSettle();

      expect(find.text('Ver detalles'), findsNothing);
    });
  });

  _pruebasSinSesion();

  group('12 · recibidas', () {
    testWidgets('el chip solo sale si hay recibidas y filtra al pulsarlo',
        (tester) async {
      _ventana(tester);
      final banco = _Banco();
      final repo = _RepoFalso([
        _op('propia', titulo: 'Propia', orden: 0),
        _op('recibida',
            titulo: 'Recibida',
            recibidaDe: 'Recibida de Marta Rivas · orientadora',
            nueva: true,
            orden: 1),
      ]);
      await tester.pumpWidget(_app(repo, banco));
      await tester.pumpAndSettle();

      expect(find.text('Recibidas (1) · 1 nueva'), findsOneWidget);
      expect(find.text('Recibida de Marta Rivas · orientadora'), findsOneWidget);

      await tester.tap(find.text('Recibidas (1) · 1 nueva'));
      await tester.pumpAndSettle();

      expect(banco.rutas.any((r) => r.contains('recibidas=1')), isTrue);
      expect(find.text('Recibida'), findsOneWidget);
      expect(find.text('Propia'), findsNothing);
    });

    testWidgets('14f: al abrirla deja de ser «Nueva» y enseña la nota',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([
        const SavedOpportunity(
          id: 'recibida',
          type: OpportunityType.empleo,
          title: 'Auxiliar administrativo/a',
          originLabel: 'Recibida de Marta Rivas · orientadora',
          isNew: true,
          enviadaPorNombre: 'Marta Rivas',
          mensajeEquipo: 'No piden experiencia, así que puedes echarla.',
          footer: 'Recibida de Marta Rivas el 3 sep 2026',
        ),
      ]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ver detalles'));
      await tester.pumpAndSettle();

      expect(repo.llamadas, contains('markAsSeen:recibida'));
      expect(find.text('Nota de Marta Rivas'), findsOneWidget);
      expect(find.text('No piden experiencia, así que puedes echarla.'),
          findsOneWidget);
      expect(find.textContaining('No hay chat en las oportunidades'),
          findsOneWidget);
    });

    testWidgets('01b: recibida sin nota, sin «No hay chat»', (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([
        const SavedOpportunity(
          id: 'recibida',
          type: OpportunityType.empleo,
          title: 'Auxiliar administrativo/a',
          originLabel: 'Recibida de Marta Rivas · orientadora',
          footer: 'Recibida el 3 sep 2026',
        ),
      ]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ver detalles'));
      await tester.pumpAndSettle();
      expect(find.textContaining('No hay chat'), findsNothing);
    });

    testWidgets('la nota y «No hay chat» son solo del/de la joven', (tester) async {
      const o = SavedOpportunity(
        id: 'r',
        type: OpportunityType.empleo,
        title: 'Auxiliar',
        originLabel: 'Recibida de Marta Rivas · orientadora',
        enviadaPorNombre: 'Marta Rivas',
        mensajeEquipo: 'Échala.',
      );
      for (final delJoven in [false, true]) {
        await tester.pumpWidget(MaterialApp(
            home: Scaffold(
                body: DetalleOportunidad(
                    oportunidad: o, movil: false, delJoven: delJoven))));
        expect(find.text('Nota de Marta Rivas'),
            delJoven ? findsOneWidget : findsNothing);
        expect(find.textContaining('No hay chat'),
            delJoven ? findsOneWidget : findsNothing);
      }
    });

    testWidgets('sin recibidas el chip no aparece', (tester) async {
      _ventana(tester);
      await tester.pumpWidget(_app(_RepoFalso([_op('a')]), _Banco()));
      await tester.pumpAndSettle();

      expect(find.textContaining('Recibidas ('), findsNothing);
    });
  });
}

// ── Sin sesión, ningún control puede fallar en silencio ──
void _pruebasSinSesion() {
  group('sin sesión', () {
    testWidgets('cambiar el estado avisa en vez de no hacer nada',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([_op('a')]);
      await tester.pumpWidget(_app(repo, _Banco(), conSesion: false));
      await tester.pumpAndSettle();

      await _elegirEstado(tester, 'Sin solicitar', 'Descartada');

      expect(find.text('Inicia sesión para gestionar tus oportunidades.'),
          findsOneWidget);
      expect(repo.llamadas, isEmpty);
    });

    testWidgets('reordenar avisa en vez de no hacer nada', (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([_op('a', orden: 0), _op('b', orden: 1)]);
      await tester.pumpWidget(_app(repo, _Banco(), conSesion: false));
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel('Bajar').first);
      await tester.pumpAndSettle();

      expect(find.text('Inicia sesión para gestionar tus oportunidades.'),
          findsOneWidget);
      expect(repo.llamadas, isEmpty);
    });
  });

  group('01 · carga automática', () {
    testWidgets('enseña una tanda y trae el resto al llegar al final',
        (tester) async {
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      final repo = _RepoFalso([
        for (var i = 0; i < 40; i++) _op('o$i', titulo: 'Oferta $i', orden: i),
      ]);
      // El indicador gira mientras quedan por cargar: pumpAndSettle no
      // terminaría nunca.
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Oferta 39', skipOffstage: false), findsNothing);
      expect(find.text('Cargando más oportunidades…', skipOffstage: false),
          findsOneWidget);

      for (var i = 0; i < 6; i++) {
        await tester.drag(
            find.byType(CustomScrollView), const Offset(0, -3000));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
      }

      expect(find.text('Oferta 39', skipOffstage: false), findsOneWidget);
      expect(find.text('Cargando más oportunidades…', skipOffstage: false),
          findsNothing);
    });
  });

  group('01 · arrastrar para reordenar', () {
    testWidgets('soltar la primera tras la segunda reparte sus huecos de orden',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([
        _op('primera', titulo: 'Primera', orden: 3),
        _op('segunda', titulo: 'Segunda', orden: 7),
        _op('tercera', titulo: 'Tercera', orden: 9),
      ]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      final asa = find.byIcon(Icons.drag_indicator).first;
      final alto = tester
          .getSize(find
              .ancestor(
                of: find.text('Primera'),
                matching: find.byType(Padding),
              )
              .first)
          .height;
      final gesto = await tester.startGesture(tester.getCenter(asa));
      await tester.pump(const Duration(milliseconds: 50));
      for (var i = 0; i < 10; i++) {
        await gesto.moveBy(Offset(0, alto * 1.6 / 10));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesto.up();
      await tester.pumpAndSettle();

      // Las dos primeras intercambian los huecos 3 y 7; la tercera no se toca.
      expect(repo.llamadas, contains('setOrders:segunda=3,primera=7'));
    });
  });

  group('un solo filtro a la vez', () {
    final datos = [
      _op('a', recibidaDe: 'Recibida de Marta Rivas · orientadora'),
      _op('b', tipo: OpportunityType.personalizada, orden: 1),
    ];

    testWidgets('con "Recibidas" activo, "Todas" lo quita', (tester) async {
      _ventana(tester);
      final banco = _Banco();
      await tester.pumpWidget(
          _app(_RepoFalso(datos), banco, consulta: '?recibidas=1'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Todas'));
      await tester.pumpAndSettle();

      final ruta = Uri.parse(banco.rutas.last);
      expect(ruta.queryParameters['recibidas'], isNull);
      expect(ruta.queryParameters['tipo'], 'todas');
      expect(find.text('Entidad b'), findsOneWidget);
    });

    testWidgets('"Recibidas" quita el tipo elegido', (tester) async {
      _ventana(tester);
      final banco = _Banco();
      await tester.pumpWidget(
          _app(_RepoFalso(datos), banco, consulta: '?tipo=personalizada'));
      await tester.pumpAndSettle();

      await tester.tap(find.textContaining('Recibidas ('));
      await tester.pumpAndSettle();

      final ruta = Uri.parse(banco.rutas.last);
      expect(ruta.queryParameters['recibidas'], '1');
      expect(ruta.queryParameters['tipo'], 'todas');
    });
  });

  group('01c · aviso de plazo', () {
    SavedOpportunity beca({bool avisar = true}) {
      final hoy = DateTime.now();
      return SavedOpportunity(
        id: 'beca',
        type: OpportunityType.personalizada,
        title: 'Beca Erasmus+',
        entity: 'SEPIE',
        deadlineAt: DateTime(hoy.year, hoy.month, hoy.day + 3),
        remindBeforeDeadline: avisar,
      );
    }

    testWidgets('sale bajo la cabecera y al cerrarlo no vuelve',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([beca(), _op('otra', orden: 1)]);
      await tester.pumpWidget(_app(repo, _Banco()));
      await tester.pumpAndSettle();

      expect(find.text('Quedan 3 días para inscribirte en «Beca Erasmus+»'),
          findsOneWidget);
      expect(find.textContaining('Cierra en 3 días · '), findsOneWidget);

      await tester.tap(find.byTooltip('Cerrar aviso de plazo'));
      await tester.pumpAndSettle();

      expect(find.textContaining('para inscribirte en'), findsNothing);
      expect(repo.llamadas, contains('dismissDeadlineReminder:beca'));
      // La cuenta atrás de la tarjeta sigue.
      expect(find.textContaining('Cierra en 3 días · '), findsOneWidget);
    });

    testWidgets('"Ver oportunidad" abre la tarjeta y cierra el aviso',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso([_op('otra'), beca()]);
      final banco = _Banco();
      await tester
          .pumpWidget(_app(repo, banco, consulta: '?tipo=empleo&q=nada'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ver oportunidad'));
      await tester.pumpAndSettle();

      // Sin los filtros que la escondían y con sus detalles abiertos.
      final ruta = Uri.parse(banco.rutas.last);
      expect(ruta.queryParameters['tipo'], 'todas');
      expect(ruta.queryParameters['q'], isNull);
      expect(ruta.queryParameters['abierta'], 'beca');
      expect(repo.llamadas, contains('dismissDeadlineReminder:beca'));
      expect(find.textContaining('para inscribirte en'), findsNothing);
    });

    testWidgets('sin "Avísame" no hay aviso, pero sí cuenta atrás',
        (tester) async {
      _ventana(tester);
      await tester
          .pumpWidget(_app(_RepoFalso([beca(avisar: false)]), _Banco()));
      await tester.pumpAndSettle();

      expect(find.textContaining('para inscribirte en'), findsNothing);
      expect(find.textContaining('Cierra en 3 días · '), findsOneWidget);
    });
  });
}
