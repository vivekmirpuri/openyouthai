import 'dart:async';

import 'package:app/data/auth_repository.dart';
import 'package:app/data/saved_opportunity_repository.dart';
import 'package:app/domain/job_offer.dart';
import 'package:app/domain/saved_opportunity.dart';
import 'package:app/ui/screens/custom_opportunity.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _RepoFalso implements SavedOpportunityRepository {
  @override
  Stream<Set<String>> watchAvisosVistos(String uid) => Stream.value(const {});

  @override
  Future<void> marcarAvisoVisto(String uid, String aviso) async {}

  _RepoFalso([this._items = const []]);

  List<SavedOpportunity> _items;
  final List<Map<String, dynamic>> creadas = [];
  final List<({String id, Map<String, dynamic> datos})> editadas = [];
  bool falla = false;

  @override
  Future<String> createCustom(String uid, Map<String, dynamic> data) async {
    if (falla) throw Exception('Firestore caído');
    creadas.add(data);
    return 'nueva';
  }

  @override
  Future<void> updateCustom(
      String uid, String id, Map<String, dynamic> data) async {
    if (falla) throw Exception('Firestore caído');
    editadas.add((id: id, datos: data));
  }

  @override
  Stream<List<SavedOpportunity>> watchOpportunities(String uid) =>
      Stream.value(_items);

  @override
  Stream<Set<String>> watchSavedIds(String uid) => Stream.value(const {});

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _AuthFalso implements AuthRepository {
  _AuthFalso({this.conSesion = true});
  final bool conSesion;

  @override
  User? get currentUser => conSesion ? _UserFalso() : null;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _UserFalso implements User {
  @override
  String get uid => 'u1';

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

Widget _app(
  _RepoFalso repo, {
  String? id,
  bool conSesion = true,
  List<SavedOpportunity> existentes = const [],
}) {
  final router = GoRouter(
    initialLocation: '/oportunidades/nueva${id == null ? '' : '?id=$id'}',
    routes: [
      GoRoute(
        path: '/oportunidades',
        builder: (context, state) => const Scaffold(body: Text('LISTA')),
        routes: [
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
      savedOpportunityRepositoryProvider.overrideWithValue(repo),
      savedOpportunitiesProvider
          .overrideWith((ref) => Stream.value(existentes)),
      authRepositoryProvider
          .overrideWithValue(_AuthFalso(conSesion: conSesion)),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void _ventana(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 2600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

Future<void> _escribir(
    WidgetTester tester, String etiqueta, String texto) async {
  final campo = find.ancestor(
    of: find.text(etiqueta),
    matching: find.byType(Column),
  );
  await tester.enterText(
    find.descendant(of: campo.first, matching: find.byType(TextFormField)),
    texto,
  );
  await tester.pump();
}

void main() {
  group('06 · campos obligatorios', () {
    testWidgets(
        'guardar sin título ni organización no crea nada y explica por qué',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Guardar oportunidad'));
      await tester.pumpAndSettle();

      expect(repo.creadas, isEmpty);
      expect(
          find.text('Pon un título para reconocerla luego.'), findsOneWidget);
      expect(find.text('Di quién ofrece esta oportunidad.'), findsOneWidget);
    });

    testWidgets('con los obligatorios rellenos guarda y vuelve a la lista',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      await _escribir(tester, 'Título de la oportunidad *', 'Beca Erasmus+');
      await _escribir(
          tester, 'Organización, centro, entidad u ofertante *', 'SEPIE');
      await tester.tap(find.text('Guardar oportunidad'));
      await tester.pumpAndSettle();

      expect(repo.creadas, hasLength(1));
      expect(repo.creadas.single['title'], 'Beca Erasmus+');
      expect(repo.creadas.single['entity'], 'SEPIE');
      expect(repo.creadas.single['type'], 'personalizada');
      expect(find.text('LISTA'), findsOneWidget,
          reason: 'vuelve a Mis oportunidades');
    });
  });

  testWidgets(
      '06 · solo los campos del Figma (sin requisitos, duración ni modalidad)',
      (tester) async {
    _ventana(tester);
    await tester.pumpWidget(_app(_RepoFalso()));
    await tester.pumpAndSettle();

    for (final campo in ['Requisitos', 'Duración o fechas', 'Modalidad']) {
      expect(find.text(campo), findsNothing, reason: campo);
    }
  });

  group('06 · enlace', () {
    testWidgets('una dirección mal escrita no se guarda', (tester) async {
      _ventana(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      await _escribir(tester, 'Título de la oportunidad *', 'Beca');
      await _escribir(
          tester, 'Organización, centro, entidad u ofertante *', 'SEPIE');
      await _escribir(tester, 'Enlace a la oferta', 'esto-no-es-una-url');
      await tester.tap(find.text('Guardar oportunidad'));
      await tester.pumpAndSettle();

      expect(repo.creadas, isEmpty);
      expect(find.textContaining('empezando por https://'), findsOneWidget);
    });

    testWidgets('una dirección correcta se guarda como enlace del detalle',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      await _escribir(tester, 'Título de la oportunidad *', 'Beca');
      await _escribir(
          tester, 'Organización, centro, entidad u ofertante *', 'SEPIE');
      await _escribir(tester, 'Enlace a la oferta', 'https://sepie.es/beca');
      await tester.tap(find.text('Guardar oportunidad'));
      await tester.pumpAndSettle();

      final guardada = repo.creadas.single;
      expect(guardada['link'], 'https://sepie.es/beca');
      expect((guardada['links'] as List).single, {
        'label': 'Ver la oferta',
        'url': 'https://sepie.es/beca',
      });
    });

    testWidgets('sin enlace no se guarda una fila de enlaces vacía',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      await _escribir(tester, 'Título de la oportunidad *', 'Beca');
      await _escribir(
          tester, 'Organización, centro, entidad u ofertante *', 'SEPIE');
      await tester.tap(find.text('Guardar oportunidad'));
      await tester.pumpAndSettle();

      expect(repo.creadas.single['links'], isEmpty);
      expect(repo.creadas.single['detailRows'], isEmpty);
    });
  });

  group('06 · vista previa', () {
    testWidgets('se rellena según se escribe', (tester) async {
      _ventana(tester);
      await tester.pumpWidget(_app(_RepoFalso()));
      await tester.pumpAndSettle();

      // Antes de escribir enseña el ejemplo del diseño, en gris.
      expect(find.text('Beca Erasmus+ de prácticas en Portugal'), findsWidgets);

      await _escribir(
          tester, 'Título de la oportunidad *', 'Voluntariado en Doñana');
      await _escribir(tester, 'Organización, centro, entidad u ofertante *',
          'SEO BirdLife');
      await _escribir(tester, 'Ubicación', 'Huelva');
      await tester.pumpAndSettle();

      expect(find.text('Voluntariado en Doñana'), findsWidgets);
      expect(find.text('SEO BirdLife · Huelva'), findsOneWidget);
    });
  });

  group('06 · recordatorio', () {
    testWidgets('sin fecha límite la casilla está apagada', (tester) async {
      _ventana(tester);
      await tester.pumpWidget(_app(_RepoFalso()));
      await tester.pumpAndSettle();

      final casilla = tester.widget<Checkbox>(find.byType(Checkbox));
      expect(casilla.onChanged, isNull,
          reason: 'no hay fecha de la que avisar');
      expect(casilla.value, isFalse);
    });

    testWidgets('sin fecha no se guarda ningún recordatorio', (tester) async {
      _ventana(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      await _escribir(tester, 'Título de la oportunidad *', 'Beca');
      await _escribir(
          tester, 'Organización, centro, entidad u ofertante *', 'SEPIE');
      await tester.tap(find.text('Guardar oportunidad'));
      await tester.pumpAndSettle();

      expect(repo.creadas.single['remindBeforeDeadline'], isFalse);
      expect(repo.creadas.single['deadlineChip'], '');
    });
  });

  group('06 · cancelar', () {
    testWidgets('vuelve a la lista sin guardar nada', (tester) async {
      _ventana(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      await _escribir(tester, 'Título de la oportunidad *', 'Algo a medias');
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(repo.creadas, isEmpty);
      expect(find.text('LISTA'), findsOneWidget);
    });

    testWidgets('"Volver a Mis oportunidades" hace lo mismo', (tester) async {
      _ventana(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Volver a Mis oportunidades'));
      await tester.pumpAndSettle();

      expect(repo.creadas, isEmpty);
      expect(find.text('LISTA'), findsOneWidget);
    });

    testWidgets('desde la ficha de un participante, vuelve a su ficha',
        (tester) async {
      _ventana(tester);
      final router = GoRouter(
        initialLocation: '/orientacion/nueva?para=abc',
        routes: [
          GoRoute(
            path: '/orientacion/nueva',
            builder: (context, state) => CustomOpportunityPage(
                orientador: true, para: state.uri.queryParameters['para']),
          ),
          GoRoute(
            path: '/participantes/:uid',
            builder: (context, state) =>
                Scaffold(body: Text('FICHA ${state.pathParameters['uid']}')),
          ),
        ],
      );
      await tester.pumpWidget(ProviderScope(
        overrides: [
          savedOpportunityRepositoryProvider.overrideWithValue(_RepoFalso()),
          savedOpportunitiesProvider.overrideWith((ref) => Stream.value([])),
          authRepositoryProvider.overrideWithValue(_AuthFalso(conSesion: true)),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Volver a Oportunidades'), findsNothing);
      await tester.tap(find.text('Volver al participante'));
      await tester.pumpAndSettle();

      expect(find.text('FICHA abc'), findsOneWidget);
    });
  });

  group('06 · modo edición', () {
    final existente = SavedOpportunity(
      id: 'abc',
      type: OpportunityType.personalizada,
      title: 'Beca Erasmus+ de prácticas',
      entity: 'SEPIE',
      location: 'Lisboa',
      customType: 'Beca',
      link: 'https://sepie.es/beca',
      detailRows: const [
        OpportunityDetailRow(
            label: 'Qué ofrece', value: 'Prácticas de 3 meses'),
      ],
    );

    testWidgets('editar conserva las filas que el formulario ya no pide',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso();
      final conCondiciones = SavedOpportunity(
        id: 'abc',
        type: OpportunityType.personalizada,
        title: 'Beca',
        entity: 'SEPIE',
        detailRows: const [
          OpportunityDetailRow(label: 'Requisitos', value: 'Inglés B1'),
          OpportunityDetailRow(
              label: 'Condiciones', value: 'De 2 a 6 meses · Online'),
        ],
      );
      await tester
          .pumpWidget(_app(repo, id: 'abc', existentes: [conCondiciones]));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();

      expect(repo.editadas.single.datos['detailRows'], [
        {'label': 'Requisitos', 'value': 'Inglés B1'},
        {'label': 'Condiciones', 'value': 'De 2 a 6 meses · Online'},
      ]);
    });

    testWidgets('precarga los datos y cambia los rótulos', (tester) async {
      _ventana(tester);
      await tester.pumpWidget(
        _app(_RepoFalso(), id: 'abc', existentes: [existente]),
      );
      await tester.pumpAndSettle();

      expect(find.text('Editar oportunidad'), findsOneWidget);
      expect(find.text('Guardar cambios'), findsOneWidget);
      expect(find.text('Crear oportunidad personalizada'), findsNothing);

      expect(find.text('Beca Erasmus+ de prácticas'), findsWidgets);
      expect(find.text('SEPIE'), findsWidgets);
      expect(find.text('Prácticas de 3 meses'), findsOneWidget);
    });

    testWidgets('guardar actualiza esa oportunidad, no crea otra',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo, id: 'abc', existentes: [existente]));
      await tester.pumpAndSettle();

      await _escribir(
          tester, 'Título de la oportunidad *', 'Beca Erasmus+ 2027');
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();

      expect(repo.creadas, isEmpty);
      expect(repo.editadas, hasLength(1));
      expect(repo.editadas.single.id, 'abc');
      expect(repo.editadas.single.datos['title'], 'Beca Erasmus+ 2027');
    });

    testWidgets('editar no resucita una oportunidad descartada',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo, id: 'abc', existentes: [existente]));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();

      expect(repo.editadas.single.datos.containsKey('status'), isFalse,
          reason: 'el formulario no debe tocar el estado');
    });
  });

  group('06 · errores', () {
    testWidgets('sin sesión avisa y no pierde lo escrito', (tester) async {
      _ventana(tester);
      final repo = _RepoFalso();
      await tester.pumpWidget(_app(repo, conSesion: false));
      await tester.pumpAndSettle();

      await _escribir(tester, 'Título de la oportunidad *', 'Beca');
      await _escribir(
          tester, 'Organización, centro, entidad u ofertante *', 'SEPIE');
      await tester.tap(find.text('Guardar oportunidad'));
      await tester.pumpAndSettle();

      expect(find.text('Inicia sesión para guardar tus oportunidades.'),
          findsOneWidget);
      expect(repo.creadas, isEmpty);
      expect(find.text('Beca'), findsWidgets, reason: 'lo escrito sigue ahí');
    });

    testWidgets('si falla el guardado avisa y se queda en el formulario',
        (tester) async {
      _ventana(tester);
      final repo = _RepoFalso()..falla = true;
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      await _escribir(tester, 'Título de la oportunidad *', 'Beca');
      await _escribir(
          tester, 'Organización, centro, entidad u ofertante *', 'SEPIE');
      await tester.tap(find.text('Guardar oportunidad'));
      await tester.pumpAndSettle();

      expect(find.textContaining('No se ha podido guardar'), findsOneWidget);
      expect(find.text('LISTA'), findsNothing,
          reason: 'no debe navegar si falló');
    });
  });
}
