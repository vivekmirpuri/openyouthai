import 'package:app/data/job_search_repository.dart';
import 'package:app/data/saved_opportunity_repository.dart';
import 'package:app/domain/job_offer.dart';
import 'package:app/ui/screens/job_search.dart';
import 'package:app/constants/colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Devuelve una oferta con todos los campos, para comprobar que cada dato cae
/// en su píldora y no en otra.
class _RepoConUnaOferta implements JobSearchRepository {
  _RepoConUnaOferta({this.guardada = false});
  final bool guardada;

  int detallesPedidos = 0;

  @override
  Future<JobSearchResults> search(JobQuery query, int page) async {
    if (page > 1) return JobSearchResults.empty;
    return JobSearchResults(
      offers: [
        JobOffer(
          id: 'abc',
          title: 'Diseñador/a de producto junior',
          company: 'Grupo Ferro',
          city: 'Vigo',
          published: DateTime(DateTime.now().year, 9, 14),
          experienceMin: 'Sin experiencia previa',
          study: 'Grado Superior',
          teleworking: 'Híbrido',
          workDay: 'Completa',
          salaryDescription: '18.000–21.000 €',
        ),
      ],
      totalResults: 1,
      totalPages: 1,
      currentPage: 1,
    );
  }

  @override
  Future<JobOfferDetail> detail(String offerId) async {
    detallesPedidos++;
    return JobOfferDetail(
      id: offerId,
      functions: 'Investigación con usuarios · Prototipado en Figma',
      requirements: 'Portfolio de proyectos',
      conditions: '2 días de teletrabajo · Contrato indefinido',
      link: 'https://infojobs.net/abc',
    );
  }
}

/// Dos ofertas, para comprobar que solo una queda seleccionada.
class _RepoConDosOfertas implements JobSearchRepository {
  @override
  Future<JobSearchResults> search(JobQuery query, int page) async {
    if (page > 1) return JobSearchResults.empty;
    return const JobSearchResults(
      offers: [
        JobOffer(id: 'a', title: 'Primera oferta', company: 'Empresa A'),
        JobOffer(id: 'b', title: 'Segunda oferta', company: 'Empresa B'),
      ],
      totalResults: 2,
      totalPages: 1,
      currentPage: 1,
    );
  }

  @override
  Future<JobOfferDetail> detail(String offerId) async =>
      JobOfferDetail(id: offerId, functions: 'Funciones de $offerId');
}

Widget _app(JobSearchRepository repo, {Set<String> guardadas = const {}}) {
  return ProviderScope(
    overrides: [
      jobSearchRepositoryProvider.overrideWithValue(repo),
      savedOpportunityIdsProvider.overrideWith((ref) => Stream.value(guardadas)),
    ],
    child: const MaterialApp(home: JobSearchPage()),
  );
}

