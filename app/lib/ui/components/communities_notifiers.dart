
import 'package:app/data/community_repository.dart';
import 'package:app/domain/community.dart';
import 'package:app/ui/screens/create_user_screen_controller.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'communities_notifiers.g.dart';

@riverpod
class CommunitiesNotifier extends _$CommunitiesNotifier {

  List<Community> _communities = [];

  @override
  Future<List<Community>> build() async {
    _communities = await fetchCommunities();
    final user = ref.read(createUserScreenControllerProvider).value;
    final selectedCommunities = _communities.where((o) => user?.communitiesToMove?.contains(o.id)?? false);
    for (var o in selectedCommunities) {
      selectCommunity(o);
    }
    _communities.sort((a, b) => a.name.compareTo(b.name));
    return _communities;
  }

  Future<List<Community>> fetchCommunities() async {
    final repository = ref.read(communityRepositoryProvider);
    return await repository.fetchCommunities();
  }

  void selectCommunity(Community community) {
    final communityToSelect = _communities.firstWhere((o) =>
        o.name.toLowerCase() == community.name.toLowerCase(),
        orElse: () => Community(id: "", name: "")
    );
    if (communityToSelect.id.isNotEmpty && !communityToSelect.isSelected) {
      communityToSelect.isSelected = true;
      state = AsyncData(_communities);
    }
  }

  void unselectCommunity(Community community) {
    final communityToSelect = _communities.firstWhere((o) =>
    o.name.toLowerCase() == community.name.toLowerCase(),
        orElse: () => Community(id: "", name: "")
    );
    if (communityToSelect.id.isNotEmpty && communityToSelect.isSelected) {
      communityToSelect.isSelected = false;
      state = AsyncData(_communities);
    }
  }

  List<Community> getCommunities() {
    return state.value!;
  }


}