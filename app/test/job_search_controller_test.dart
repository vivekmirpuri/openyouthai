import 'package:app/data/job_search_repository.dart';
import 'package:app/domain/job_offer.dart';
import 'package:app/ui/screens/job_search_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Repositorio falso: devuelve páginas de 40 ofertas con ids correlativos,
/// para comprobar el reparto 40 visibles / 40 en la recámara.
class _FakeRepository implements JobSearchRepository {
  _FakeRepository({this.totalPages = 10, this.pageSize = 40});

  final int totalPages;
  final int pageSize;
  final List<int> requestedPages = [];
  final List<JobQuery> lastQueries = [];
  bool failNext = false;

  /// Página concreta que debe fallar (la recámara se pide por detrás, así que
  /// no da tiempo a activar failNext desde el test).
  int? failOnPage;

  /// Simula que InfoJobs repite en la página 2 la última oferta de la 1.
  bool duplicateAcrossPages = false;

  @override
  Future<JobSearchResults> search(JobQuery query, int page) async {
    requestedPages.add(page);
    lastQueries.add(query);
    if (failNext || failOnPage == page) {
      failNext = false;
      throw const JobSearchException('InfoJobs no responde');
    }
    final start = (page - 1) * pageSize;
    final offers = List.generate(pageSize, (i) {
      final index = (duplicateAcrossPages && page == 2 && i == 0) ? start - 1 : start + i;
      return JobOffer(id: 'offer-$index', title: 'Oferta $index', company: 'Empresa');
    });
    return JobSearchResults(
      offers: offers,
      totalResults: totalPages * pageSize,
      totalPages: totalPages,
      currentPage: page,
    );
  }

  @override
  Future<JobOfferDetail> detail(String offerId) async => JobOfferDetail(id: offerId);
}

ProviderContainer _containerWith(_FakeRepository repository) {
  final container = ProviderContainer(
    overrides: [jobSearchRepositoryProvider.overrideWithValue(repository)],
  );
  // El controller es autoDispose: sin alguien escuchando se desecharía entre
  // await y await, igual que si ningún widget lo estuviera observando.
  final subscription = container.listen(
    jobSearchControllerProvider,
    (_, __) {},
  );
  addTearDown(subscription.close);
  addTearDown(container.dispose);
  return container;
}