/// La pantalla está pensada para 1100 px de contenido y los resultados quedan
/// por debajo del pliegue: sin una ventana grande, el ListView no llega a
/// montarlos y el test buscaría textos que existen pero no están en pantalla.
void _ventanaDeEscritorio(WidgetTester tester) {
  tester.view.physicalSize = const Size(1400, 2400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

void main() {
  group('tarjeta de resultado: cada dato en su píldora', () {
    testWidgets('pinta título, subtítulo y las cinco píldoras del diseño',
        (tester) async {
      _ventanaDeEscritorio(tester);
      await tester.pumpWidget(_app(_RepoConUnaOferta()));
      await tester.pumpAndSettle();

      expect(find.text('Diseñador/a de producto junior'), findsOneWidget);
      expect(find.text('Grupo Ferro · Vigo · Publicada el 14 sep'), findsOneWidget);

      // Cada píldora dice su categoría. Blancas: experiencia y estudios.
      expect(find.text('Experiencia requerida: Ninguna'), findsOneWidget);
      expect(find.text('Estudios: Grado Superior'), findsOneWidget);

      // Tags grises: modalidad, jornada y salario.
      expect(find.text('Modalidad: Híbrido'), findsOneWidget);
      expect(find.text('Jornada: Completa'), findsOneWidget);
      expect(find.text('Salario: 18.000–21.000 €'), findsOneWidget);

      expect(find.text('1 oferta encontrada'), findsOneWidget);
    });

    testWidgets('sin datos no aparece ninguna píldora vacía', (tester) async {
      _ventanaDeEscritorio(tester);
      await tester.pumpWidget(_app(_RepoMinimo()));
      await tester.pumpAndSettle();

      expect(find.text('Barrendero/a'), findsOneWidget);
      // "Salario no disponible" es el literal que manda InfoJobs cuando la
      // empresa no publica salario: no debe convertirse en una píldora.
      expect(find.text('Salario no disponible'), findsNothing);
      expect(find.textContaining('Estudios:'), findsNothing);
    });

    testWidgets('una oferta ya guardada enseña "Añadido" y no el botón de añadir',
        (tester) async {
      _ventanaDeEscritorio(tester);
      await tester.pumpWidget(_app(_RepoConUnaOferta(), guardadas: {'abc'}));
      await tester.pumpAndSettle();

      expect(find.text('Añadido'), findsOneWidget);
      expect(find.text('Añadir a Mis oportunidades'), findsNothing);
    });

    testWidgets('sin guardar enseña el botón de añadir', (tester) async {
      _ventanaDeEscritorio(tester);
      await tester.pumpWidget(_app(_RepoConUnaOferta()));
      await tester.pumpAndSettle();

      expect(find.text('Añadir a Mis oportunidades'), findsOneWidget);
      expect(find.text('Añadido'), findsNothing);
    });
  });

  _pruebasSeleccion();
  _pruebasSeleccionRobusta();
  _pruebasControles();

  group('estados de la búsqueda', () {
    testWidgets('un fallo enseña el aviso y el botón de reintentar', (tester) async {
      _ventanaDeEscritorio(tester);
      await tester.pumpWidget(_app(_RepoQueFalla()));
      await tester.pumpAndSettle();

      expect(find.text('InfoJobs no responde'), findsOneWidget);
      expect(find.text('Reintentar'), findsOneWidget);
    });

    testWidgets('cero resultados no es un error: es el estado vacío', (tester) async {
      _ventanaDeEscritorio(tester);
      await tester.pumpWidget(_app(_RepoVacio()));
      await tester.pumpAndSettle();

      expect(find.text('No hay ofertas con estos filtros'), findsOneWidget);
      expect(find.text('Limpiar filtros'), findsWidgets);
      expect(find.text('Reintentar'), findsNothing);
      expect(find.textContaining('Has visto todas'), findsNothing);
    });
  });
}

class _RepoMinimo implements JobSearchRepository {
  @override
  Future<JobSearchResults> search(JobQuery query, int page) async {
    if (page > 1) return JobSearchResults.empty;
    return const JobSearchResults(
      offers: [
        JobOffer(
          id: 'z',
          title: 'Barrendero/a',
          company: 'Ayuntamiento',
          salaryDescription: 'Salario no disponible',
        ),
      ],
      totalResults: 1,
      totalPages: 1,
      currentPage: 1,
    );
  }

  @override
  Future<JobOfferDetail> detail(String offerId) async => JobOfferDetail(id: offerId);
}

class _RepoQueFalla implements JobSearchRepository {
  @override
  Future<JobSearchResults> search(JobQuery query, int page) async =>
      throw const JobSearchException('InfoJobs no responde');

  @override
  Future<JobOfferDetail> detail(String offerId) async => JobOfferDetail(id: offerId);
}

class _RepoVacio implements JobSearchRepository {
  @override
  Future<JobSearchResults> search(JobQuery query, int page) async => JobSearchResults.empty;

  @override
  Future<JobOfferDetail> detail(String offerId) async => JobOfferDetail(id: offerId);
}


// ── Seleccionar una oferta la resalta y la despliega (frame 05, tarjeta 1) ──
void _pruebasSeleccion() {
  group('seleccionar una oferta', () {
    testWidgets('empieza sin nada seleccionado', (tester) async {
      _ventanaDeEscritorio(tester);
      await tester.pumpWidget(_app(_RepoConUnaOferta()));
      await tester.pumpAndSettle();

      expect(find.text('Ver detalles'), findsOneWidget);
      expect(find.text('Ocultar detalles'), findsNothing);
      expect(find.text('Funciones'), findsNothing);
    });

    testWidgets('pulsar el título la selecciona, la resalta y abre el detalle',
        (tester) async {
      _ventanaDeEscritorio(tester);
      final repo = _RepoConUnaOferta();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Diseñador/a de producto junior'));
      await tester.pumpAndSettle();

      // El botón cambia de estado…
      expect(find.text('Ocultar detalles'), findsOneWidget);
      expect(find.text('Ver detalles'), findsNothing);

      // …y el acordeón trae las filas del diseño.
      expect(find.text('Funciones'), findsOneWidget);
      expect(find.text('Requisitos'), findsOneWidget);
      expect(find.text('Condiciones'), findsOneWidget);
      // La ficha completa es la de Infojobs.
      expect(find.text('Ver ficha completa en Infojobs'), findsOneWidget);

      // El borde pasa al naranja del diseño.
      expect(_colorDelBorde(tester, 'Diseñador/a de producto junior'), AppColors.jobAccent);
    });

    testWidgets('volver a pulsarla la deselecciona', (tester) async {
      _ventanaDeEscritorio(tester);
      await tester.pumpWidget(_app(_RepoConUnaOferta()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Diseñador/a de producto junior'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ocultar detalles'));
      await tester.pumpAndSettle();

      expect(find.text('Ver detalles'), findsOneWidget);
      expect(find.text('Funciones'), findsNothing);
      expect(_colorDelBorde(tester, 'Diseñador/a de producto junior'),
          AppColors.grayExtraLight);
    });

    testWidgets('seleccionar otra cierra la anterior: solo una a la vez',
        (tester) async {
      _ventanaDeEscritorio(tester);
      await tester.pumpWidget(_app(_RepoConDosOfertas()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Primera oferta'));
      await tester.pumpAndSettle();
      expect(find.text('Ocultar detalles'), findsOneWidget);

      await tester.tap(find.text('Segunda oferta'));
      await tester.pumpAndSettle();

      expect(find.text('Ocultar detalles'), findsOneWidget,
          reason: 'solo puede haber una tarjeta desplegada');
      expect(find.text('Ver detalles'), findsOneWidget);
    });

    testWidgets('el detalle se pide una sola vez por oferta', (tester) async {
      _ventanaDeEscritorio(tester);
      final repo = _RepoConUnaOferta();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      for (var i = 0; i < 3; i++) {
        await tester.tap(find.text('Diseñador/a de producto junior'));
        await tester.pumpAndSettle();
      }

      expect(repo.detallesPedidos, 1,
          reason: 'abrir y cerrar no debe volver a llamar a InfoJobs');
    });
  });
}

/// Color del borde de la tarjeta que contiene ese título. Se busca por el
/// título y no por forma: los selects del panel también son blancos y de
/// radio 10, y el finder se los llevaba por delante.
Color? _colorDelBorde(WidgetTester tester, String titulo) {
  final contenedores = tester.widgetList<Container>(
    find.ancestor(of: find.text(titulo), matching: find.byType(Container)),
  );
  for (final c in contenedores) {
    final d = c.decoration;
    if (d is BoxDecoration && d.border is Border) {
      return (d.border! as Border).top.color;
    }
  }
  return null;
}


// ── La selección debe sobrevivir a que la lista cambie bajo los pies ──
void _pruebasSeleccionRobusta() {
  group('la tarjeta seleccionada aguanta cambios en la lista', () {
    testWidgets('si el prefetch falla y entra el aviso, no revienta', (tester) async {
      _ventanaDeEscritorio(tester);
      await tester.pumpWidget(_app(_RepoQueFallaLaSegundaPagina()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Primera oferta'));
      await tester.pumpAndSettle();
      expect(find.text('Ocultar detalles'), findsOneWidget);

      // El fallo del prefetch mete el aviso de error por delante de la lista:
      // los State de las tarjetas se reemparejan y antes reventaba con
      // "Null check operator used on a null value".
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Ocultar detalles'), findsOneWidget,
          reason: 'la oferta sigue seleccionada');
    });

    testWidgets('tocar el detalle abierto no cierra la tarjeta', (tester) async {
      _ventanaDeEscritorio(tester);
      await tester.pumpWidget(_app(_RepoConUnaOferta()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ver detalles'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Funciones'));
      await tester.pumpAndSettle();

      expect(find.text('Ocultar detalles'), findsOneWidget,
          reason: 'el acordeón es contenido, no un botón de plegado');
    });

    testWidgets('sin enlace oficial el acordeón no deja hueco muerto', (tester) async {
      _ventanaDeEscritorio(tester);
      await tester.pumpWidget(_app(_RepoSinEnlace()));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ver detalles'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Ver ficha completa'), findsNothing);
      final condiciones = tester.getRect(find.text('Condiciones'));
      final tarjeta = tester.getRect(
        find.ancestor(of: find.text('Condiciones'), matching: find.byType(Column)).last,
      );
      expect(tarjeta.bottom - condiciones.bottom, lessThan(24),
          reason: 'el gap del enlace no debe existir si no hay enlace');
    });
  });
}

/// La página 1 va bien y la 2 (la recámara) falla con retraso.
class _RepoQueFallaLaSegundaPagina implements JobSearchRepository {
  @override
  Future<JobSearchResults> search(JobQuery query, int page) async {
    if (page == 1) {
      return const JobSearchResults(
        offers: [
          JobOffer(id: 'a', title: 'Primera oferta', company: 'Empresa A'),
          JobOffer(id: 'b', title: 'Segunda oferta', company: 'Empresa B'),
        ],
        totalResults: 2,
        totalPages: 3,
        currentPage: 1,
      );
    }
    await Future<void>.delayed(const Duration(milliseconds: 500));
    throw const JobSearchException('InfoJobs no responde');
  }

  @override
  Future<JobOfferDetail> detail(String offerId) async =>
      JobOfferDetail(id: offerId, functions: 'Funciones de $offerId');
}

class _RepoSinEnlace implements JobSearchRepository {
  @override
  Future<JobSearchResults> search(JobQuery query, int page) async {
    if (page > 1) return JobSearchResults.empty;
    return const JobSearchResults(
      offers: [JobOffer(id: 'x', title: 'Oferta sin enlace', company: 'Empresa')],
      totalResults: 1,
      totalPages: 1,
      currentPage: 1,
    );
  }

  @override
  Future<JobOfferDetail> detail(String offerId) async => JobOfferDetail(
        id: offerId,
        functions: 'Unas funciones',
        requirements: 'Unos requisitos',
        conditions: 'Unas condiciones',
      );
}

// ── Los controles del panel, la cabecera y el banner ──
void _pruebasControles() {
  group('05 · panel de búsqueda', () {
    testWidgets('las palabras clave llegan a la consulta', (tester) async {
      _ventanaDeEscritorio(tester);
      final repo = _RepoQueRegistra();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, 'camarero');
      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();

      expect(repo.consultas.last.q, 'camarero');
    });

    testWidgets('un filtro no busca por sí solo: hace falta pulsar Buscar',
        (tester) async {
      _ventanaDeEscritorio(tester);
      final repo = _RepoQueRegistra();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();
      final antes = repo.consultas.length;

      await tester.tap(find.text('Jornada').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jornada completa').last);
      await tester.pumpAndSettle();

      expect(repo.consultas.length, antes,
          reason: 'el diseño tiene botón Buscar, no búsqueda al vuelo');

      await tester.tap(find.text('Buscar'));
      await tester.pumpAndSettle();

      expect(repo.consultas.last.workday, 'completa');
    });

    testWidgets('cambiar el orden sí busca al momento', (tester) async {
      _ventanaDeEscritorio(tester);
      final repo = _RepoQueRegistra();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ordenar: Recientes'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Relevancia').last);
      await tester.pumpAndSettle();

      expect(repo.consultas.last.order, 'relevancia-desc');
    });
  });

  group('05 · final de la lista', () {
    testWidgets('sin más páginas, una línea con «Crear personalizada»', (tester) async {
      _ventanaDeEscritorio(tester);
      await tester.pumpWidget(_app(_RepoConUnaOferta()));
      await tester.pumpAndSettle();

      expect(find.text('Has visto todas las ofertas (1). ¿No encuentras el empleo que buscas?'),
          findsOneWidget);
      expect(find.byTooltip('Cerrar aviso'), findsNothing);
    });
  });

  group('05 · reintentar tras un fallo', () {
    testWidgets('vuelve a preguntar a InfoJobs', (tester) async {
      _ventanaDeEscritorio(tester);
      final repo = _RepoQueFallaLaPrimeraVez();
      await tester.pumpWidget(_app(repo));
      await tester.pumpAndSettle();

      expect(find.text('InfoJobs no responde'), findsOneWidget);

      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('InfoJobs no responde'), findsNothing);
      expect(find.text('Una oferta que sí llega'), findsOneWidget);
    });
  });
}

