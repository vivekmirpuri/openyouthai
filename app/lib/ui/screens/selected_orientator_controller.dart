import 'package:riverpod_annotation/riverpod_annotation.dart';
part 'selected_orientator_controller.g.dart';

@riverpod
class SelectedOrientatorIdController extends _$SelectedOrientatorIdController {
  @override
  String? build() => null; // Ninguno seleccionado al iniciar
  void select(String? id) => state = id;
  void clear() => state = null;
}
