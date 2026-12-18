// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'saved_opportunity_repository.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$savedOpportunityRepositoryHash() =>
    r'1a2b3c4d5e6f708192a3b4c5d6e7f809a1b2c3d4';

/// See also [savedOpportunityRepository].
@ProviderFor(savedOpportunityRepository)
final savedOpportunityRepositoryProvider =
    Provider<SavedOpportunityRepository>.internal(
  savedOpportunityRepository,
  name: r'savedOpportunityRepositoryProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$savedOpportunityRepositoryHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef SavedOpportunityRepositoryRef = ProviderRef<SavedOpportunityRepository>;
String _$savedOpportunityIdsHash() =>
    r'2b3c4d5e6f708192a3b4c5d6e7f809a1b2c3d4e5';

/// Ids de oferta ya guardadas. Al venir de un snapshot, la tarjeta pasa a
/// "Añadido" sola, sin recargar la búsqueda.
///
/// Copied from [savedOpportunityIds].
@ProviderFor(savedOpportunityIds)
final savedOpportunityIdsProvider =
    AutoDisposeStreamProvider<Set<String>>.internal(
  savedOpportunityIds,
  name: r'savedOpportunityIdsProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$savedOpportunityIdsHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef SavedOpportunityIdsRef = AutoDisposeStreamProviderRef<Set<String>>;
String _$savedOpportunitiesHash() =>
    r'4d5e6f708192a3b4c5d6e7f809a1b2c3d4e5f607';

/// La lista completa de Mis oportunidades, en tiempo real.
///
/// Copied from [savedOpportunities].
@ProviderFor(savedOpportunities)
final savedOpportunitiesProvider =
    AutoDisposeStreamProvider<List<SavedOpportunity>>.internal(
  savedOpportunities,
  name: r'savedOpportunitiesProvider',
  debugGetCreateSourceHash: const bool.fromEnvironment('dart.vm.product')
      ? null
      : _$savedOpportunitiesHash,
  dependencies: null,
  allTransitiveDependencies: null,
);

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
typedef SavedOpportunitiesRef
    = AutoDisposeStreamProviderRef<List<SavedOpportunity>>;
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
