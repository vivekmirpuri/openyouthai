import 'dart:async';

import 'package:app/data/job_search_repository.dart';
import 'package:app/domain/job_offer.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'job_search_controller.g.dart';

/// Estado del buscador de empleo.
///
/// Scroll infinito con recámara: se piden 80 ofertas (2 páginas de 40), se
/// pintan 40 (`visible`) y se guardan 40 (`buffer`). Al llegar al final del
/// scroll la recámara pasa a `visible` y se vuelve a llenar en segundo plano,
/// de modo que siempre hay 40 listas para el siguiente tirón.
class JobSearchState {
  const JobSearchState({
    this.query = const JobQuery(),
    this.activeQuery = const JobQuery(),
    this.visible = const [],
    this.buffer = const [],
    this.totalResults = 0,
    this.totalPages = 0,
    this.nextPage = 1,
    this.loading = false,
    this.loadingMore = false,
    this.searched = false,
    this.error,
  });

  /// Lo que hay ahora mismo en los desplegables (puede estar editado sin
  /// haber pulsado "Buscar" todavía).
  final JobQuery query;

  /// Los filtros con los que se lanzó la búsqueda que se está viendo. Paginar
  /// usa ESTA, no `query`: si no, al tocar un filtro y seguir scroleando se
  /// mezclarían resultados de dos búsquedas distintas.
  final JobQuery activeQuery;

  /// Lo que pinta la lista de resultados.
  final List<JobOffer> visible;

  /// La recámara: ya descargada, aún sin pintar.
  final List<JobOffer> buffer;

  final int totalResults;
  final int totalPages;

  /// Siguiente página que toca pedir a InfoJobs.
  final int nextPage;

  /// Búsqueda inicial en curso (la lista se sustituye entera).
  final bool loading;

  /// Rellenando la recámara (la lista sigue siendo válida).
  final bool loadingMore;

  /// Ya se ha buscado al menos una vez (distingue el estado inicial del vacío).
  final bool searched;

  final String? error;

  /// Quedan ofertas por mostrar, en la recámara o en InfoJobs.
  bool get hasMore => buffer.isNotEmpty || nextPage <= totalPages;

  JobSearchState copyWith({
    JobQuery? query,
    JobQuery? activeQuery,
    List<JobOffer>? visible,
    List<JobOffer>? buffer,
    int? totalResults,
    int? totalPages,
    int? nextPage,
    bool? loading,
    bool? loadingMore,
    bool? searched,
    String? error,
    bool clearError = false,
  }) {
    return JobSearchState(
      query: query ?? this.query,
      activeQuery: activeQuery ?? this.activeQuery,
      visible: visible ?? this.visible,
      buffer: buffer ?? this.buffer,
      totalResults: totalResults ?? this.totalResults,
      totalPages: totalPages ?? this.totalPages,
      nextPage: nextPage ?? this.nextPage,
      loading: loading ?? this.loading,
      loadingMore: loadingMore ?? this.loadingMore,
      searched: searched ?? this.searched,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

/// keepAlive: al salir al formulario de oportunidad personalizada y volver, la
/// búsqueda y su scroll siguen donde estaban en vez de empezar de cero.
@Riverpod(keepAlive: true)
class JobSearchController extends _$JobSearchController {
  /// Identifica la búsqueda en curso: si la persona cambia un filtro mientras
  /// vuela una petición, la respuesta vieja se descarta en vez de pisar la nueva.
  int _generation = 0;

  @override
  JobSearchState build() => const JobSearchState();

  /// Actualiza un filtro sin lanzar la búsqueda (el diseño tiene botón "Buscar").
  void updateQuery(JobQuery query) => state = state.copyWith(query: query);

  /// Cambiar el orden sí re-busca al momento: es la expectativa del desplegable.
  Future<void> changeOrder(String order) {
    state = state.copyWith(query: state.query.copyWith(order: order));
    return search();
  }

  /// Búsqueda desde cero: pinta los 40 de la primera página en cuanto llegan
  /// y llena la recámara con otros 40 por detrás. La recámara es un extra: si
  /// falla, la lista que ya se está viendo no se toca.
  Future<void> search([JobQuery? query]) async {
    final generation = ++_generation;
    final effective = query ?? state.query;

    state = state.copyWith(
      query: effective,
      activeQuery: effective,
      visible: const [],
      buffer: const [],
      totalResults: 0,
      totalPages: 0,
      nextPage: 1,
      loading: true,
      loadingMore: false,
      searched: true,
      clearError: true,
    );

    try {
      final first = await ref.read(jobSearchRepositoryProvider).search(effective, 1);
      if (generation != _generation) return;

      state = state.copyWith(
        visible: first.offers,
        totalResults: first.totalResults,
        totalPages: first.totalPages,
        nextPage: 2,
        loading: false,
      );

      unawaited(_fillBuffer());
    } on JobSearchException catch (e) {
      if (generation != _generation) return;
      state = state.copyWith(loading: false, error: e.message);
    }
  }

  /// Fin del scroll: la recámara pasa a la lista y se vuelve a llenar.
  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;

    // Si la recámara está vacía (prefetch aún en vuelo o fallido), se espera.
    if (state.buffer.isEmpty) {
      await _fillBuffer();
      if (state.buffer.isEmpty) return;
    }

    final generation = _generation;
    state = state.copyWith(
      visible: [...state.visible, ...state.buffer],
      buffer: const [],
    );

    // Vuelve a dejar 40 listas para el siguiente tirón, sin bloquear el scroll.
    if (generation == _generation) unawaited(_fillBuffer());
  }

  Future<void> _fillBuffer() async {
    if (state.loadingMore || state.nextPage > state.totalPages) return;

    final generation = _generation;
    final page = state.nextPage;
    state = state.copyWith(loadingMore: true, clearError: true);

    try {
      final result = await ref.read(jobSearchRepositoryProvider).search(state.activeQuery, page);
      if (generation != _generation) return;
      state = state.copyWith(
        buffer: _withoutDuplicates(state.visible, result.offers),
        nextPage: page + 1,
        totalResults: result.totalResults,
        totalPages: result.totalPages,
        loadingMore: false,
      );
    } on JobSearchException catch (e) {
      if (generation != _generation) return;
      // Se deja nextPage intacto: reintentar el scroll vuelve a pedir la misma página.
      state = state.copyWith(loadingMore: false, error: e.message);
    }
  }

  /// InfoJobs puede repetir una oferta entre páginas si el orden se mueve
  /// mientras se pagina; sin esto saldrían tarjetas duplicadas.
  List<JobOffer> _withoutDuplicates(List<JobOffer> shown, List<JobOffer> incoming) {
    final seen = shown.map((o) => o.id).toSet();
    return incoming.where((o) => seen.add(o.id)).toList();
  }
}
