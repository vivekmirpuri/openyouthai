
import 'package:app/data/interest_repository.dart';
import 'package:app/domain/interest.dart';
import 'package:app/domain/interestCategory.dart';
import 'package:app/ui/screens/create_user_screen_controller.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'interests_notifiers.g.dart';

@riverpod
class InterestsNotifier extends _$InterestsNotifier {

  List<Interest> _interests = [];
  List<InterestCategory> _interestsCategories = [];

  @override
  Future<List<Interest>> build() async {
    _interests = await fetchInterests();
    _interestsCategories = await fetchInterestsCategories();
    final user = ref.read(createUserScreenControllerProvider).value;
    final selectedInterests = _interests.where((i) => user?.interests?.contains(i.id)?? false);
    for (var i in selectedInterests) {
      selectInterest(i);
    }
    return _interests;
  }

  Future<List<Interest>> fetchInterests() async {
    final repository = ref.read(interestRepositoryProvider);
    return await repository.fetchInterests();
  }

  void selectInterest(Interest interest) {
    final interestToSelect = _interests.firstWhere((i) => i.id == interest.id);
    interestToSelect.isSelected = !interestToSelect.isSelected;
    state = AsyncData(_interests);
  }

  List<Interest> getInterests() {
    return state.value!;
  }

  Future<List<InterestCategory>> fetchInterestsCategories() async {
    final repository = ref.read(interestRepositoryProvider);
    return await repository.fetchInterestsCategories();
  }

  List<InterestCategory> getInterestsCategories() {
    return _interestsCategories;
  }
}