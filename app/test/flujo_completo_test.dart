import 'dart:async';

import 'package:app/data/auth_repository.dart';
import 'package:app/data/job_search_repository.dart';
import 'package:app/data/saved_opportunity_repository.dart';
import 'package:app/domain/job_offer.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:app/ui/screens/custom_opportunity.dart';
import 'package:app/ui/screens/job_search.dart';
import 'package:app/ui/screens/my_opportunities.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

/// Un Firestore de mentira, compartido por todas las pantallas: lo que guarda
/// el buscador tiene que aparecer en la lista sin recargar nada.
class _Almacen implements SavedOpportunityRepository {
  @override
  Stream<Set<String>> watchAvisosVistos(String uid) => Stream.value(const {});

  @override
  Future<void> marcarAvisoVisto(String uid, String aviso) async {}

  final Map<String, SavedOpportunity> _porId = {};
  final _cambios = StreamController<void>.broadcast();

  List<SavedOpportunity> get _lista =>
      _porId.values.toList()..sort((a, b) => a.order.compareTo(b.order));

  Stream<T> _observar<T>(T Function() leer) async* {
    yield leer();
    yield* _cambios.stream.map((_) => leer());
  }

  @override
  Stream<List<SavedOpportunity>> watchOpportunities(String uid) =>
      _observar(() => _lista);

  @override
  Stream<Set<String>> watchSavedIds(String uid) =>
      _observar(() => _porId.keys.toSet());

  @override
  Future<void> saveJobOffer(String uid, JobOffer offer) async {
    _porId[offer.id] = SavedOpportunity.fromMap(
      {...offer.toSavedOpportunity(), 'order': _porId.length},
      offer.id,
    );
    _cambios.add(null);
  }

  @override
  Future<void> addJobOfferDetail(
      String uid, String id, Map<String, dynamic> data) async {
    _porId[id] =
        SavedOpportunity.fromMap({..._porId[id]!.toMap(), ...data}, id);
    _cambios.add(null);
  }

  @override
  Future<String> createCustom(String uid, Map<String, dynamic> data) async {
    final id = 'manual-${_porId.length}';
    _porId[id] =
        SavedOpportunity.fromMap({...data, 'order': _porId.length}, id);
    _cambios.add(null);
    return id;
  }

  @override
  Future<void> updateCustom(
      String uid, String id, Map<String, dynamic> data) async {
    final actual = _porId[id]!;
    _porId[id] = SavedOpportunity.fromMap(
      {...actual.toMap(), ...data},
      id,
    );
    _cambios.add(null);
  }

  @override
  Future<void> setStatus(
      String uid, String id, OpportunityStatus status) async {
    _porId[id] = _porId[id]!.copyWith(status: status);
    _cambios.add(null);
  }

  @override
  Stream<({bool tieneEquipo, bool permitido})> watchPermisoEquipo(
          String uid) =>
      Stream.value((tieneEquipo: true, permitido: false));

