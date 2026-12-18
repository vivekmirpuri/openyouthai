// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'user_vocacional_cards_notifiers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

String _$userVocacionalCardsNotifierHash() =>
    r'561a15ccba1fb889c888934349ac30453ba7ac00';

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

abstract class _$UserVocacionalCardsNotifier
    extends BuildlessAutoDisposeAsyncNotifier<User> {
  late final String? uid;

  FutureOr<User> build({
    String? uid = '',
  });
}

/// See also [UserVocacionalCardsNotifier].
@ProviderFor(UserVocacionalCardsNotifier)
const userVocacionalCardsNotifierProvider = UserVocacionalCardsNotifierFamily();

/// See also [UserVocacionalCardsNotifier].
class UserVocacionalCardsNotifierFamily extends Family<AsyncValue<User>> {
  /// See also [UserVocacionalCardsNotifier].
  const UserVocacionalCardsNotifierFamily();

  /// See also [UserVocacionalCardsNotifier].
  UserVocacionalCardsNotifierProvider call({
    String? uid = '',
  }) {
    return UserVocacionalCardsNotifierProvider(
      uid: uid,
    );
  }

  @override
  UserVocacionalCardsNotifierProvider getProviderOverride(
    covariant UserVocacionalCardsNotifierProvider provider,
  ) {
    return call(
      uid: provider.uid,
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
  String? get name => r'userVocacionalCardsNotifierProvider';
}

/// See also [UserVocacionalCardsNotifier].
class UserVocacionalCardsNotifierProvider
    extends AutoDisposeAsyncNotifierProviderImpl<UserVocacionalCardsNotifier,
        User> {
  /// See also [UserVocacionalCardsNotifier].
  UserVocacionalCardsNotifierProvider({
    String? uid = '',
  }) : this._internal(
          () => UserVocacionalCardsNotifier()..uid = uid,
          from: userVocacionalCardsNotifierProvider,
          name: r'userVocacionalCardsNotifierProvider',
          debugGetCreateSourceHash:
              const bool.fromEnvironment('dart.vm.product')
                  ? null
                  : _$userVocacionalCardsNotifierHash,
          dependencies: UserVocacionalCardsNotifierFamily._dependencies,
          allTransitiveDependencies:
              UserVocacionalCardsNotifierFamily._allTransitiveDependencies,
          uid: uid,
        );

  UserVocacionalCardsNotifierProvider._internal(
    super._createNotifier, {
    required super.name,
    required super.dependencies,
    required super.allTransitiveDependencies,
    required super.debugGetCreateSourceHash,
    required super.from,
    required this.uid,
  }) : super.internal();

  final String? uid;

  @override
  FutureOr<User> runNotifierBuild(
    covariant UserVocacionalCardsNotifier notifier,
  ) {
    return notifier.build(
      uid: uid,
    );
  }

  @override
  Override overrideWith(UserVocacionalCardsNotifier Function() create) {
    return ProviderOverride(
      origin: this,
      override: UserVocacionalCardsNotifierProvider._internal(
        () => create()..uid = uid,
        from: from,
        name: null,
        dependencies: null,
        allTransitiveDependencies: null,
        debugGetCreateSourceHash: null,
        uid: uid,
      ),
    );
  }

  @override
  AutoDisposeAsyncNotifierProviderElement<UserVocacionalCardsNotifier, User>
      createElement() {
    return _UserVocacionalCardsNotifierProviderElement(this);
  }

  @override
  bool operator ==(Object other) {
    return other is UserVocacionalCardsNotifierProvider && other.uid == uid;
  }

  @override
  int get hashCode {
    var hash = _SystemHash.combine(0, runtimeType.hashCode);
    hash = _SystemHash.combine(hash, uid.hashCode);

    return _SystemHash.finish(hash);
  }
}

@Deprecated('Will be removed in 3.0. Use Ref instead')
// ignore: unused_element
mixin UserVocacionalCardsNotifierRef
    on AutoDisposeAsyncNotifierProviderRef<User> {
  /// The parameter `uid` of this provider.
  String? get uid;
}

class _UserVocacionalCardsNotifierProviderElement
    extends AutoDisposeAsyncNotifierProviderElement<UserVocacionalCardsNotifier,
        User> with UserVocacionalCardsNotifierRef {
  _UserVocacionalCardsNotifierProviderElement(super.provider);

  @override
  String? get uid => (origin as UserVocacionalCardsNotifierProvider).uid;
}
// ignore_for_file: type=lint
// ignore_for_file: subtype_of_sealed_class, invalid_use_of_internal_member, invalid_use_of_visible_for_testing_member, deprecated_member_use_from_same_package
