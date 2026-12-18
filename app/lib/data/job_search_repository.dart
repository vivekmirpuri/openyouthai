import 'package:app/domain/job_offer.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:equatable/equatable.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'job_search_repository.g.dart';

/// Filtros del panel de búsqueda. Las claves son las de InfoJobs
/// (ver lib/constants/infojobs_filters.dart); vacío = filtro sin aplicar.
class JobQuery extends Equatable {
  const JobQuery({
    this.q = '',
    this.province = '',
    this.workday = '',
    this.teleworking = '',
    this.experienceMin = '',
    this.order = 'updated-desc',
  });

  final String q;
  final String province;
  final String workday;
  final String teleworking;
  final String experienceMin;
  final String order;

  JobQuery copyWith({
    String? q,
    String? province,
    String? workday,
    String? teleworking,
    String? experienceMin,
    String? order,
  }) {
    return JobQuery(
      q: q ?? this.q,
      province: province ?? this.province,
      workday: workday ?? this.workday,
      teleworking: teleworking ?? this.teleworking,
      experienceMin: experienceMin ?? this.experienceMin,
      order: order ?? this.order,
    );
  }

  Map<String, dynamic> toPayload(int page) => {
        if (q.isNotEmpty) 'q': q,
        if (province.isNotEmpty) 'province': province,
        if (workday.isNotEmpty) 'workday': workday,
        if (teleworking.isNotEmpty) 'teleworking': teleworking,
        if (experienceMin.isNotEmpty) 'experienceMin': experienceMin,
        if (order.isNotEmpty) 'order': order,
        'page': page,
      };

  @override
  List<Object?> get props => [q, province, workday, teleworking, experienceMin, order];
}

/// Una tanda de resultados (40 ofertas) devuelta por `searchJobs`. No
/// confundir con JobSearchPage, que es la pantalla del buscador.
class JobSearchResults extends Equatable {
  const JobSearchResults({
    required this.offers,
    required this.totalResults,
    required this.totalPages,
    required this.currentPage,
  });

  final List<JobOffer> offers;
  final int totalResults;
  final int totalPages;
  final int currentPage;

  static const empty = JobSearchResults(offers: [], totalResults: 0, totalPages: 0, currentPage: 1);

  factory JobSearchResults.fromMap(Map<String, dynamic> data) {
    final raw = data['offers'];
    return JobSearchResults(
      offers: raw is List
          ? raw
              .whereType<Map>()
              .map((o) => JobOffer.fromMap(Map<String, dynamic>.from(o)))
              .toList()
          : const [],
      totalResults: (data['totalResults'] as num?)?.toInt() ?? 0,
      totalPages: (data['totalPages'] as num?)?.toInt() ?? 0,
      currentPage: (data['currentPage'] as num?)?.toInt() ?? 1,
    );
  }

  @override
  List<Object?> get props => [offers, totalResults, totalPages, currentPage];
}

/// Se lanza cuando InfoJobs (o la callable) no responde. Lleva el mensaje que
/// se pinta en pantalla, ya en castellano.
class JobSearchException implements Exception {
  const JobSearchException(this.message);
  final String message;

  @override
  String toString() => message;
}

class JobSearchRepository {
  const JobSearchRepository(this._functions);
  final FirebaseFunctions _functions;

  Future<JobSearchResults> search(JobQuery query, int page) async {
    final data = await _call('searchJobs', query.toPayload(page));
    return JobSearchResults.fromMap(data);
  }

  Future<JobOfferDetail> detail(String offerId) async {
    final data = await _call('getJobDetail', {'id': offerId});
    return JobOfferDetail.fromMap(data);
  }

  Future<Map<String, dynamic>> _call(String name, Map<String, dynamic> payload) async {
    try {
      final result = await _functions.httpsCallable(name).call<Map<Object?, Object?>>(payload);
      return Map<String, dynamic>.from(result.data);
    } on FirebaseFunctionsException catch (e) {
      throw JobSearchException(_messageFor(e));
    }
  }

  /// Los códigos que lanza nuestra callable ya traen un mensaje en castellano;
  /// el resto son fallos de infraestructura cuyo `message` es el código crudo
  /// ('internal', 'deadline-exceeded'...), que no se le puede enseñar a nadie.
  static const _ourCodes = {
    'unauthenticated',
    'invalid-argument',
    'failed-precondition',
    'resource-exhausted',
    'not-found',
    'unavailable',
  };

  String _messageFor(FirebaseFunctionsException e) {
    final message = e.message;
    if (_ourCodes.contains(e.code) && message != null && message.isNotEmpty) {
      return message;
    }
    return 'No hemos podido conectar con las ofertas de empleo. '
        'Inténtalo de nuevo en un momento.';
  }
}

@Riverpod(keepAlive: true)
JobSearchRepository jobSearchRepository(JobSearchRepositoryRef ref) {
  // Misma región que el resto de callables del proyecto.
  return JobSearchRepository(FirebaseFunctions.instanceFor(region: 'us-central1'));
}
