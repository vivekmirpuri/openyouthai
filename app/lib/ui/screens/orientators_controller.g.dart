// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'orientators_controller.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$orientatorsControllerHash() =>
    r'91c4005a96e96afe85d786ee550d3cb204a1db5c';

/// Copied from Dart SDK
class _SystemHash {
  _SystemHash._();

  static int combine(int hash, int value) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + value);
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x0007ffff & hash) << 10));
    return hash ^ (hash >> 6);
  }

  static int finish(int hash) {
    // ignore: parameter_assignments
    hash = 0x1fffffff & (hash + ((0x03ffffff & hash) << 3));
    // ignore: parameter_assignments
    hash = hash ^ (hash >> 11);
    return 0x1fffffff & (hash + ((0x00003fff & hash) << 15));
  }
}

abstract class _$OrientatorsController
    extends BuildlessAutoDisposeAsyncNotifier<List<User>> {
  late final String? community;

  FutureOr<List<User>> build({
    String? community,
  });
}

/// See also [OrientatorsController].
@ProviderFor(OrientatorsController)
const orientatorsControllerProvider = OrientatorsControllerFamily();

/// See also [OrientatorsController].
class OrientatorsControllerFamily extends Family<AsyncValue<List<User>>> {
  /// See also [OrientatorsController].
  const OrientatorsControllerFamily();

  /// See also [OrientatorsController].
  OrientatorsControllerProvider call({
    String? community,
  }) {
    return OrientatorsControllerProvider(
      community: community,
    );
  }

  @override
  OrientatorsControllerProvider getProviderOverride(
    covariant OrientatorsControllerProvider provider,
  ) {
    return call(
      community: provider.community,
    );
  }

  static const Iterable<ProviderOrFamily>? _dependencies = null;

  @override
  Iterable<ProviderOrFamily>? get dependencies => _dependencies;

  static const Iterable<ProviderOrFamily>? _allTransitiveDependencies = null;

  @override
  Iterable<ProviderOrFamily>? get allTransitiveDependencies =>
      _allTransitiveDependencies;

  @override
  String? get name => r'orientatorsControllerProvider';
}

/// See also [OrientatorsController].
class OrientatorsControllerProvider
    extends AutoDisposeAsyncNotifierProviderImpl<OrientatorsController,
        List<User>> {
  /// See also [OrientatorsController].
  OrientatorsControllerProvider({
    String? community,
  }) : this._internal(
          () => OrientatorsController()..community = community,
          from: orientatorsControllerProvider,
          name: r'orientatorsControllerProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$orientatorsControllerHash,
          dependencies: OrientatorsControllerFamily._dependencies,
          allTransitiveDependencies:
              OrientatorsControllerFamily._allTransitiveDependencies,
          community: community,
        );

  OrientatorsControllerProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.community,
  }) : super.internal();

  final String? community;

  @override
  FutureOr<List<User>> runNotifierBuild(
    covariant OrientatorsController notifier,
  ) {
    return notifier.build(
      community: community,
    );
  }

  @override
  Override overrideWith(OrientatorsController Function() create) {
    return ProviderOverride(
      origin: this,
      override: OrientatorsControllerProvider._internal(
        () => create()..community = community,
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        community: community,
      ),
    );
  }

  @override
  AutoDisposeAsyncNotifierProviderElement<OrientatorsController, List<User>>
      createElement() {
    return _OrientatorsControllerProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is OrientatorsControllerProvider &&
        other.community == community;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, community.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin OrientatorsControllerRef
    on AutoDisposeAsyncNotifierProviderRef<List<User>> {
  /// The parameter `community` of this provider.
  String? get community;
}

class _OrientatorsControllerProviderElement
    extends AutoDisposeAsyncNotifierProviderElement<OrientatorsController,
        List<User>> with OrientatorsControllerRef {
  _OrientatorsControllerProviderElement(super.provider);

  @override
  String? get community => (origin as OrientatorsControllerProvider).community;
}
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
