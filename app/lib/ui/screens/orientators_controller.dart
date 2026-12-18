import 'package:app/data/user_repository.dart';
import 'package:app/domain/user.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'orientators_controller.g.dart';

@riverpod
class OrientatorsController extends _$OrientatorsController {
  List<User> _orientators = [];
  late final String? _community;

  @override
  Future<List<User>> build({String? community}) async {
    _community = (community != null && community.isNotEmpty) ? community : null;

    final repo = ref.read(userRepositoryProvider);
    _orientators = _community == null
        ? await repo.fetchOrientators()
        : await repo.fetchOrientatorsByCommunity(_community);

    return _orientators;
  }

  Future<void> refresh() async {
    state = const AsyncLoading();
    final repo = ref.read(userRepositoryProvider);
    state = await AsyncValue.guard(() async {
      _orientators = _community == null
          ? await repo.fetchOrientators()
          : await repo.fetchOrientatorsByCommunity(_community);
      return _orientators;
    });
  }

  void filterByEmailOrName(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) {
      state = AsyncData(_orientators);
      return;
    }

    final filtered = _orientators.where((u) {
      final email = (u.email ?? '').toLowerCase();
      final fullName = ('${u.name} ${u.surnames ?? ''}').toLowerCase();
      return email.contains(q) || fullName.contains(q);
    }).toList();

    state = AsyncData(filtered);
  }

  void clearFilter() {
    state = AsyncData(_orientators);
  }
}