/// La recámara se llena por detrás: se deja correr el microtask del prefetch.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('scroll infinito con recámara', () {
    test('la primera búsqueda trae 80: pinta 40 y guarda 40', () async {
      final repository = _FakeRepository();
      final container = _containerWith(repository);
      final controller = container.read(jobSearchControllerProvider.notifier);

      await controller.search(const JobQuery(q: 'diseñador'));

      // Pinta en cuanto llega la página 1, sin esperar a la recámara.
      expect(container.read(jobSearchControllerProvider).visible.length, 40);
      expect(container.read(jobSearchControllerProvider).loading, false);

      await _settle();
      final state = container.read(jobSearchControllerProvider);
      expect(state.visible.length, 40);
      expect(state.buffer.length, 40);
      expect(state.totalResults, 400);
      expect(repository.requestedPages, [1, 2]);
      expect(state.loading, false);
    });

    test('al scrolear se vuelcan los 40 de la recámara y se rellena otra vez', () async {
      final repository = _FakeRepository();
      final container = _containerWith(repository);
      final controller = container.read(jobSearchControllerProvider.notifier);

      await controller.search();
      await _settle(); // llega la recámara (página 2)
      await controller.loadMore();
      await _settle();

      final state = container.read(jobSearchControllerProvider);
      expect(state.visible.length, 80);
      expect(state.buffer.length, 40, reason: 'siempre 40 en la recámara');
      expect(repository.requestedPages, [1, 2, 3]);
      expect(state.visible.first.id, 'offer-0');
      expect(state.visible.last.id, 'offer-79');
    });

    test('tres tirones de scroll dejan 160 pintadas y la recámara llena', () async {
      final repository = _FakeRepository();
      final container = _containerWith(repository);
      final controller = container.read(jobSearchControllerProvider.notifier);

      await controller.search();
      await _settle();
      for (var i = 0; i < 3; i++) {
        await controller.loadMore();
        await _settle();
      }

      final state = container.read(jobSearchControllerProvider);
      expect(state.visible.length, 160);
      expect(state.buffer.length, 40);
      expect(repository.requestedPages, [1, 2, 3, 4, 5]);
    });

    test('no pide más páginas cuando se agota el listado', () async {
      final repository = _FakeRepository(totalPages: 2);
      final container = _containerWith(repository);
      final controller = container.read(jobSearchControllerProvider.notifier);

      await controller.search();
      await _settle();
      await controller.loadMore();
      await _settle();
      await controller.loadMore();

      final state = container.read(jobSearchControllerProvider);
      expect(state.visible.length, 80);
      expect(state.hasMore, false);
      expect(repository.requestedPages, [1, 2], reason: 'no hay página 3 que pedir');
    });

    test('una sola página no intenta llenar la recámara', () async {
      final repository = _FakeRepository(totalPages: 1);
      final container = _containerWith(repository);
      final controller = container.read(jobSearchControllerProvider.notifier);

      await controller.search();

      final state = container.read(jobSearchControllerProvider);
      expect(state.visible.length, 40);
      expect(state.buffer, isEmpty);
      expect(state.hasMore, false);
      expect(repository.requestedPages, [1]);
    });

    test('descarta las ofertas repetidas entre páginas', () async {
      final repository = _FakeRepository()..duplicateAcrossPages = true;
      final container = _containerWith(repository);
      final controller = container.read(jobSearchControllerProvider.notifier);

      await controller.search();
      await _settle();

      final state = container.read(jobSearchControllerProvider);
      final ids = [...state.visible, ...state.buffer].map((o) => o.id).toList();
      expect(ids.toSet().length, ids.length);
      expect(state.buffer.length, 39);
    });
  });

  group('filtros', () {
    test('cambiar de filtro re-busca desde la página 1 y tira la recámara vieja', () async {
      final repository = _FakeRepository();
      final container = _containerWith(repository);
      final controller = container.read(jobSearchControllerProvider.notifier);

      await controller.search();
      await _settle();
      await controller.loadMore();
      await _settle();
      repository.requestedPages.clear();

      await controller.search(const JobQuery(province: 'pontevedra', workday: 'completa'));
      await _settle();

      final state = container.read(jobSearchControllerProvider);
      expect(repository.requestedPages, [1, 2]);
      expect(state.visible.length, 40);
      expect(state.buffer.length, 40);
      expect(state.query.province, 'pontevedra');
    });

    test('cambiar el orden re-busca al momento', () async {
      final repository = _FakeRepository();
      final container = _containerWith(repository);
      final controller = container.read(jobSearchControllerProvider.notifier);

      await controller.changeOrder('relevancia-desc');
      await _settle();

      expect(container.read(jobSearchControllerProvider).query.order, 'relevancia-desc');
      expect(repository.requestedPages, [1, 2]);
    });
  });

  group('errores', () {
    test('un fallo en la búsqueda deja mensaje y no rompe el estado', () async {
      final repository = _FakeRepository()..failNext = true;
      final container = _containerWith(repository);
      final controller = container.read(jobSearchControllerProvider.notifier);

      await controller.search();

      final state = container.read(jobSearchControllerProvider);
      expect(state.error, 'InfoJobs no responde');
      expect(state.loading, false);
      expect(state.visible, isEmpty);
    });

    test('si falla el rellenado, el siguiente scroll reintenta la misma página', () async {
      final repository = _FakeRepository();
      final container = _containerWith(repository);
      final controller = container.read(jobSearchControllerProvider.notifier);

      await controller.search();
      await _settle();
      repository.failNext = true;
      await controller.loadMore(); // vuelca la recámara y falla al rellenarla
      await _settle();

      expect(container.read(jobSearchControllerProvider).buffer, isEmpty);
      expect(container.read(jobSearchControllerProvider).error, isNotNull);

      await controller.loadMore(); // reintento
      await _settle();

      final state = container.read(jobSearchControllerProvider);
      expect(state.visible.length, 120);
      expect(repository.requestedPages, [1, 2, 3, 3, 4]);
      expect(state.error, isNull);
    });
  });

  group('la recámara no puede tumbar la búsqueda', () {
    test('si falla la página 2, las 40 de la página 1 se quedan en pantalla', () async {
      final repository = _FakeRepository()..failOnPage = 2; // la recámara pincha
      final container = _containerWith(repository);
      final controller = container.read(jobSearchControllerProvider.notifier);

      await controller.search();
      await _settle();

      final state = container.read(jobSearchControllerProvider);
      expect(state.visible.length, 40, reason: 'la lista visible no se toca');
      expect(state.buffer, isEmpty);
      expect(state.loading, false);
    });

    test('paginar usa los filtros de la búsqueda, no los que se estén editando', () async {
      final repository = _FakeRepository();
      final container = _containerWith(repository);
      final controller = container.read(jobSearchControllerProvider.notifier);

      await controller.search(const JobQuery(province: 'madrid'));
      await _settle();
      repository.lastQueries.clear();

      // Se toca un desplegable pero NO se pulsa Buscar.
      controller.updateQuery(const JobQuery(province: 'barcelona'));
      await controller.loadMore();
      await _settle();

      expect(repository.lastQueries.every((q) => q.province == 'madrid'), isTrue,
          reason: 'no se mezclan resultados de dos búsquedas');
      expect(container.read(jobSearchControllerProvider).query.province, 'barcelona');
    });
  });
}
