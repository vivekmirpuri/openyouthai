import 'package:app/data/auth_repository.dart';
import 'package:app/data/saved_opportunity_repository.dart';
import 'package:app/ui/screens/training_search.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Fuente falsa: la real está sin decidir, pero la pantalla ya debe funcionar
/// entera en cuanto se le enchufe una.
class _FuenteFalsa implements TrainingSearchSource {
  final List<TrainingQuery> consultas = [];
  List<Training> respuesta = const [];

  @override
  Future<List<Training>> search(TrainingQuery query) async {
    consultas.add(query);
    return respuesta;
  }
}

/// Guarda lo que se añade a Mis oportunidades.
class _RepoFalso implements SavedOpportunityRepository {
  final guardadas = <String, Map<String, dynamic>>{};
  @override
  Future<void> saveTraining(String uid, String id, Map<String, dynamic> data) async =>
      guardadas[id] = data;
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _AuthFalso implements AuthRepository {
  @override
  User? get currentUser => _UserFalso();
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _UserFalso implements User {
  @override
  String get uid => 'u1';
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Widget _app({TrainingSearchSource? fuente, _RepoFalso? repo, Set<String> yaGuardadas = const {}}) {
  final router = GoRouter(
    initialLocation: '/oportunidades/formacion',
    routes: [
      GoRoute(
        path: '/oportunidades',
        builder: (context, state) => const Scaffold(body: Text('LISTA')),
        routes: [
          GoRoute(
            path: 'formacion',
            builder: (context, state) => const TrainingSearchPage(),
          ),
          GoRoute(
            path: 'nueva',
            builder: (context, state) => const Scaffold(body: Text('FORMULARIO')),
          ),
        ],
      ),
    ],
  );

  return ProviderScope(
    overrides: [
      // Sin fuente = sin catálogo, sea cual sea el flavor de los tests.
      trainingSearchSourceProvider.overrideWithValue(fuente),
      savedOpportunityRepositoryProvider.overrideWithValue(repo ?? _RepoFalso()),
      savedOpportunityIdsProvider.overrideWith((ref) => Stream.value(yaGuardadas)),
      authRepositoryProvider.overrideWithValue(_AuthFalso()),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void _ventana(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _escribir(WidgetTester tester, String etiqueta, String texto) async {
  final columna = find.ancestor(of: find.text(etiqueta), matching: find.byType(Column));
  await tester.enterText(
    find.descendant(of: columna.first, matching: find.byType(TextField)),
    texto,
  );
  await tester.pump();
}

const _unCiclo = Training(
  id: 'daw',
  title: 'Grado Superior en Desarrollo de Aplicaciones Web',
  center: 'IES Zalaeta',
  location: 'A Coruña',
  contextLabel: 'Curso 2026/27',
  dataChips: ['FP · Grado D'],
  plainTags: ['Presencial', '2.000 h'],
  detailRows: [
    (label: 'Salidas profesionales', value: 'Desarrollador/a web front-end'),
  ],
  links: [(label: 'Ver ficha completa en la web del centro', url: 'https://edu.xunta.es')],
);

void main() {
  group('04 · sin catálogo conectado', () {
    testWidgets('lo dice en vez de dejar la lista en blanco', (tester) async {
      _ventana(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.text('El catálogo de formación todavía no está conectado'),
          findsOneWidget);
      expect(find.textContaining('formaciones encontradas'), findsNothing);
    });

    testWidgets('el panel de búsqueda sigue visible y completo', (tester) async {
      _ventana(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.text('Localidad'), findsOneWidget);
      expect(find.text('Código postal'), findsOneWidget);
      expect(find.text('Centro educativo'), findsOneWidget);
      expect(find.text('Salida profesional'), findsOneWidget);
      expect(find.text('Buscar'), findsOneWidget);
    });
  });

  group('04 · con una fuente enchufada', () {
    testWidgets('los cuatro filtros viajan en la consulta', (tester) async {
      _ventana(tester);
      final fuente = _FuenteFalsa();
      await tester.pumpWidget(_app(fuente: fuente));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'desarrollo web');
      await _escribir(tester, 'Localidad', 'A Coruña');
      await _escribir(tester, 'Código postal', '15002');
      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();

      final q = fuente.consultas.last;
      expect(q.q, 'desarrollo web');
      expect(q.localidad, 'A Coruña');
      expect(q.codigoPostal, '15002');
    });

    testWidgets('pinta la tarjeta con sus tres familias de píldora',
        (tester) async {
      _ventana(tester);
      final fuente = _FuenteFalsa()..respuesta = const [_unCiclo];
      await tester.pumpWidget(_app(fuente: fuente));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();

      expect(find.text('1 formación encontrada'), findsOneWidget);
      expect(find.text('Grado Superior en Desarrollo de Aplicaciones Web'),
          findsOneWidget);
      expect(find.text('IES Zalaeta · A Coruña · Curso 2026/27'), findsOneWidget);
      expect(find.text('FP · Grado D'), findsOneWidget);
      expect(find.text('Presencial'), findsOneWidget);
      expect(find.text('2.000 h'), findsOneWidget);
    });

    testWidgets('el acordeón abre y cierra el detalle', (tester) async {
      _ventana(tester);
      final fuente = _FuenteFalsa()..respuesta = const [_unCiclo];
      await tester.pumpWidget(_app(fuente: fuente));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();

      expect(find.text('Salidas profesionales'), findsNothing);

      await tester.tap(find.text('Ver detalles'));
      await tester.pumpAndSettle();
      expect(find.text('Salidas profesionales'), findsOneWidget);
      expect(find.text('Ver ficha completa en la web del centro'), findsOneWidget);

      await tester.tap(find.text('Ocultar detalles'));
      await tester.pumpAndSettle();
      expect(find.text('Salidas profesionales'), findsNothing);
    });

    testWidgets('una búsqueda sin resultados no es un error', (tester) async {
      _ventana(tester);
      final fuente = _FuenteFalsa();
      await tester.pumpWidget(_app(fuente: fuente));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();

      expect(find.text('No hemos encontrado formaciones con estos filtros'),
          findsOneWidget);
    });
  });

  group('04 · salidas de la pantalla', () {
    testWidgets('"Volver a Mis oportunidades" vuelve a la lista', (tester) async {
      _ventana(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Volver a Mis oportunidades'));
      await tester.pumpAndSettle();

      expect(find.text('LISTA'), findsOneWidget);
    });

    testWidgets('"Crear personalizada" de la cabecera abre el formulario',
        (tester) async {
      _ventana(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      await tester.tap(find.text('Crear personalizada').first);
      await tester.pumpAndSettle();

      expect(find.text('FORMULARIO'), findsOneWidget);
    });

    testWidgets('el banner se cierra y no vuelve', (tester) async {
      _ventana(tester);
      await tester.pumpWidget(_app());
      await tester.pumpAndSettle();

      expect(find.text('¿No encuentras la formación que buscas?'), findsOneWidget);

      await tester.tap(find.byTooltip('Cerrar aviso'));
      await tester.pumpAndSettle();

      expect(find.text('¿No encuentras la formación que buscas?'), findsNothing);
    });
  });

  group('04 · al abrir', () {
    testWidgets('busca sola, como empleo: la lista no empieza vacía', (tester) async {
      _ventana(tester);
      final fuente = _FuenteFalsa()..respuesta = const [_unCiclo];
      await tester.pumpWidget(_app(fuente: fuente));
      await tester.pumpAndSettle();

      expect(fuente.consultas, hasLength(1));
      expect(fuente.consultas.single.q, isEmpty);
      expect(find.text('Grado Superior en Desarrollo de Aplicaciones Web'), findsOneWidget);
    });
  });

  group('04 · añadir a Mis oportunidades', () {
    testWidgets('guarda la formación con su id y pasa a "Añadido"', (tester) async {
      _ventana(tester);
      final fuente = _FuenteFalsa()..respuesta = const [_unCiclo];
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(fuente: fuente, repo: repo));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Añadir a Mis oportunidades'));
      await tester.pumpAndSettle();
      final guardada = repo.guardadas['daw']!;
      expect(guardada['type'], 'formacion');
      expect(guardada['entity'], 'IES Zalaeta');
      expect(guardada['decisionChips'], ['FP · Grado D']);
      expect((guardada['detailRows'] as List).first, {'label': 'Salidas profesionales', 'value': 'Desarrollador/a web front-end'});
    });

    testWidgets('si ya está guardada enseña "Añadido"', (tester) async {
      _ventana(tester);
      final fuente = _FuenteFalsa()..respuesta = const [_unCiclo];
      await tester.pumpWidget(_app(fuente: fuente, yaGuardadas: {'daw'}));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();

      expect(find.text('Añadido'), findsOneWidget);
      expect(find.text('Añadir a Mis oportunidades'), findsNothing);
    });
  });
}