  @override
  Future<void> swapOrder(
      String uid, SavedOpportunity a, SavedOpportunity b) async {
    _porId[a.id] = a.copyWith(order: b.order);
    _porId[b.id] = b.copyWith(order: a.order);
    _cambios.add(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _RepoOfertas implements JobSearchRepository {
  @override
  Future<JobSearchResults> search(JobQuery query, int page) async {
    if (page > 1) return JobSearchResults.empty;
    return JobSearchResults(
      offers: [
        JobOffer(
          id: 'oferta-1',
          title: 'Auxiliar administrativo/a',
          company: 'Grupo Ferro',
          city: 'Vigo',
          published: DateTime(2026, 9, 14),
          experienceMin: 'Sin experiencia previa',
          study: 'Bachillerato',
          link: 'https://infojobs.net/of-1',
        ),
      ],
      totalResults: 1,
      totalPages: 1,
      currentPage: 1,
    );
  }

  @override
  Future<JobOfferDetail> detail(String offerId) async => JobOfferDetail(
      id: offerId, functions: 'Atención al público', conditions: 'Indefinido');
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

Widget _app(_Almacen almacen) {
  final router = GoRouter(
    initialLocation: '/oportunidades',
    routes: [
      GoRoute(
        path: '/oportunidades',
        builder: (context, state) {
          final q = state.uri.queryParameters;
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
            path: 'empleo',
            builder: (context, state) => const JobSearchPage(),
          ),
          GoRoute(
            path: 'nueva',
            builder: (context, state) => CustomOpportunityPage(
              opportunityId: state.uri.queryParameters['id'],
            ),
          ),
        ],
      ),
    ],
  );

  return ProviderScope(
    overrides: [
      savedOpportunityRepositoryProvider.overrideWithValue(almacen),
      savedOpportunitiesProvider
          .overrideWith((ref) => almacen.watchOpportunities('u1')),
      savedOpportunityIdsProvider
          .overrideWith((ref) => almacen.watchSavedIds('u1')),
      jobSearchRepositoryProvider.overrideWithValue(_RepoOfertas()),
      authRepositoryProvider.overrideWithValue(_AuthFalso()),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void _ventana(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets(
      'de la lista vacía al buscador, guardar y volver con la oferta dentro',
      (tester) async {
    _ventana(tester);
    final almacen = _Almacen();
    await tester.pumpWidget(_app(almacen));
    await tester.pumpAndSettle();

    // 1. Se arranca en el estado vacío.
    expect(find.text('Añade tu primera oportunidad'), findsOneWidget);

    // 2. Se entra al buscador desde la tarjeta "Empleo".
    await tester.tap(find.text('Buscar ofertas de trabajo'));
    await tester.pumpAndSettle();
    expect(find.text('Buscar y añadir empleo'), findsOneWidget);

    // 3. Se guarda la oferta: el botón pasa a "Añadido" sin recargar.
    expect(find.text('Añadir a Mis oportunidades'), findsOneWidget);
    await tester.tap(find.text('Añadir a Mis oportunidades'));
    await tester.pumpAndSettle();
    expect(find.text('Añadido'), findsOneWidget);
    expect(find.text('Añadir a Mis oportunidades'), findsNothing);

    // 4. Se vuelve y la oferta ya está en la lista, con sus datos.
    await tester.tap(find.text('Volver a Mis oportunidades'));
    await tester.pumpAndSettle();

    expect(find.text('Añade tu primera oportunidad'), findsNothing);
    expect(find.text('Auxiliar administrativo/a'), findsOneWidget);
    expect(find.text('Activas (1)'), findsOneWidget);
    expect(find.text('Experiencia requerida: Ninguna'), findsOneWidget);
    expect(find.text('Estudios: Bachillerato'), findsOneWidget);
    expect(find.text('Publicada el 14 sep'), findsOneWidget);

    // 5. Con el detalle de la oferta: las mismas filas que en el buscador.
    expect(
      [for (final f in almacen._porId.values.single.detailRows) f.label],
      contains('Funciones'),
    );
  });

  testWidgets('guardar dos veces la misma oferta no la duplica',
      (tester) async {
    _ventana(tester);
    final almacen = _Almacen();
    await tester.pumpWidget(_app(almacen));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Buscar ofertas de trabajo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Añadir a Mis oportunidades'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Volver a Mis oportunidades'));
    await tester.pumpAndSettle();

    expect(find.text('Activas (1)'), findsOneWidget);
    expect(find.text('Auxiliar administrativo/a'), findsOneWidget);
  });

  testWidgets('crear a mano, editarla y verla cambiada en la lista',
      (tester) async {
    _ventana(tester);
    final almacen = _Almacen();
    await tester.pumpWidget(_app(almacen));
    await tester.pumpAndSettle();

    // Alta desde el estado vacío.
    await tester.tap(find.text('Añadir a mano cualquier otra'));
    await tester.pumpAndSettle();

    Future<void> escribir(String etiqueta, String texto) async {
      final columna =
          find.ancestor(of: find.text(etiqueta), matching: find.byType(Column));
      await tester.enterText(
        find.descendant(
            of: columna.first, matching: find.byType(TextFormField)),
        texto,
      );
      await tester.pump();
    }

    await escribir('Título de la oportunidad *', 'Voluntariado en Doñana');
    await escribir(
        'Organización, centro, entidad u ofertante *', 'SEO BirdLife');
    await tester.tap(find.text('Guardar oportunidad'));
    await tester.pumpAndSettle();

    expect(find.text('Voluntariado en Doñana'), findsOneWidget);
    expect(find.text('Activas (1)'), findsOneWidget);

    // Edición con el lápiz.
    await tester.tap(find.byTooltip('Editar'));
    await tester.pumpAndSettle();
    expect(find.text('Editar oportunidad'), findsOneWidget);

    await escribir('Título de la oportunidad *', 'Voluntariado en Doñana 2027');
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();

    expect(find.text('Voluntariado en Doñana 2027'), findsOneWidget);
    expect(find.text('Activas (1)'), findsOneWidget,
        reason: 'editar no duplica');
  });

  testWidgets('descartarla la pasa a Inactivas y otro estado la recupera',
      (tester) async {
    _ventana(tester);
    final almacen = _Almacen();
    await tester.pumpWidget(_app(almacen));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Buscar ofertas de trabajo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Añadir a Mis oportunidades'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Volver a Mis oportunidades'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Sin solicitar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Descartada').last);
    await tester.pumpAndSettle();

    expect(find.text('Activas (0)'), findsOneWidget);
    expect(find.text('Inactivas (1)'), findsOneWidget);

    await tester.tap(find.text('Inactivas (1)'));
    await tester.pumpAndSettle();
    expect(find.text('Auxiliar administrativo/a'), findsOneWidget);

    await tester.tap(find.text('Descartada'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Solicitada').last);
    await tester.pumpAndSettle();

    expect(find.text('Inactivas (0)'), findsOneWidget);
  });

  testWidgets(
      'una oferta ya guardada sale como "Añadido" al volver al buscador',
      (tester) async {
    _ventana(tester);
    final almacen = _Almacen();
    await tester.pumpWidget(_app(almacen));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Buscar ofertas de trabajo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Añadir a Mis oportunidades'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Volver a Mis oportunidades'));
    await tester.pumpAndSettle();

    // Se vuelve a entrar: el buscador debe saber que ya está guardada.
    await tester.tap(find.text('Nueva oportunidad'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buscar ofertas de trabajo'));
    await tester.pumpAndSettle();

    expect(find.text('Añadido'), findsOneWidget);
    expect(find.text('Añadir a Mis oportunidades'), findsNothing);
  });
}
