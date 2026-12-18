import 'package:app/data/identification_repository.dart';
import 'package:app/domain/identification.dart';
import 'package:app/ui/screens/create_user_screen_controller.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'identifications_notifier.g.dart';

@riverpod
class IdentificationsNotifier extends _$IdentificationsNotifier {

  List<Identification> _identifications = [];

  @override
  Future<List<Identification>> build() async {
    _identifications = await fetchIdentifications();
    final user = ref.read(createUserScreenControllerProvider).value;
    final selectedIdentifications = _identifications.where((i) => user?.identifications?.contains(i.id)?? false);
    for (var i in selectedIdentifications) {
      selectIdentifications(i);
    }
    return _identifications;
  }

  Future<List<Identification>> fetchIdentifications() async {
    final repository = ref.read(identificationRepositoryProvider);
    return await repository.fetchIdentifications();
  }

  void selectIdentifications(Identification identification) {
    final identificationToSelect = _identifications.firstWhere((i) => i.id == identification.id);
    identificationToSelect.isSelected = !identificationToSelect.isSelected;
    state = AsyncData(_identifications);
  }

  List<Identification> getIdentifications() {
    return state.value!;
  }

}