/// Registra las consultas que recibe, para comprobar qué filtros viajan.
class _RepoQueRegistra implements JobSearchRepository {
  final List<JobQuery> consultas = [];

  @override
  Future<JobSearchResults> search(JobQuery query, int page) async {
    consultas.add(query);
    if (page > 1) return JobSearchResults.empty;
    return const JobSearchResults(
      offers: [JobOffer(id: 'x', title: 'Una oferta', company: 'Empresa')],
      totalResults: 1,
      totalPages: 1,
      currentPage: 1,
    );
  }

  @override
  Future<JobOfferDetail> detail(String offerId) async => JobOfferDetail(id: offerId);
}

class _RepoQueFallaLaPrimeraVez implements JobSearchRepository {
  bool _yaFallo = false;

  @override
  Future<JobSearchResults> search(JobQuery query, int page) async {
    if (!_yaFallo) {
      _yaFallo = true;
      throw const JobSearchException('InfoJobs no responde');
    }
    if (page > 1) return JobSearchResults.empty;
    return const JobSearchResults(
      offers: [
        JobOffer(id: 'ok', title: 'Una oferta que sí llega', company: 'Empresa'),
      ],
      totalResults: 1,
      totalPages: 1,
      currentPage: 1,
    );
  }

  @override
  Future<JobOfferDetail> detail(String offerId) async => JobOfferDetail(id: offerId);
}
