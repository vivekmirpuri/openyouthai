
import 'package:app/data/auth_repository.dart';
import 'package:app/data/educational_level_repository.dart';
import 'package:app/data/identification_repository.dart';
import 'package:app/data/interest_repository.dart';
import 'package:app/data/opportunity_repository.dart';
import 'package:app/data/user_repository.dart';
import 'package:app/domain/educationalLevel.dart';
import 'package:app/domain/identification.dart';
import 'package:app/domain/opportunity.dart';
import 'package:app/domain/user.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../domain/interest.dart';


part 'user_vocacional_cards_notifiers.g.dart';

@riverpod
class UserVocacionalCardsNotifier extends _$UserVocacionalCardsNotifier {

  User? _user;
  List<Interest>? _interests;
  List<EducationalLevel>? _educationLevels;
  List<Opportunity>? _opportunities;
  List<Identification>? _identifications;
 
  @override
  Future<User> build({String? uid = ''}) async {
    await fetchEducationLevels();
    await fetchInterests();
    await fetchOpportunities();
    await fetchIdentifications();
    return await fetchUser(uid: uid);
  }

  Future<User> fetchUser({String? uid}) async {
    final authRepository = ref.read(authRepositoryProvider);
    final userRepository = ref.read(userRepositoryProvider);
    final userId = uid != '' ? uid : authRepository.currentUser?.uid;

    if (userId == null) {
      throw Exception('User not found');
    }
    final user = await userRepository.fetchUser(userId: userId);

    if (user == null) {
      throw Exception('User not found in database');
    }
    _user = user;
    return user;
  }

  Future<List<Interest>> fetchInterests() async {
    final interestsRepository = ref.read(interestRepositoryProvider);
    final interests = await interestsRepository.fetchInterests();
    _interests = interests;
    return interests;
  }

    Future<List<Identification>> fetchIdentifications() async {
    final identificationsRepository = ref.read(identificationRepositoryProvider);
    final identifications = await identificationsRepository.fetchIdentifications();
    _identifications = identifications;
    return identifications;
  }

  Future<List<EducationalLevel>> fetchEducationLevels() async {
    final educationLevelRepository = ref.read(educationalLevelRepositoryProvider);
    final educationLevels = await educationLevelRepository.fetchEducationalLevels();
    _educationLevels = educationLevels;
    return educationLevels;
  }

  Future<List<Opportunity>> fetchOpportunities() async {
    final opportunitiesRepository = ref.read(opportunityRepositoryProvider);
    final opportunities = await opportunitiesRepository.fetchOpportunities();
    _opportunities = opportunities;
    return opportunities;
  }

  List<Interest>? get interests => _interests?.where((interest) => _user?.interests?.contains(interest.id) ?? false).toList();

  List<Identification>? get identifications => _identifications?.where((identification) => _user?.identifications?.contains(identification.id) ?? false).toList();

  List<EducationalLevel>? get educationLevels => _educationLevels?.where((level) => _user?.educationalLevel?.contains(level.id) ?? false).toList();

  List<Opportunity>? get opportunities => _opportunities?.where((opportunity) => _user?.opportunities?.contains(opportunity.id) ?? false).toList();

}