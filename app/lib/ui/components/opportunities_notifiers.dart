
import 'package:app/data/educational_level_repository.dart';
import 'package:app/data/opportunity_repository.dart';
import 'package:app/domain/educationalLevel.dart';
import 'package:app/domain/opportunity.dart';
import 'package:app/ui/screens/create_user_screen_controller.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'opportunities_notifiers.g.dart';

@riverpod
class OpportunitiesNotifier extends _$OpportunitiesNotifier {

  List<Opportunity> _opportunities = [];

  @override
  Future<List<Opportunity>> build() async {
    _opportunities = await fetchOpportunities();
    final user = ref.read(createUserScreenControllerProvider).value;
    final selectedOpportunities = _opportunities.where((o) => user?.opportunities?.contains(o.id)?? false);
    for (var o in selectedOpportunities) {
      selectOpportunity(o);
    }
    return _opportunities;
  }

  Future<List<Opportunity>> fetchOpportunities() async {
    final repository = ref.read(opportunityRepositoryProvider);
    return await repository.fetchOpportunities();
  }

  void selectOpportunity(Opportunity opportunity) {
    final opportunityToSelect = _opportunities.firstWhere((o) => o.id == opportunity.id);
    opportunityToSelect.isSelected = !opportunityToSelect.isSelected;
    state = AsyncData(_opportunities);
  }

  List<Opportunity> getOpportunities() {
    return state.value!;
  }
}