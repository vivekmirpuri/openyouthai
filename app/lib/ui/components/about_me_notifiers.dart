
import 'package:app/data/educational_level_repository.dart';
import 'package:app/data/opportunity_repository.dart';
import 'package:app/domain/educationalLevel.dart';
import 'package:app/domain/opportunity.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'about_me_notifiers.g.dart';

@riverpod
class AboutMeNotifier extends _$AboutMeNotifier {

  @override
  Future<List<EducationalLevel>> build() async {
    _educationalLevels = await fetchEducationalLevels();
    return _educationalLevels;
  }

  Future<List<EducationalLevel>> fetchEducationalLevels() async {
    final repository = ref.read(educationalLevelRepositoryProvider);
    return await repository.fetchEducationalLevels();
  }

  List<EducationalLevel> getEducationalLevels() {
    return state.value!;
  }

  List<EducationalLevel> _educationalLevels = [];
  EducationalLevel? _selectedEducationalLevel;
  EducationalLevel? get currentEducationalLevel => _selectedEducationalLevel;
  void selectEducationalLevel(EducationalLevel educationalLevel) {
    _selectedEducationalLevel = educationalLevel;
  }
  bool get educationalLevelIsEmpty => _selectedEducationalLevel == null;

  String? _lastEducation;
  String? get lastEducation => _lastEducation;
  void setLastEducation(String lastEducation) {
    _lastEducation = lastEducation;
  }

  String? _disability;
  String? get disability => _disability;
  void setDisability(String disability) {
    _disability = disability;
  }
  bool get disabilityIsEmpty => _disability == null || _disability!.isEmpty;

  bool? _checkDisability;
  bool? get checkDisability => _checkDisability;
  void setCheckDisability(bool checkDisability) {
    _checkDisability = checkDisability;
  }

  String? _moveOutside;
  String? get moveOutside => _moveOutside;
  void setMoveOutside(String moveOutside) {
    _moveOutside = moveOutside;
  }
  bool get moveOutsideIsEmpty => _moveOutside == null || _moveOutside!.isEmpty;

  String? _saveAboutMe;
  String? get saveAboutMe => _saveAboutMe;
  void setSaveAboutMe(String saveAboutMe) {
    _saveAboutMe = saveAboutMe;
  }
}